import SwiftUI
import AppKit

/// Compact frosted top-bar mini music player shown only when media is actively playing (or briefly paused).
public struct TopBarMiniMusicPlayerView: View {
    @ObservedObject private var nowPlaying = NowPlayingService.shared
    @State private var hoveredButton: String? = nil
    @State private var showingPlaybackPromo: Bool = false
    @State private var isHoveringPill: Bool = false
    @State private var installedPlaybackURL: URL? = nil
    @State private var installedLauncherURL: URL? = nil

    private static let playbackWebsiteURL = URL(string: "https://appsdotmac.dev/playback")!
    private static let playbackBundleId = "com.appsdotmac.playback"
    private static let playbackBundleNames = ["Playback.app", "Playback.mac.app"]
    private static let launcherBundleId = "com.appsdotmac.launcher"
    private static let launcherBundleNames = ["apps.mac.app"]

    public init() {}

    public var body: some View {
        if nowPlaying.shouldShowMiniPlayer {
            HStack(spacing: 8) {
                if let artwork = nowPlaying.artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 16, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(hex: "1A73E8"))
                        .frame(width: 16, height: 16)
                }

                Text(nowPlaying.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 180, alignment: .leading)
                    .help(nowPlaying.artist.isEmpty ? nowPlaying.title : "\(nowPlaying.title) — \(nowPlaying.artist)")

                Divider()
                    .frame(height: 12)
                    .opacity(0.35)

                HStack(spacing: 2) {
                    miniControlButton(id: "prev", systemName: "backward.fill", help: "Previous Track") {
                        nowPlaying.previousTrack()
                    }
                    miniControlButton(
                        id: "playpause",
                        systemName: nowPlaying.isPlaying ? "pause.fill" : "play.fill",
                        help: nowPlaying.isPlaying ? "Pause" : "Play"
                    ) {
                        nowPlaying.togglePlayPause()
                    }
                    miniControlButton(id: "next", systemName: "forward.fill", help: "Next Track") {
                        nowPlaying.nextTrack()
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Capsule()
                            .fill(Color.primary.opacity(isHoveringPill && hoveredButton == nil ? 0.08 : 0.04))
                    )
            )
            .overlay(
                Capsule()
                    .stroke(Color.primary.opacity(isHoveringPill && hoveredButton == nil ? 0.14 : 0.08), lineWidth: 1)
            )
            .contentShape(Capsule())
            .onHover { hovering in
                isHoveringPill = hovering
            }
            .onTapGesture {
                refreshInstalledApps()
                showingPlaybackPromo.toggle()
            }
            .popover(isPresented: $showingPlaybackPromo, arrowEdge: .bottom) {
                playbackPromoPopover
            }
            .transition(.opacity.combined(with: .scale(scale: 0.94)))
            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: nowPlaying.shouldShowMiniPlayer)
        }
    }

    private var playbackPromoPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "AF52DE"), Color(hex: "5E5CE6")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 34, height: 34)
                    Image(systemName: "music.note.list")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Want more music controls?")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text(installedPlaybackURL != nil ? "playback.mac is installed on your Mac." : "Install playback.mac now!")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "AF52DE"))
                }
            }

            Text("Live time-synced lyrics, waveform scrubbing, and floating controls for Apple Music & Spotify.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: handlePrimaryPromoAction) {
                HStack(spacing: 6) {
                    Image(systemName: primaryActionIcon)
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(primaryActionTitle)
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "AF52DE"), Color(hex: "5E5CE6")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            if installedPlaybackURL != nil || installedLauncherURL != nil {
                HStack(spacing: 12) {
                    if installedPlaybackURL != nil, let launcherURL = installedLauncherURL {
                        Button {
                            openApplication(at: launcherURL)
                        } label: {
                            Label("Open apps.mac", systemImage: "square.grid.2x2")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button {
                        openWebsite()
                    } label: {
                        HStack(spacing: 3) {
                            Text(installedPlaybackURL != nil && installedLauncherURL != nil ? "appsdotmac.dev/playback" : "Visit appsdotmac.dev/playback")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(width: 270)
    }

    private var primaryActionTitle: String {
        if installedPlaybackURL != nil {
            return "Open playback.mac"
        } else if installedLauncherURL != nil {
            return "Install via apps.mac Launcher"
        } else {
            return "Install playback.mac"
        }
    }

    private var primaryActionIcon: String {
        if installedPlaybackURL != nil {
            return "play.circle.fill"
        } else if installedLauncherURL != nil {
            return "arrow.down.app.fill"
        } else {
            return "arrow.up.right.square.fill"
        }
    }

    private func handlePrimaryPromoAction() {
        if let playbackURL = installedPlaybackURL {
            openApplication(at: playbackURL)
        } else if let launcherURL = installedLauncherURL {
            openApplication(at: launcherURL)
        } else {
            openWebsite()
        }
    }

    private func openApplication(at url: URL) {
        showingPlaybackPromo = false
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config, completionHandler: nil)
    }

    private func openWebsite() {
        showingPlaybackPromo = false
        NSWorkspace.shared.open(Self.playbackWebsiteURL)
    }

    private func refreshInstalledApps() {
        installedPlaybackURL = Self.detectInstalledApp(
            bundleNames: Self.playbackBundleNames,
            bundleIdentifier: Self.playbackBundleId
        )
        installedLauncherURL = Self.detectInstalledApp(
            bundleNames: Self.launcherBundleNames,
            bundleIdentifier: Self.launcherBundleId
        )
    }

    private static func detectInstalledApp(bundleNames: [String], bundleIdentifier: String) -> URL? {
        let fm = FileManager.default
        let userAppsDir = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")

        for name in bundleNames {
            let sysURL = URL(fileURLWithPath: "/Applications/\(name)")
            if fm.fileExists(atPath: sysURL.path) {
                return sysURL
            }
            let userURL = userAppsDir.appendingPathComponent(name)
            if fm.fileExists(atPath: userURL.path) {
                return userURL
            }
        }

        if let lsURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            let path = lsURL.path
            let isExcluded = path.contains("/.Trash/")
                || path.hasPrefix("/Volumes/")
                || path.contains("/DerivedData/")
                || path.contains("/.build/")
                || path.hasPrefix("/private/tmp/")
                || path.hasPrefix("/tmp/")
            if !isExcluded && fm.fileExists(atPath: path) {
                return lsURL
            }
        }
        return nil
    }

    private func miniControlButton(
        id: String,
        systemName: String,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(hoveredButton == id ? Color.primary : Color.secondary)
                .frame(width: 20, height: 20)
                .background(
                    Circle().fill(hoveredButton == id ? Color.primary.opacity(0.09) : Color.clear)
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredButton = hovering ? id : (hoveredButton == id ? nil : hoveredButton)
        }
        .help(help)
    }
}
