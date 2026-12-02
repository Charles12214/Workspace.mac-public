import AppKit
import Carbon.HIToolbox
import Foundation
import WebKit

/// Translates classic macOS Microsoft Office (Word, PowerPoint, Excel) keyboard shortcuts into their
/// Google Workspace (Docs, Slides, Sheets) equivalents when enabled in Settings.
/// Runs inside a local `.keyDown` monitor before AppKit menu key-equivalent dispatch so shortcuts such
/// as `Cmd+R` (Align Right / Fill Right), `Cmd+H` (Find & Replace), `Cmd+M` (Indent), and
/// `Cmd+Shift+N` (New Slide) reach the active editor as native trusted key events.
@MainActor
public final class OGKeybindsManager {
    public static let shared = OGKeybindsManager()
    
    public enum EditorApp: String, CaseIterable, Identifiable, Sendable {
        case docs
        case slides
        case sheets
        
        public var id: String { rawValue }
        
        public var displayName: String {
            switch self {
            case .docs: return "Docs"
            case .slides: return "Slides"
            case .sheets: return "Sheets"
            }
        }
    }
    
    public struct ShortcutEntry: Identifiable, Sendable {
        public let id: String
        public let officeShortcut: String
        public let action: String
        public let workspaceEquivalent: String
        public let isNativePassthrough: Bool
        
        public init(
            officeShortcut: String,
            action: String,
            workspaceEquivalent: String,
            isNativePassthrough: Bool = false
        ) {
            self.id = "\(officeShortcut)-\(action)"
            self.officeShortcut = officeShortcut
            self.action = action
            self.workspaceEquivalent = workspaceEquivalent
            self.isNativePassthrough = isNativePassthrough
        }
    }
    
    private struct KeySpec {
        let characters: String
        let charactersIgnoringModifiers: String
        let keyCode: UInt16
        let modifiers: NSEvent.ModifierFlags
    }
    
    private var monitorToken: Any?
    private var isDispatchingTranslatedEvent: Bool = false
    
    private init() {}
    
    /// Installs the AppKit `.keyDown` monitor once on launch.
    public func start() {
        guard monitorToken == nil else { return }
        monitorToken = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let box = UncheckedSendableEvent(event: event)
            return MainActor.assumeIsolated {
                guard let self = self, let incoming = box.event else { return box }
                return UncheckedSendableEvent(event: self.handleKeyDown(incoming))
            }.event
        }
    }
    
    /// Cheat-sheet entries displayed in Settings -> General -> OG Keybinds.
    public static func cheatSheet(for app: EditorApp) -> [ShortcutEntry] {
        switch app {
        case .docs:
            return [
                ShortcutEntry(officeShortcut: "⌘L", action: "Align Left", workspaceEquivalent: "→ ⌘⇧L"),
                ShortcutEntry(officeShortcut: "⌘E", action: "Align Center", workspaceEquivalent: "→ ⌘⇧E"),
                ShortcutEntry(officeShortcut: "⌘R", action: "Align Right", workspaceEquivalent: "→ ⌘⇧R"),
                ShortcutEntry(officeShortcut: "⌘J", action: "Justify", workspaceEquivalent: "→ ⌘⇧J"),
                ShortcutEntry(officeShortcut: "⌘H", action: "Find & Replace", workspaceEquivalent: "→ ⌘⇧H"),
                ShortcutEntry(officeShortcut: "⌘M", action: "Increase Indent", workspaceEquivalent: "→ ⌘]"),
                ShortcutEntry(officeShortcut: "⌘⇧M", action: "Decrease Indent", workspaceEquivalent: "→ ⌘["),
                ShortcutEntry(officeShortcut: "⌘]", action: "Increase Font Size", workspaceEquivalent: "→ ⌘⇧."),
                ShortcutEntry(officeShortcut: "⌘[", action: "Decrease Font Size", workspaceEquivalent: "→ ⌘⇧,"),
                ShortcutEntry(officeShortcut: "⌘⇧L", action: "Bulleted List", workspaceEquivalent: "→ ⌘⇧8"),
                ShortcutEntry(officeShortcut: "⌃Space", action: "Clear Formatting", workspaceEquivalent: "→ ⌘\\"),
                ShortcutEntry(officeShortcut: "⌘⇧=", action: "Superscript", workspaceEquivalent: "→ ⌘.")
            ]
        case .slides:
            return [
                ShortcutEntry(officeShortcut: "⌘L", action: "Align Left", workspaceEquivalent: "→ ⌘⇧L"),
                ShortcutEntry(officeShortcut: "⌘E", action: "Align Center", workspaceEquivalent: "→ ⌘⇧E"),
                ShortcutEntry(officeShortcut: "⌘R", action: "Align Right", workspaceEquivalent: "→ ⌘⇧R"),
                ShortcutEntry(officeShortcut: "⌘J", action: "Justify", workspaceEquivalent: "→ ⌘⇧J"),
                ShortcutEntry(officeShortcut: "⌘H", action: "Find & Replace", workspaceEquivalent: "→ ⌘⇧H"),
                ShortcutEntry(officeShortcut: "⌘⇧N", action: "New Slide", workspaceEquivalent: "→ ⌃M"),
                ShortcutEntry(officeShortcut: "⌘]", action: "Increase Font Size", workspaceEquivalent: "→ ⌘⇧."),
                ShortcutEntry(officeShortcut: "⌘[", action: "Decrease Font Size", workspaceEquivalent: "→ ⌘⇧,"),
                ShortcutEntry(officeShortcut: "⌃Space", action: "Clear Formatting", workspaceEquivalent: "→ ⌘\\")
            ]
        case .sheets:
            return [
                ShortcutEntry(officeShortcut: "⌘R", action: "Fill Right", workspaceEquivalent: "Native in app", isNativePassthrough: true),
                ShortcutEntry(officeShortcut: "⌘D", action: "Fill Down", workspaceEquivalent: "Native in app", isNativePassthrough: true),
                ShortcutEntry(officeShortcut: "⌘H", action: "Find & Replace", workspaceEquivalent: "→ ⌘⇧H"),
                ShortcutEntry(officeShortcut: "⌘L", action: "Align Left", workspaceEquivalent: "→ ⌘⇧L"),
                ShortcutEntry(officeShortcut: "⌘E", action: "Align Center", workspaceEquivalent: "→ ⌘⇧E"),
                ShortcutEntry(officeShortcut: "⌘⇧1", action: "Number Format", workspaceEquivalent: "→ ⌃⇧1"),
                ShortcutEntry(officeShortcut: "⌘⇧2", action: "Time Format", workspaceEquivalent: "→ ⌃⇧2"),
                ShortcutEntry(officeShortcut: "⌘⇧3", action: "Date Format", workspaceEquivalent: "→ ⌃⇧3"),
                ShortcutEntry(officeShortcut: "⌘⇧4", action: "Currency Format", workspaceEquivalent: "→ ⌃⇧4"),
                ShortcutEntry(officeShortcut: "⌘⇧5", action: "Percent Format", workspaceEquivalent: "→ ⌃⇧5"),
                ShortcutEntry(officeShortcut: "⌘⇧6", action: "Scientific Format", workspaceEquivalent: "→ ⌃⇧6")
            ]
        }
    }
    
    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        guard !isDispatchingTranslatedEvent else { return event }
        
        let state = AppState.shared
        guard state.enableOGKeybinds,
              state.hasCompletedSetup,
              !state.showingSettings,
              !state.showingSaveGroupModal,
              !state.showingRenameGroupModal else {
            return event
        }
        
        let window = event.window ?? NSApp.keyWindow
        guard let responderView = window?.firstResponder as? NSView,
              let targetWebView = enclosingWebView(for: responderView),
              let editorApp = detectEditorApp(from: targetWebView.url) else {
            return event
        }
        
        let mods = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard !mods.isEmpty else { return event }
        
        let lowerChar = event.charactersIgnoringModifiers?.lowercased() ?? ""
        let keyCode = event.keyCode
        
        guard let spec = translatedKeySpec(for: editorApp, modifiers: mods, lowerChar: lowerChar, keyCode: keyCode) else {
            return event
        }
        
        guard let translated = NSEvent.keyEvent(
            with: .keyDown,
            location: event.locationInWindow,
            modifierFlags: spec.modifiers,
            timestamp: event.timestamp,
            windowNumber: event.windowNumber,
            context: nil,
            characters: spec.characters,
            charactersIgnoringModifiers: spec.charactersIgnoringModifiers,
            isARepeat: event.isARepeat,
            keyCode: spec.keyCode
        ) else {
            return event
        }
        
        isDispatchingTranslatedEvent = true
        defer { isDispatchingTranslatedEvent = false }
        
        if !targetWebView.performKeyEquivalent(with: translated) {
            responderView.keyDown(with: translated)
        }
        
        return nil
    }
    
    private func enclosingWebView(for view: NSView) -> WKWebView? {
        var current: NSView? = view
        while let node = current {
            if let wv = node as? WKWebView {
                return wv
            }
            current = node.superview
        }
        return nil
    }
    
    private func detectEditorApp(from url: URL?) -> EditorApp? {
        guard let url = url,
              let host = url.host?.lowercased(),
              host.contains("docs.google.com") else {
            return nil
        }
        let path = url.path.lowercased()
        if path.contains("/document/d/") {
            return .docs
        } else if path.contains("/presentation/d/") {
            return .slides
        } else if path.contains("/spreadsheets/d/") {
            return .sheets
        }
        return nil
    }
    
    private func translatedKeySpec(
        for app: EditorApp,
        modifiers: NSEvent.ModifierFlags,
        lowerChar: String,
        keyCode: UInt16
    ) -> KeySpec? {
        // Common Find & Replace (Cmd+H -> Cmd+Shift+H) across Docs, Slides, and Sheets
        if modifiers == .command && (lowerChar == "h" || keyCode == UInt16(kVK_ANSI_H)) {
            return KeySpec(
                characters: "H",
                charactersIgnoringModifiers: "H",
                keyCode: UInt16(kVK_ANSI_H),
                modifiers: [.command, .shift]
            )
        }
        
        // Common horizontal alignment: Cmd+L -> Cmd+Shift+L, Cmd+E -> Cmd+Shift+E across Docs, Slides, and Sheets
        if modifiers == .command && (lowerChar == "l" || keyCode == UInt16(kVK_ANSI_L)) {
            return KeySpec(
                characters: "L",
                charactersIgnoringModifiers: "L",
                keyCode: UInt16(kVK_ANSI_L),
                modifiers: [.command, .shift]
            )
        }
        if modifiers == .command && (lowerChar == "e" || keyCode == UInt16(kVK_ANSI_E)) {
            return KeySpec(
                characters: "E",
                charactersIgnoringModifiers: "E",
                keyCode: UInt16(kVK_ANSI_E),
                modifiers: [.command, .shift]
            )
        }
        
        switch app {
        case .docs, .slides:
            // Cmd+R -> Cmd+Shift+R (Align Right)
            if modifiers == .command && (lowerChar == "r" || keyCode == UInt16(kVK_ANSI_R)) {
                return KeySpec(
                    characters: "R",
                    charactersIgnoringModifiers: "R",
                    keyCode: UInt16(kVK_ANSI_R),
                    modifiers: [.command, .shift]
                )
            }
            // Cmd+J -> Cmd+Shift+J (Justify)
            if modifiers == .command && (lowerChar == "j" || keyCode == UInt16(kVK_ANSI_J)) {
                return KeySpec(
                    characters: "J",
                    charactersIgnoringModifiers: "J",
                    keyCode: UInt16(kVK_ANSI_J),
                    modifiers: [.command, .shift]
                )
            }
            // Cmd+] -> Cmd+Shift+. (Increase Font Size)
            if modifiers == .command && (lowerChar == "]" || keyCode == UInt16(kVK_ANSI_RightBracket)) {
                return KeySpec(
                    characters: ">",
                    charactersIgnoringModifiers: ">",
                    keyCode: UInt16(kVK_ANSI_Period),
                    modifiers: [.command, .shift]
                )
            }
            // Cmd+[ -> Cmd+Shift+, (Decrease Font Size)
            if modifiers == .command && (lowerChar == "[" || keyCode == UInt16(kVK_ANSI_LeftBracket)) {
                return KeySpec(
                    characters: "<",
                    charactersIgnoringModifiers: "<",
                    keyCode: UInt16(kVK_ANSI_Comma),
                    modifiers: [.command, .shift]
                )
            }
            // Ctrl+Space -> Cmd+\ (Clear Formatting)
            if modifiers == .control && (lowerChar == " " || keyCode == UInt16(kVK_Space)) {
                return KeySpec(
                    characters: "\\",
                    charactersIgnoringModifiers: "\\",
                    keyCode: UInt16(kVK_ANSI_Backslash),
                    modifiers: [.command]
                )
            }
            
            if app == .docs {
                // Cmd+M -> Cmd+] (Increase Indent)
                if modifiers == .command && (lowerChar == "m" || keyCode == UInt16(kVK_ANSI_M)) {
                    return KeySpec(
                        characters: "]",
                        charactersIgnoringModifiers: "]",
                        keyCode: UInt16(kVK_ANSI_RightBracket),
                        modifiers: [.command]
                    )
                }
                // Cmd+Shift+M -> Cmd+[ (Decrease Indent)
                if modifiers == [.command, .shift] && (lowerChar == "m" || keyCode == UInt16(kVK_ANSI_M)) {
                    return KeySpec(
                        characters: "[",
                        charactersIgnoringModifiers: "[",
                        keyCode: UInt16(kVK_ANSI_LeftBracket),
                        modifiers: [.command]
                    )
                }
                // Cmd+Shift+L -> Cmd+Shift+8 (Bulleted List)
                if modifiers == [.command, .shift] && (lowerChar == "l" || keyCode == UInt16(kVK_ANSI_L)) {
                    return KeySpec(
                        characters: "*",
                        charactersIgnoringModifiers: "*",
                        keyCode: UInt16(kVK_ANSI_8),
                        modifiers: [.command, .shift]
                    )
                }
                // Cmd+Shift+= -> Cmd+. (Superscript)
                if modifiers == [.command, .shift] && (lowerChar == "=" || lowerChar == "+" || keyCode == UInt16(kVK_ANSI_Equal)) {
                    return KeySpec(
                        characters: ".",
                        charactersIgnoringModifiers: ".",
                        keyCode: UInt16(kVK_ANSI_Period),
                        modifiers: [.command]
                    )
                }
            } else {
                // Slides: Cmd+Shift+N -> Ctrl+M (New Slide)
                if modifiers == [.command, .shift] && (lowerChar == "n" || keyCode == UInt16(kVK_ANSI_N)) {
                    return KeySpec(
                        characters: "m",
                        charactersIgnoringModifiers: "m",
                        keyCode: UInt16(kVK_ANSI_M),
                        modifiers: [.control]
                    )
                }
            }
            
        case .sheets:
            // Excel number formats: Cmd+Shift+1..6 -> Sheets Ctrl+Shift+1..6
            if modifiers == [.command, .shift] {
                if lowerChar == "1" || lowerChar == "!" || keyCode == UInt16(kVK_ANSI_1) {
                    return KeySpec(characters: "!", charactersIgnoringModifiers: "!", keyCode: UInt16(kVK_ANSI_1), modifiers: [.control, .shift])
                }
                if lowerChar == "2" || lowerChar == "@" || keyCode == UInt16(kVK_ANSI_2) {
                    return KeySpec(characters: "@", charactersIgnoringModifiers: "@", keyCode: UInt16(kVK_ANSI_2), modifiers: [.control, .shift])
                }
                if lowerChar == "3" || lowerChar == "#" || keyCode == UInt16(kVK_ANSI_3) {
                    return KeySpec(characters: "#", charactersIgnoringModifiers: "#", keyCode: UInt16(kVK_ANSI_3), modifiers: [.control, .shift])
                }
                if lowerChar == "4" || lowerChar == "$" || keyCode == UInt16(kVK_ANSI_4) {
                    return KeySpec(characters: "$", charactersIgnoringModifiers: "$", keyCode: UInt16(kVK_ANSI_4), modifiers: [.control, .shift])
                }
                if lowerChar == "5" || lowerChar == "%" || keyCode == UInt16(kVK_ANSI_5) {
                    return KeySpec(characters: "%", charactersIgnoringModifiers: "%", keyCode: UInt16(kVK_ANSI_5), modifiers: [.control, .shift])
                }
                if lowerChar == "6" || lowerChar == "^" || keyCode == UInt16(kVK_ANSI_6) {
                    return KeySpec(characters: "^", charactersIgnoringModifiers: "^", keyCode: UInt16(kVK_ANSI_6), modifiers: [.control, .shift])
                }
            }
        }
        
        return nil
    }
}

private struct UncheckedSendableEvent: @unchecked Sendable {
    let event: NSEvent?
}
