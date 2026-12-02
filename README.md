# Workspace.mac — Native Google Workspace Client for macOS

A fast, lightweight, distraction-free native macOS client for **Google Workspace & Gemini AI**. Designed to eliminate browser tab clutter by bringing all 18 Google Workspace apps into a single, unified desktop experience with liquid glass materials, multi-window Groups, and modern macOS theming.

**100% Free, Fully Open-Source, and Local.** Zero paywalls, zero ads, zero telemetry.

---

## 🔒 Privacy & Open-Source Transparency

With version **V1.3.0**, Workspace.mac is **100% open-source**. When a desktop app requests system permissions, users deserve complete transparency.

- **Location Permission & Encrypted Weather Vault:**
  - Weather defaults to **Off** so Workspace.mac never prompts for Location permission until you opt in.
  - When enabled, it uses the free, open [Open-Meteo](https://open-meteo.com) API for local temperature and forecasts.
  - Saved GPS coordinates and up to **5 manually added weather cities** are encrypted at rest with AES-256-GCM (Apple CryptoKit) in a `0700`/`0600` sandboxed vault inside `~/Library/Application Support/Workspace.mac/SecureLocationVault/` (avoiding Keychain ACL prompts across local open-source rebuilds) so app updates never ask for Location permission again.
- **Zero Telemetry & Zero Trackers:**
  - No analytics SDKs, no event trackers, no user fingerprinting, and no background pings.
- **Local Sandboxed Authentication:**
  - All Google sessions, cookies, and OAuth tokens remain strictly inside Apple's native WebKit website data store on your Mac.

---

## ✨ Features at a Glance

- **18 Unified Workspace Apps**: Docs, Sheets, Slides, Drive, Gmail, Calendar, Meet, Chat, Keep, NotebookLM, Forms, Sites, Contacts, Tasks, Classroom, Cloud, Admin, and Gemini.
- **OfflineSuite.mac (True Offline Google Docs, Sheets & Slides + In-Place Sync)**:
  - Native Swift WebKit extension bridge enabling real offline Google Docs, Google Sheets, and Google Slides editing inside your local IndexedDB store (completed in **V1.3.2**).
  - Seamlessly reconnects and syncs local offline edits straight back to Google Drive without interrupting or redirecting your open document.
- **Dynamic Weather Atmosphere (Home Background)**:
  - Optional weather-reactive `Canvas` sky backdrop on the Home screen: time-aware Day/Night solar and lunar gradients, drifting mist/clouds for fog, falling droplets for rain & thunderstorms, falling flurries for snow, and fading dendritic frost crystals in freezing conditions.
- **Ambient Weather & Local Time Dashboard**:
  - Live quick-glance weather pill in the top bar (configurable to display local Time or Date) and Home dashboard.
  - Store and switch between up to 5 encrypted weather locations, with an hourly forecast popover.
  - 100% private, default-off, and battery-friendly.
- **Top-Bar Mini Music Player**:
  - Compact frosted now-playing pill in the center of the top bar for Apple Music and Spotify with Previous, Play/Pause, Next controls, and quick access to Playback.mac.
- **OG Keybinds**:
  - Optional toggle in Settings for classic macOS Workspace keyboard shortcuts alongside standard web shortcuts.
- **Multi-App Tiling & "Groups" (Up to 4 Apps)**:
  - Drag and drop apps from the sidebar onto split-screen drop zones (2, 3, or 4 panes).
  - Save multi-window layouts as **Groups** directly onto your Home dashboard.
  - Native macOS File menu integration (`⌘S`, `⇧⌘S`, `⇧⌘R`, `⌥⌘W`) with dynamic state handling.
  - Double-click inline group renaming on Home.
  - Persistent `WebKitPool` and `WebKitHostView` architecture ensuring zero reloads or lost edits when moving or resizing panes.
- **Gemini AI Integration**: Dedicated Gemini assistant view, customized AI Tier badges (Plus, Pro, Ultra), and ambient avatar gradient rings.
- **4 Adaptive Layout Modes**:
  - **Everything**: Docked sidebar + top navigation bar.
  - **Essentials**: Compact top navigation bar only, with quick sidebar access.
  - **At a glance (Minimalist)**: Edge-to-edge fullscreen immersion with top-middle hover controls and a draggable bookmark tab.
  - **Separated Apps**: Launch Workspace apps into independent standalone macOS windows.
- **Tabbed Settings (`⌘,`) & Customizable Home Dashboard**:
  - Side-tabbed Settings panel (`General`, `Home Screen`, `Appearance`, `Weather & Clock`, `Accounts & Profile`, `Offline & Privacy`, `Updates & About`).
  - Collapsible sections (with **Continue Where You Left Off** always accessible), per-section visibility toggles, automatic hiding for empty **Pinned Apps** and **Groups**, quick search, and compact icon-only tile mode.
- **True macOS Appearance**: Real-time automatic Light/Dark mode detection matching your Mac's system appearance.
- **Local Workspace Profile**: Personalized First/Last/Nickname greeting engine with animated letter-by-letter blur transitions, custom avatar photos, and multi-account switcher (up to 5 isolated accounts).
- **Authentic Google Sign-In**: Powered by Apple's sandboxed WebKit container. Passwords, 2FA, and sessions are processed directly by Google. Logging in once keeps you signed in across all apps.
- **Touch ID App Lock & Unlock**: Optional macOS Touch ID (with Mac password fallback) protection on app launch, Mac sleep/screen lock, or `⌃⌘L`. *(Google web sign-in inside WebKit uses Google password/2FA due to macOS WebAuthn domain restrictions.)*

---

## 📥 Installation

Download the latest release from the [Releases](https://github.com/Charles12214/Workspace.mac/releases) tab:

1. Open **`Workspace.mac.dmg`**.
2. Drag **`Workspace.mac.app`** into your **Applications** folder.
3. Launch **Workspace.mac** and enjoy!

*(Alternatively, run the **`Workspace.mac.pkg`** installer for guided 1-click installation).*

---

## 🛠 Building from Source

Requires macOS 14.0+ and Xcode Command Line Tools.

```bash
# Clone the repository
git clone https://github.com/Charles12214/Workspace.mac.git
cd Workspace.mac

# Build the release app bundle
./build_app.sh

# Or build the full DMG & PKG installers
./build_installer.sh
```

---

## 📄 License

Distributed under the **MIT License**. See [`LICENSE`](LICENSE) for more information.
