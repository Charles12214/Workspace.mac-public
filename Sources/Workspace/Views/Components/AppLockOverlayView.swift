import SwiftUI
import AppKit

/// Full-window frosted privacy lock overlay triggered on launch, sleep/screen-lock, or ⌃⌘L
/// when Touch ID App Lock is enabled in Settings.
public struct AppLockOverlayView: View {
    @ObservedObject public var state: AppState
    @ObservedObject private var passkeyService = PasskeyAuthService.shared
    public var autoPrompt: Bool = true

    @State private var errorMessage: String? = nil
    @State private var didAutoPrompt: Bool = false

    public init(state: AppState, autoPrompt: Bool = true) {
        self.state = state
        self.autoPrompt = autoPrompt
    }

    public var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .opacity(0.9)
                .ignoresSafeArea()

            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "1A73E8").opacity(0.14))
                        .frame(width: 72, height: 72)

                    Image(systemName: passkeyService.isBiometricsAvailable ? "touchid" : "lock.shield.fill")
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(Color(hex: "1A73E8"))
                }

                VStack(spacing: 6) {
                    Text("Workspace.mac is Locked")
                        .font(.system(size: 20, weight: .bold, design: .rounded))

                    Text("Authenticate to view your Workspace apps and documents.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if !state.userProfile.email.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Text(state.userProfile.email)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.primary.opacity(0.06)))
                }

                Button(action: triggerUnlock) {
                    HStack(spacing: 8) {
                        if passkeyService.isAuthenticating {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Image(systemName: passkeyService.isBiometricsAvailable ? "touchid" : "key.fill")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        Text("Unlock with \(passkeyService.biometricTypeString)")
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(Color(hex: "1A73E8"))
                    .clipShape(Capsule())
                    .shadow(color: Color(hex: "1A73E8").opacity(0.3), radius: 8, y: 3)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                .disabled(passkeyService.isAuthenticating)

                if let errorMessage, !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color(hex: "EA4335"))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 320)
                }
            }
            .padding(36)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.75))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.18), radius: 24, y: 10)
            .padding(24)
        }
        .contentShape(Rectangle())
        .onTapGesture {}
        .onAppear {
            guard autoPrompt, !didAutoPrompt else { return }
            didAutoPrompt = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                guard state.isAppLocked, !passkeyService.isAuthenticating else { return }
                triggerUnlock()
            }
        }
    }

    private func triggerUnlock() {
        errorMessage = nil
        state.unlockApp { success, err in
            if !success {
                errorMessage = err ?? "Authentication canceled"
            }
        }
    }
}
