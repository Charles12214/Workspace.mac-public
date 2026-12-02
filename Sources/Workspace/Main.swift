import SwiftUI
import AppKit

@main
struct WorkspaceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @ObservedObject private var state = AppState.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            SidebarCommands()
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    state.showingSettings = true
                }
                .keyboardShortcut(",", modifiers: [.command])
                .disabled(!state.hasCompletedSetup)
            }
            CommandGroup(after: .appSettings) {
                Divider()
                Button("Lock Workspace") {
                    state.lockApp()
                }
                .keyboardShortcut("l", modifiers: [.control, .command])
                .disabled(!state.hasCompletedSetup || !state.isTouchIDLockEnabled || state.isAppLocked)
            }
            CommandGroup(replacing: .newItem) {
                Button("New Google Doc") {
                    if let app = state.apps.first(where: { $0.id == "docs" }) {
                        state.launchNewItem(for: app)
                    }
                }
                .keyboardShortcut("n", modifiers: [.command])
                
                Button("New Google Sheet") {
                    if let app = state.apps.first(where: { $0.id == "sheets" }) {
                        state.launchNewItem(for: app)
                    }
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                
                Button("Go to Workspace.mac Home") {
                    state.goHome()
                }
                .keyboardShortcut("h", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save Group") {
                    state.triggerSaveGroup()
                }
                .keyboardShortcut("s", modifiers: [.command])
                .disabled(!state.isMultitaskingActive)
                
                Button("Save Group As...") {
                    state.triggerSaveGroupAs()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(!state.isMultitaskingActive)
                
                Button("Rename Group...") {
                    state.triggerRenameGroup()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(!state.isMultitaskingActive || state.activeGroupId == nil)
                
                Divider()
                
                Button("Quit Group") {
                    state.quitActiveGroup()
                }
                .keyboardShortcut("w", modifiers: [.command, .option])
                .disabled(!state.isMultitaskingActive)
            }
            CommandGroup(replacing: .printItem) {
                Button("Print...") {
                    state.triggerNativePrint()
                }
                .keyboardShortcut("p", modifiers: [.command])
            }
            CommandGroup(after: .toolbar) {
                Button("Zoom In") {
                    AppState.shared.zoomIn()
                }
                .keyboardShortcut("+", modifiers: [.command])
                
                Button("Zoom In (Equal Key)") {
                    AppState.shared.zoomIn()
                }
                .keyboardShortcut("=", modifiers: [.command])
                
                Button("Zoom Out") {
                    AppState.shared.zoomOut()
                }
                .keyboardShortcut("-", modifiers: [.command])
                
                Divider()
                
                Button("Actual Size") {
                    AppState.shared.resetZoom()
                }
                .keyboardShortcut("0", modifiers: [.command])
            }
        }
    }
}

// MARK: - AppKit Visual Effect Background
struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        view.material = .underWindowBackground
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - App Delegate
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        // Start Microsoft Office -> Google Workspace keybind translator (active when toggled on)
        OGKeybindsManager.shared.start()
        
        // Eagerly prewarm and cache Google Workspace offline shells
        OfflineCacheService.shared.prewarmOfflineCache()
        
        // Start observing system / Apple Music / Spotify Now Playing state for the top-bar mini player
        _ = NowPlayingService.shared
        
        // Lock Workspace automatically when Mac sleeps, display sleeps, or screen locks
        let workspaceNC = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            workspaceNC.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in
                    let st = AppState.shared
                    if st.isTouchIDLockEnabled && st.lockOnMacSleep {
                        st.lockApp()
                    }
                }
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                let st = AppState.shared
                if st.isTouchIDLockEnabled && st.lockOnMacSleep {
                    st.lockApp()
                }
            }
        }
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
