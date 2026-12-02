import Foundation
import AppKit
import Darwin

private final class MediaRemoteBridge: @unchecked Sendable {
    typealias RegisterFn = @convention(c) (DispatchQueue) -> Void
    typealias GetInfoFn = @convention(c) (DispatchQueue, @escaping (CFDictionary?) -> Void) -> Void
    typealias GetPlayingFn = @convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void
    typealias SendCommandFn = @convention(c) (UInt32, CFDictionary?) -> Bool

    private let handle: UnsafeMutableRawPointer?
    private let registerFn: RegisterFn?
    private let getInfoFn: GetInfoFn?
    private let getPlayingFn: GetPlayingFn?
    private let sendCommandFn: SendCommandFn?

    init() {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        let h = dlopen(path, RTLD_LAZY)
        self.handle = h
        if let h {
            self.registerFn = dlsym(h, "MRMediaRemoteRegisterForNowPlayingNotifications")
                .map { unsafeBitCast($0, to: RegisterFn.self) }
            self.getInfoFn = dlsym(h, "MRMediaRemoteGetNowPlayingInfo")
                .map { unsafeBitCast($0, to: GetInfoFn.self) }
            self.getPlayingFn = dlsym(h, "MRMediaRemoteGetNowPlayingApplicationIsPlaying")
                .map { unsafeBitCast($0, to: GetPlayingFn.self) }
            self.sendCommandFn = dlsym(h, "MRMediaRemoteSendCommand")
                .map { unsafeBitCast($0, to: SendCommandFn.self) }
        } else {
            self.registerFn = nil
            self.getInfoFn = nil
            self.getPlayingFn = nil
            self.sendCommandFn = nil
        }
    }

    func registerNotifications() {
        registerFn?(DispatchQueue.main)
    }

    func fetchNowPlayingInfo(_ completion: @escaping (CFDictionary?) -> Void) {
        getInfoFn?(DispatchQueue.main, completion)
    }

    func fetchIsPlaying(_ completion: @escaping (Bool) -> Void) {
        getPlayingFn?(DispatchQueue.main, completion)
    }

    @discardableResult
    func sendCommand(_ command: UInt32) -> Bool {
        sendCommandFn?(command, nil) ?? false
    }
}

/// Observes system-wide Now Playing state via Apple Music / Spotify notifications,
/// documented AppleScript state/controls (for macOS 15.4+ where MediaRemote is restricted),
/// and MediaRemote as an automatic fallback for earlier macOS releases.
@MainActor
public final class NowPlayingService: ObservableObject {
    public static let shared = NowPlayingService()

    @Published public private(set) var title: String = ""
    @Published public private(set) var artist: String = ""
    @Published public private(set) var artwork: NSImage? = nil
    @Published public private(set) var isPlaying: Bool = false
    @Published public private(set) var shouldShowMiniPlayer: Bool = false

    private enum PlayerSource {
        case none
        case appleMusic
        case spotify
        case mediaRemote

        var bundleId: String? {
            switch self {
            case .appleMusic: return "com.apple.Music"
            case .spotify: return "com.spotify.client"
            case .none, .mediaRemote: return nil
            }
        }
    }

    private enum Command: UInt32 {
        case togglePlayPause = 2
        case nextTrack = 4
        case previousTrack = 5
    }

    private let bridge = MediaRemoteBridge()
    private let scriptQueue = DispatchQueue(label: "com.workspacemac.nowplaying.script", qos: .utility)
    private var activeSource: PlayerSource = .none
    private var deniedBundleIds: Set<String> = []
    private var observers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var pauseHideTask: Task<Void, Never>? = nil
    private var hasSeenActivePlayback: Bool = false

    private init() {
        bridge.registerNotifications()
        setupObservers()
        refreshNowPlaying()
    }

    private func setupObservers() {
        let localNames = [
            "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
            "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
            "kMRMediaRemoteNowPlayingApplicationDidChangeNotification"
        ]
        for name in localNames {
            let obs = NotificationCenter.default.addObserver(
                forName: NSNotification.Name(name),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.queryMediaRemote()
                }
            }
            observers.append(obs)
        }

        let appActiveObs = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNowPlaying()
            }
        }
        observers.append(appActiveObs)

        let wakeObs = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNowPlaying()
            }
        }
        workspaceObservers.append(wakeObs)

        let termObs = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let terminatedId = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            Task { @MainActor [weak self] in
                guard let self, let terminatedId else { return }
                if self.activeSource.bundleId == terminatedId {
                    self.clearTrackState()
                }
            }
        }
        workspaceObservers.append(termObs)

        let distSources: [(name: String, source: PlayerSource)] = [
            ("com.apple.Music.playerInfo", .appleMusic),
            ("com.spotify.client.PlaybackStateChanged", .spotify)
        ]
        for entry in distSources {
            let src = entry.source
            let obs = DistributedNotificationCenter.default().addObserver(
                forName: NSNotification.Name(entry.name),
                object: nil,
                queue: .main
            ) { [weak self] note in
                let info = note.userInfo
                let trackTitle = (info?["Name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let trackArtist = (info?["Artist"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let playerState = (info?["Player State"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                Task { @MainActor [weak self] in
                    self?.applyDistributedNotification(
                        source: src,
                        title: trackTitle,
                        artist: trackArtist,
                        stateString: playerState
                    )
                }
            }
            distributedObservers.append(obs)
        }
    }

    public func refreshNowPlaying() {
        queryMediaRemote()
        queryRunningScriptablePlayers()
    }

    private func queryMediaRemote() {
        bridge.fetchNowPlayingInfo { [weak self] rawDict in
            var nextTitle = ""
            var nextArtist = ""
            var artworkData: Data? = nil
            var ratePlaying: Bool? = nil

            if let dict = rawDict as? [String: Any] {
                nextTitle = (dict["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                nextArtist = (dict["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                artworkData = dict["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
                if let rate = dict["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double {
                    ratePlaying = rate > 0
                }
            }

            Task { @MainActor [weak self] in
                self?.applyMediaRemoteInfo(
                    title: nextTitle,
                    artist: nextArtist,
                    artworkData: artworkData,
                    ratePlaying: ratePlaying
                )
            }
        }
    }

    private func applyMediaRemoteInfo(
        title nextTitle: String,
        artist nextArtist: String,
        artworkData: Data?,
        ratePlaying: Bool?
    ) {
        // On macOS 15.4+, MediaRemote returns empty info for ad-hoc binaries; never overwrite active Music/Spotify state.
        guard !nextTitle.isEmpty else { return }

        if activeSource == .none || activeSource == .mediaRemote {
            activeSource = .mediaRemote
        }
        title = nextTitle
        artist = nextArtist
        if let artworkData, let image = NSImage(data: artworkData) {
            artwork = image
        }
        if let ratePlaying {
            isPlaying = ratePlaying
        }
        reconcileVisibility()
    }

    private func applyDistributedNotification(
        source: PlayerSource,
        title nextTitle: String,
        artist nextArtist: String,
        stateString: String
    ) {
        let lowerState = stateString.lowercased()
        if lowerState == "stopped" {
            if activeSource == source {
                clearTrackState()
            }
            return
        }

        let playing = (lowerState == "playing")
        activeSource = source
        if !nextTitle.isEmpty {
            if title != nextTitle {
                artwork = nil
            }
            title = nextTitle
            artist = nextArtist
        }
        isPlaying = playing
        reconcileVisibility()
    }

    private func queryRunningScriptablePlayers() {
        let candidates: [(source: PlayerSource, bundleId: String)] = [
            (.appleMusic, "com.apple.Music"),
            (.spotify, "com.spotify.client")
        ]
        let running = candidates.filter { entry in
            !deniedBundleIds.contains(entry.bundleId) &&
            !NSRunningApplication.runningApplications(withBundleIdentifier: entry.bundleId).isEmpty
        }
        guard !running.isEmpty else {
            if activeSource == .appleMusic || activeSource == .spotify {
                clearTrackState()
            }
            return
        }

        scriptQueue.async { [weak self] in
            var matched: (source: PlayerSource, playing: Bool, title: String, artist: String)? = nil
            var newlyDenied: [String] = []

            for candidate in running {
                let sourceText = Self.queryScriptSource(forBundleId: candidate.bundleId)
                var errorInfo: NSDictionary? = nil
                guard let script = NSAppleScript(source: sourceText) else { continue }
                let result = script.executeAndReturnError(&errorInfo)
                if let errNum = errorInfo?[NSAppleScript.errorNumber] as? Int, errNum == -1743 {
                    newlyDenied.append(candidate.bundleId)
                    continue
                }
                guard let raw = result.stringValue else { continue }
                let parts = raw.components(separatedBy: "|||")
                guard parts.count >= 3 else { continue }
                let stateLower = parts[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let tTitle = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                let tArtist = parts[2].trimmingCharacters(in: .whitespacesAndNewlines)
                let playing = (stateLower == "playing")

                if playing && !tTitle.isEmpty {
                    matched = (candidate.source, true, tTitle, tArtist)
                    break
                } else if matched == nil && !tTitle.isEmpty && stateLower == "paused" {
                    matched = (candidate.source, false, tTitle, tArtist)
                }
            }

            Task { @MainActor [weak self] in
                guard let self else { return }
                for bid in newlyDenied {
                    self.deniedBundleIds.insert(bid)
                }
                guard let matched else { return }
                // Only update if playing or if this app is already our active source
                if matched.playing || self.activeSource == matched.source {
                    self.activeSource = matched.source
                    if self.title != matched.title {
                        self.artwork = nil
                    }
                    self.title = matched.title
                    self.artist = matched.artist
                    self.isPlaying = matched.playing
                    self.reconcileVisibility()
                }
            }
        }
    }

    private nonisolated static func queryScriptSource(forBundleId bundleId: String) -> String {
        """
        tell application id "\(bundleId)"
            try
                set pState to (player state as text)
                if pState is "playing" or pState is "paused" then
                    set tName to (name of current track as text)
                    set tArtist to ""
                    try
                        set tArtist to (artist of current track as text)
                    end try
                    return pState & "|||" & tName & "|||" & tArtist
                end if
            end try
        end tell
        return "stopped||||||"
        """
    }

    private func sendScriptCommand(_ scriptVerb: String, toBundleId bundleId: String) {
        guard !deniedBundleIds.contains(bundleId) else { return }
        scriptQueue.async { [weak self] in
            let sourceText = """
            tell application id "\(bundleId)"
                try
                    \(scriptVerb)
                end try
            end tell
            """
            var errorInfo: NSDictionary? = nil
            if let script = NSAppleScript(source: sourceText) {
                _ = script.executeAndReturnError(&errorInfo)
                if let errNum = errorInfo?[NSAppleScript.errorNumber] as? Int, errNum == -1743 {
                    Task { @MainActor [weak self] in
                        self?.deniedBundleIds.insert(bundleId)
                    }
                }
            }
        }
    }

    private func clearTrackState() {
        pauseHideTask?.cancel()
        pauseHideTask = nil
        hasSeenActivePlayback = false
        activeSource = .none
        isPlaying = false
        title = ""
        artist = ""
        artwork = nil
        if shouldShowMiniPlayer {
            shouldShowMiniPlayer = false
        }
    }

    private func reconcileVisibility() {
        guard !title.isEmpty else {
            clearTrackState()
            return
        }

        if isPlaying {
            pauseHideTask?.cancel()
            pauseHideTask = nil
            hasSeenActivePlayback = true
            if !shouldShowMiniPlayer {
                shouldShowMiniPlayer = true
            }
        } else if hasSeenActivePlayback {
            // Keep paused track visible briefly so the user can resume from the top bar.
            if shouldShowMiniPlayer && pauseHideTask == nil {
                pauseHideTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 20_000_000_000)
                    guard !Task.isCancelled, let self = self else { return }
                    if !self.isPlaying {
                        self.shouldShowMiniPlayer = false
                    }
                    self.pauseHideTask = nil
                }
            }
        } else if shouldShowMiniPlayer {
            shouldShowMiniPlayer = false
        }
    }

    public func togglePlayPause() {
        if let bundleId = resolvedCommandBundleId() {
            isPlaying.toggle()
            reconcileVisibility()
            sendScriptCommand("playpause", toBundleId: bundleId)
        } else {
            bridge.sendCommand(Command.togglePlayPause.rawValue)
        }
        scheduleCommandRefresh()
    }

    public func nextTrack() {
        if let bundleId = resolvedCommandBundleId() {
            sendScriptCommand("next track", toBundleId: bundleId)
        } else {
            bridge.sendCommand(Command.nextTrack.rawValue)
        }
        scheduleCommandRefresh()
    }

    public func previousTrack() {
        if let bundleId = resolvedCommandBundleId() {
            sendScriptCommand("previous track", toBundleId: bundleId)
        } else {
            bridge.sendCommand(Command.previousTrack.rawValue)
        }
        scheduleCommandRefresh()
    }

    private func resolvedCommandBundleId() -> String? {
        if let bid = activeSource.bundleId {
            return bid
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty {
            return "com.apple.Music"
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty {
            return "com.spotify.client"
        }
        return nil
    }

    private func scheduleCommandRefresh() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            self?.refreshNowPlaying()
        }
    }
}
