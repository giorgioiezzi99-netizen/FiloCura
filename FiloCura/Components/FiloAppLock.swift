import Combine
import LocalAuthentication
import SwiftUI

/// Blocco app opzionale: Face ID / Touch ID con fallback al codice del
/// dispositivo. L'app contiene dati sanitari e documenti personali.
@MainActor
final class FiloAppLock: ObservableObject {
    static let enabledKey = "filocura.appLockEnabled"

    @Published var isUnlocked = false
    @Published private(set) var isAuthenticating = false

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isUnlocked = !isEnabled
    }

    var isEnabled: Bool {
        get { defaults.bool(forKey: Self.enabledKey) }
        set { defaults.set(newValue, forKey: Self.enabledKey) }
    }

    static var isAuthenticationAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lockIfEnabled() {
        guard isEnabled else { return }
        isUnlocked = false
    }

    func unlock() {
        guard !isUnlocked, !isAuthenticating else { return }
        isAuthenticating = true

        let context = LAContext()
        context.localizedReason = "Sblocca FiloCura per vedere i dati della famiglia."
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            // Nessuna protezione configurata sul dispositivo: non restare chiusi fuori.
            isUnlocked = true
            isAuthenticating = false
            return
        }

        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Sblocca FiloCura per vedere i dati della famiglia.") { [weak self] success, _ in
            Task { @MainActor in
                guard let self else { return }
                self.isAuthenticating = false
                if success {
                    self.isUnlocked = true
                }
            }
        }
    }

    /// Attivazione dal toggle: chiede subito l'autenticazione per evitare
    /// di attivare un blocco che l'utente non riesce a superare.
    func setEnabled(_ enabled: Bool, completion: @escaping (Bool) -> Void) {
        guard enabled else {
            isEnabled = false
            isUnlocked = true
            completion(true)
            return
        }

        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            completion(false)
            return
        }

        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Conferma per attivare il blocco di FiloCura.") { [weak self] success, _ in
            Task { @MainActor in
                guard let self else { return }
                if success {
                    self.isEnabled = true
                    self.isUnlocked = true
                }
                completion(success)
            }
        }
    }
}

struct FiloAppLockScreen: View {
    @ObservedObject var appLock: FiloAppLock

    var body: some View {
        ZStack {
            FiloGradientBackground()
                .ignoresSafeArea()

            VStack(spacing: 18) {
                FCIconBubble(symbol: "lock.shield.fill", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 72)
                Text("FiloCura e bloccata")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("I dati della famiglia sono protetti. Sblocca con Face ID o con il codice del dispositivo.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)

                Button {
                    appLock.unlock()
                } label: {
                    Label("Sblocca", systemImage: "faceid")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 34)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(FCTheme.teal))
                }
                .buttonStyle(.plain)
                .disabled(appLock.isAuthenticating)
            }
        }
    }
}
