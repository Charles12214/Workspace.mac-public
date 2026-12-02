import Foundation
import LocalAuthentication

@MainActor
public final class PasskeyAuthService: ObservableObject {
    public static let shared = PasskeyAuthService()
    
    @Published public var isAuthenticating: Bool = false
    @Published public var lastAuthError: String? = nil
    
    public var isBiometricsAvailable: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    public var canAuthenticateLocally: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }
    
    public var biometricTypeString: String {
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            if #available(macOS 10.15, *) {
                switch context.biometryType {
                case .touchID:
                    return "Touch ID"
                case .faceID:
                    return "Face ID"
                case .opticID:
                    return "Optic ID"
                case .none:
                    return "Mac Password"
                @unknown default:
                    return "Touch ID"
                }
            }
            return "Touch ID"
        }
        return "Mac Password"
    }
    
    public func authenticateWithPasskey(
        reason: String = "unlock Workspace.mac",
        completion: @escaping @Sendable @MainActor (Bool, String?) -> Void
    ) {
        guard !isAuthenticating else { return }

        let context = LAContext()
        context.localizedCancelTitle = "Cancel"
        var error: NSError?
        
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            let msg = error?.localizedDescription ?? "Local Mac authentication is unavailable."
            lastAuthError = msg
            completion(false, msg)
            return
        }

        isAuthenticating = true
        lastAuthError = nil
        
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, evalError in
            Task { @MainActor in
                self.isAuthenticating = false
                if success {
                    self.lastAuthError = nil
                    completion(true, nil)
                } else {
                    let msg = evalError?.localizedDescription ?? "Authentication canceled or failed"
                    self.lastAuthError = msg
                    completion(false, msg)
                }
            }
        }
    }
}
