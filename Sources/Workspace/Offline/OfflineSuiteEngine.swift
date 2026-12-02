import Foundation
import WebKit

/// OfflineSuite.mac — Native Swift Backend
/// Handles WKScriptMessageHandler messages from OfflineSuiteBridge.js
/// via the unified "offlineSuite" message channel.
///
/// Responsibilities:
///   1. Receives bridgeReady, autoSave, documentTracked messages from JS
///   2. Persists documents locally to ~/Documents/Workspace.mac/
///   3. Routes document tracking to OfflineManager
///
/// MIT License — 100% original clean-room code.
@MainActor
public final class OfflineSuiteEngine: NSObject, ObservableObject, WKScriptMessageHandler {
    public static let shared = OfflineSuiteEngine()

    #if DEBUG
    private static let debugLogURL: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs
            .appendingPathComponent("Workspace.mac", isDirectory: true)
            .appendingPathComponent("offline_debug.log")
    }()
    #endif

    /// Writes a timestamped diagnostic line to stdout and a capped local log file in Debug builds.
    public static func logDebug(_ message: String) {
        print(message)
        #if DEBUG
        let dir = debugLogURL.deletingLastPathComponent()
        let fm = FileManager.default
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        if let attrs = try? fm.attributesOfItem(atPath: debugLogURL.path),
           let size = attrs[.size] as? UInt64,
           size > 65_536 {
            try? fm.removeItem(at: debugLogURL)
        }
        let ts = ISO8601DateFormatter().string(from: Date())
        guard let data = "[\(ts)] \(message)\n".data(using: .utf8) else { return }
        if fm.fileExists(atPath: debugLogURL.path),
           let handle = try? FileHandle(forWritingTo: debugLogURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: debugLogURL, options: .atomic)
        }
        #endif
    }
    
    /// Whether the JS bridge has signaled readiness
    @Published public var isBridgeReady: Bool = false
    
    /// Bridge and emulated extension versions reported by the JS side
    @Published public private(set) var bridgeVersion: String = ""
    @Published public private(set) var extensionVersion: String = ""
    @Published public private(set) var isUsingFallback: Bool = OfflineSuiteInjector.isUsingFallbackScript
    @Published public private(set) var failedSections: [String] = []
    @Published public private(set) var handshakesCount: Int = 0
    @Published public private(set) var idbSeeded: Bool = false
    
    /// True once the full resilient bridge initialized cleanly with zero section failures
    public var isHealthy: Bool {
        isBridgeReady && !isUsingFallback && failedSections.isEmpty
    }
    
    // MARK: - WKScriptMessageHandler
    
    nonisolated public func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        // Bridge into @MainActor cleanly across both older SDKs (nonisolated protocol)
        // and newer SDKs (@MainActor-isolated WKScriptMessage properties).
        Task { @MainActor in
            guard message.name == "offlineSuite",
                  let dict = message.body as? [String: Any],
                  let action = dict["action"] as? String else {
                return
            }
            
            switch action {
            case "bridgeReady":
                self.handleBridgeReady(dict)
                
            case "bridgeHealth":
                self.handleBridgeHealth(dict)
                
            case "autoSave":
                self.handleAutoSave(dict)
                
            case "documentTracked":
                self.handleDocumentTracked(dict)
                
            case "documentListScanned":
                self.handleDocumentListScanned(dict)
                
            case "documentSavedOffline":
                self.handleDocumentSavedOffline(dict)
                
            case "networkStateChanged":
                if let isOffline = dict["isOffline"] as? Bool {
                    OfflineManager.shared.applyNetworkState(currentlyOffline: isOffline, fromWebView: true)
                }
                
            case "workerDebug":
                let event = dict["event"] as? String ?? "unknown"
                let message = dict["message"] as? String ?? ""
                let url = dict["url"] as? String ?? ""
                OfflineSuiteEngine.logDebug("[OfflineSuite][Worker] \(event) — \(message) (\(url))")
                
            default:
                break
            }
        }
    }
    
    // MARK: - Document Saved Offline
    
    private func handleDocumentSavedOffline(_ dict: [String: Any]) {
        let title = dict["title"] as? String ?? "Document"
        let docId = dict["docId"] as? String ?? ""
        print("[OfflineSuite] Document saved offline: \(title) (\(docId))")
        OfflineManager.shared.handleTrackedDocumentMessage(dict)
    }
    
    // MARK: - Bridge Ready & Health
    
    private func handleBridgeReady(_ dict: [String: Any]) {
        isBridgeReady = true
        extensionVersion = dict["version"] as? String ?? "unknown"
        let reportedBridgeVersion = dict["bridgeVersion"] as? String
        bridgeVersion = (reportedBridgeVersion?.isEmpty == false ? reportedBridgeVersion : nil) ?? extensionVersion
        if let fallback = dict["isFallback"] as? Bool {
            isUsingFallback = fallback
        } else {
            isUsingFallback = OfflineSuiteInjector.isUsingFallbackScript || extensionVersion.contains("fallback")
        }
        if let failed = dict["sectionsFailed"] as? [String] {
            failedSections = failed
        }
        print("[OfflineSuite] Bridge ready — v\(bridgeVersion) (ext \(extensionVersion))")
    }
    
    private func handleBridgeHealth(_ dict: [String: Any]) {
        if let reportedBridgeVersion = dict["bridgeVersion"] as? String, !reportedBridgeVersion.isEmpty {
            bridgeVersion = reportedBridgeVersion
        }
        if let failed = dict["sectionsFailed"] as? [String] {
            failedSections = failed
        }
        if let count = dict["handshakesCompleted"] as? Int {
            handshakesCount = max(handshakesCount, count)
        }
        if let seeded = dict["idbSeeded"] as? Bool, seeded {
            idbSeeded = true
        }
    }
    
    // MARK: - Document List Scanned
    
    private func handleDocumentListScanned(_ dict: [String: Any]) {
        OfflineManager.shared.handleTrackedDocumentMessage(dict)
    }
    
    // MARK: - Auto Save
    
    private func handleAutoSave(_ dict: [String: Any]) {
        // Route to OfflineManager's existing save logic
        OfflineManager.shared.handleOfflineDocumentSaverMessage(dict)
    }
    
    // MARK: - Document Tracked
    
    private func handleDocumentTracked(_ dict: [String: Any]) {
        // Route to OfflineManager's existing tracking logic
        OfflineManager.shared.handleTrackedDocumentMessage(dict)
    }
}
