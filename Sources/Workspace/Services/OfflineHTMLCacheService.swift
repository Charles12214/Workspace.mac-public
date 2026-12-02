import Foundation
import WebKit

/// Dedicated high-speed offline HTML cache for Google Workspace applications.
/// Caches the full document HTML shells of Docs, Sheets, Slides, and Drive on disk
/// so WKWebView can boot Google's web applications instantly without internet connection,
/// preventing the blank white screen when launching offline.
@MainActor
public final class OfflineHTMLCacheService {
    public static let shared = OfflineHTMLCacheService()
    
    private let fileManager = FileManager.default
    public let cacheDirectory: URL
    private let manifestURL: URL
    
    // In-memory index of cached URLs: URL string -> local filename
    private var manifest: [String: String] = [:]
    private var inFlightFiles: Set<String> = []
    private var lastSavedAt: [String: Date] = [:]
    
    private init() {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        let baseDir = docs.appendingPathComponent("Workspace.mac", isDirectory: true)
        self.cacheDirectory = baseDir.appendingPathComponent("OfflineHTMLCache", isDirectory: true)
        self.manifestURL = cacheDirectory.appendingPathComponent("manifest.json")
        
        ensureDirectoryExists()
        loadManifest()
    }
    
    private func ensureDirectoryExists() {
        if !fileManager.fileExists(atPath: cacheDirectory.path) {
            try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true, attributes: nil)
        }
    }
    
    private func loadManifest() {
        guard let data = try? Data(contentsOf: manifestURL),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return
        }
        self.manifest = dict
    }
    
    private func saveManifest() {
        if let data = try? JSONEncoder().encode(manifest) {
            try? data.write(to: manifestURL, options: .atomic)
        }
    }
    
    private func cacheKey(for url: URL) -> String {
        let str = url.absoluteString
        let clean = str.components(separatedBy: "?").first ?? str
        return clean.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
    
    private func filename(for url: URL) -> String {
        let path = url.path.lowercased()
        let host = (url.host ?? "").lowercased()
        
        // Check document-specific /d/<id> URLs first so they never alias to homescreen caches.
        if let docId = firstRegexCapture(pattern: #"/document/(?:u/\d+/)?d/([a-zA-Z0-9_-]+)"#, in: url.path) {
            return "doc_\(docId).html"
        }
        if let sheetId = firstRegexCapture(pattern: #"/spreadsheets/(?:u/\d+/)?d/([a-zA-Z0-9_-]+)"#, in: url.path) {
            return "sheet_\(sheetId).html"
        }
        if let slideId = firstRegexCapture(pattern: #"/presentation/(?:u/\d+/)?d/([a-zA-Z0-9_-]+)"#, in: url.path) {
            return "slide_\(slideId).html"
        }
        
        // Homescreen & top-level Workspace app shells (query-string independent).
        if path == "/document" || path == "/document/" || path.hasPrefix("/document/u/") {
            return "docs_home.html"
        } else if path == "/spreadsheets" || path == "/spreadsheets/" || path.hasPrefix("/spreadsheets/u/") {
            return "sheets_home.html"
        } else if path == "/presentation" || path == "/presentation/" || path.hasPrefix("/presentation/u/") {
            return "slides_home.html"
        } else if path == "/drive" || path.hasPrefix("/drive/") {
            return "drive_home.html"
        } else if host.contains("keep.google.com") {
            return "keep_home.html"
        }
        
        // Generic fallback hash
        let hash = abs(url.absoluteString.hashValue)
        return "page_\(hash).html"
    }
    
    private func firstRegexCapture(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }
    
    /// Captures the pristine pre-execution server HTML for offline playback so Sheets/Docs/Slides
    /// re-initialize cleanly offline without duplicated script tags or stripped DOM element IDs.
    public func saveFromWebView(_ webView: WKWebView, url: URL) {
        let urlStr = url.absoluteString
        guard !OfflineManager.shared.isOffline,
              !urlStr.isEmpty,
              !WebKitRepresentable.isGoogleAuthURL(url),
              !urlStr.contains("about:blank"),
              !urlStr.contains("google.com/url") else {
            return
        }
        
        let fileName = filename(for: url)
        guard !inFlightFiles.contains(fileName) else { return }
        if let prev = lastSavedAt[fileName], Date().timeIntervalSince(prev) < 12.0 {
            return
        }
        inFlightFiles.insert(fileName)
        
        Task { @MainActor [weak self, weak webView] in
            guard let self = self else { return }
            defer { self.inFlightFiles.remove(fileName) }
            guard let webView = webView else { return }
            
            // Prefer authenticated in-page same-origin fetch so WKWebView sends exact live cookies without cross-domain pollution
            let inPageScript = """
            const resp = await fetch(window.location.href, { credentials: 'same-origin', cache: 'no-store' });
            if (!resp.ok) return null;
            const ct = (resp.headers.get('content-type') || '').toLowerCase();
            if (!ct.includes('text/html')) return null;
            return await resp.text();
            """
            if let fetched = try? await webView.callAsyncJavaScript(
                inPageScript,
                arguments: [:],
                in: nil,
                contentWorld: .page
            ) as? String,
               self.isValidPristineHTML(fetched, fileName: fileName) {
                self.saveHTML(fetched, for: url)
                self.lastSavedAt[fileName] = Date()
                return
            }
            
            let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
            let cookieStorage = HTTPCookieStorage()
            for cookie in cookies {
                cookieStorage.setCookie(cookie)
            }
            let sessionConfig = URLSessionConfiguration.ephemeral
            sessionConfig.httpCookieStorage = cookieStorage
            sessionConfig.httpShouldSetCookies = true
            sessionConfig.httpCookieAcceptPolicy = .always
            sessionConfig.timeoutIntervalForRequest = 15
            let session = URLSession(configuration: sessionConfig)
            
            var request = URLRequest(url: url)
            let matchingCookies = cookieStorage.cookies(for: url) ?? []
            for (header, val) in HTTPCookie.requestHeaderFields(with: matchingCookies) {
                request.setValue(val, forHTTPHeaderField: header)
            }
            request.setValue(WebKitRepresentable.chromeWorkspaceUserAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
            
            do {
                let (data, response) = try await session.data(for: request)
                if let httpResponse = response as? HTTPURLResponse {
                    if httpResponse.statusCode == 200,
                       let html = String(data: data, encoding: .utf8) {
                        let finalIsAuth = httpResponse.url.map { WebKitRepresentable.isGoogleAuthURL($0) } ?? false
                        if !finalIsAuth, self.isValidPristineHTML(html, fileName: fileName) {
                            self.saveHTML(html, for: url)
                            self.lastSavedAt[fileName] = Date()
                            return
                        }
                        OfflineSuiteEngine.logDebug("[OfflineHTMLCache] Skipped saving \(fileName): failed pristine validation (auth=\(finalIsAuth), len=\(html.count))")
                    } else {
                        OfflineSuiteEngine.logDebug("[OfflineHTMLCache] HTTP \(httpResponse.statusCode) while fetching \(fileName)")
                    }
                }
            } catch {
                OfflineSuiteEngine.logDebug("[OfflineHTMLCache] URLSession fetch error for \(fileName): \(error.localizedDescription)")
            }
            
            // Never overwrite a Sheet shell with mutated post-execution DOM (strips id="ogb_ss" & duplicates m=core)
            guard !fileName.hasPrefix("sheet_"), !self.hasCachedHTML(for: url) else {
                return
            }
            if let result = try? await webView.evaluateJavaScript("document.documentElement ? document.documentElement.outerHTML : ''"),
               let html = result as? String,
               html.count > 200 {
                self.saveHTML(html, for: url)
                self.lastSavedAt[fileName] = Date()
            }
        }
    }
    
    /// Validates that captured HTML is a complete, non-signin, pre-execution shell.
    private func isValidPristineHTML(_ html: String, fileName: String) -> Bool {
        guard html.count > 1000 else { return false }
        let lower = html.lowercased()
        guard (lower.contains("<html") || lower.contains("<!doctype html")),
              !lower.contains("accounts.google.com/v3/signin"),
              !lower.contains("id=\"workspace-custom-styles\"") else {
            return false
        }
        return true
    }

    /// Patches legacy cached HTML snapshots where post-execution DOM stripped `id="ogb_ss"` before saving.
    private func sanitizeHTMLForOfflineReload(_ html: String) -> String {
        let bareOgbSnippet = "const l = document.getElementById('ogb_ss');l.onload = ()=> {l.media = 'all'};if (l.sheet)l.media = 'all';l.removeAttribute('id');"
        let guardedOgbSnippet = "const l = document.getElementById('ogb_ss');if(l){l.onload = ()=> {l.media = 'all'};if (l.sheet)l.media = 'all';l.removeAttribute('id');}"
        if html.contains(bareOgbSnippet) {
            return html.replacingOccurrences(of: bareOgbSnippet, with: guardedOgbSnippet)
        }
        return html
    }
    
    /// Saves raw HTML string for a URL to disk
    public func saveHTML(_ html: String, for url: URL) {
        ensureDirectoryExists()
        let name = filename(for: url)
        let fileURL = cacheDirectory.appendingPathComponent(name)
        
        do {
            try html.write(to: fileURL, atomically: true, encoding: .utf8)
            let key = cacheKey(for: url)
            manifest[key] = name
            saveManifest()
            OfflineSuiteEngine.logDebug("[OfflineHTMLCache] Saved \(name) (\(html.count) bytes) for \(url.absoluteString)")
        } catch {
            OfflineSuiteEngine.logDebug("[OfflineHTMLCache] Failed to save \(name): \(error)")
        }
    }
    
    /// Checks whether cached HTML is available for the given URL
    public func hasCachedHTML(for url: URL) -> Bool {
        let name = filename(for: url)
        let fileURL = cacheDirectory.appendingPathComponent(name)
        return fileManager.fileExists(atPath: fileURL.path)
    }
    
    /// Retrieves cached HTML string for the given URL, if available
    public func cachedHTML(for url: URL) -> String? {
        let name = filename(for: url)
        let fileURL = cacheDirectory.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: fileURL.path),
              let content = try? String(contentsOf: fileURL, encoding: .utf8),
              !content.isEmpty else {
            return nil
        }
        return sanitizeHTMLForOfflineReload(content)
    }
    
    /// Retrieves cached HTML for an app by ID (e.g. "docs", "sheets", "slides", "drive")
    public func cachedHTML(forAppId appId: String) -> (html: String, url: URL)? {
        let (fileName, urlStr): (String, String)
        switch appId {
        case "docs":
            fileName = "docs_home.html"
            urlStr = "https://docs.google.com/document/u/0/"
        case "sheets":
            fileName = "sheets_home.html"
            urlStr = "https://docs.google.com/spreadsheets/u/0/"
        case "slides":
            fileName = "slides_home.html"
            urlStr = "https://docs.google.com/presentation/u/0/"
        case "drive":
            fileName = "drive_home.html"
            urlStr = "https://drive.google.com/drive/u/0/my-drive"
        default:
            return nil
        }
        
        let fileURL = cacheDirectory.appendingPathComponent(fileName)
        if fileManager.fileExists(atPath: fileURL.path),
           let content = try? String(contentsOf: fileURL, encoding: .utf8),
           let url = URL(string: urlStr) {
            return (sanitizeHTMLForOfflineReload(content), url)
        }
        
        return nil
    }
}
