import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum FCTheme {
    static let background = Color(red: 0.988, green: 0.972, blue: 0.944)
    static let surface = Color(red: 1.000, green: 0.996, blue: 0.984)
    static let elevatedSurface = surface
    static let text = Color(red: 0.035, green: 0.055, blue: 0.060)
    static let mutedText = Color(red: 0.290, green: 0.330, blue: 0.350)
    static let border = Color(red: 0.870, green: 0.830, blue: 0.760)
    static let teal = Color(red: 0.000, green: 0.390, blue: 0.365)
    static let tealDark = Color(red: 0.000, green: 0.245, blue: 0.230)
    static let tealSoft = Color(red: 0.840, green: 0.925, blue: 0.905)
    static let green = Color(red: 0.280, green: 0.520, blue: 0.245)
    static let greenSoft = Color(red: 0.885, green: 0.935, blue: 0.850)
    static let amber = Color(red: 0.910, green: 0.565, blue: 0.055)
    static let amberSoft = Color(red: 1.000, green: 0.925, blue: 0.740)
    static let coral = Color(red: 0.870, green: 0.260, blue: 0.165)
    static let coralSoft = Color(red: 1.000, green: 0.900, blue: 0.865)
    static let blue = Color(red: 0.175, green: 0.470, blue: 0.640)
    static let blueSoft = Color(red: 0.875, green: 0.930, blue: 0.960)
    static let lavenderSoft = Color(red: 0.930, green: 0.910, blue: 0.970)

    static let cardRadius: CGFloat = 22
    static let smallRadius: CGFloat = 14
    static let screenPadding: CGFloat = 20

    static func tint(for category: CareCategory) -> Color {
        switch category {
        case .salute: blue
        case .farmaci: coral
        case .umore: amber
        case .pasti: green
        case .visita: teal
        case .casa: green
        case .altro: mutedText
        }
    }

    static func softTint(for category: CareCategory) -> Color {
        switch category {
        case .salute: blueSoft
        case .farmaci: coralSoft
        case .umore: amberSoft
        case .pasti: greenSoft
        case .visita: tealSoft
        case .casa: greenSoft
        case .altro: Color.gray.opacity(0.14)
        }
    }

    static func tint(for category: EventCategory) -> Color {
        switch category {
        case .visitaMedica: coral
        case .esame: amber
        case .farmaco: green
        case .turnoAssistenza: teal
        case .scadenza: amber
        case .trasporto: blue
        case .altro: mutedText
        }
    }

    static func softTint(for category: EventCategory) -> Color {
        switch category {
        case .visitaMedica: coralSoft
        case .esame: amberSoft
        case .farmaco: greenSoft
        case .turnoAssistenza: tealSoft
        case .scadenza: amberSoft
        case .trasporto: blueSoft
        case .altro: Color.gray.opacity(0.14)
        }
    }

    static func tint(for category: ExpenseCategory) -> Color {
        switch category {
        case .medicines, .pharmacy: teal
        case .privateVisit, .exams: amber
        case .assistance: green
        case .transport: coral
        case .groceries: blue
        case .other: mutedText
        }
    }

    static func statusTint(_ status: PrototypeStatus) -> Color {
        switch status {
        case .pending: amber
        case .completed, .confirmed: green
        case .urgent, .missed: coral
        }
    }

    static func taskTint(_ priority: TaskPriority) -> Color {
        switch priority {
        case .low: green
        case .medium: amber
        case .high: coral
        }
    }
}

struct CardSurface: ViewModifier {
    var radius: CGFloat = FCTheme.cardRadius

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(FCTheme.elevatedSurface)
                    .shadow(color: Color.black.opacity(0.055), radius: 18, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(FCTheme.border.opacity(0.55), lineWidth: 1)
            )
    }
}

extension View {
    func fcCard(radius: CGFloat = FCTheme.cardRadius) -> some View {
        modifier(CardSurface(radius: radius))
    }

    func fcScreenBackground() -> some View {
        background(FCTheme.background.ignoresSafeArea())
    }

    func fcInputText() -> some View {
        foregroundStyle(FCTheme.text)
            .tint(FCTheme.teal)
    }

    func fcDismissKeyboardOnTap() -> some View {
        #if canImport(UIKit)
        background(KeyboardDismissTapInstaller())
        #else
        self
        #endif
    }

    func fcKeyboardDismissal() -> some View {
        scrollDismissesKeyboard(.interactively)
            .fcDismissKeyboardOnTap()
    }
}

#if canImport(UIKit)
private struct KeyboardDismissTapInstaller: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        DispatchQueue.main.async {
            context.coordinator.install(from: view)
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            context.coordinator.install(from: uiView)
        }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.uninstall()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private weak var recognizer: UITapGestureRecognizer?

        func install(from view: UIView) {
            guard recognizer == nil, let window = view.window else { return }

            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleTap))
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            window.addGestureRecognizer(recognizer)
            self.recognizer = recognizer
        }

        func uninstall() {
            guard let recognizer else { return }
            recognizer.view?.removeGestureRecognizer(recognizer)
            self.recognizer = nil
        }

        @objc private func handleTap() {
            guard UIResponder.fcFindCurrentFirstResponder() != nil else { return }
            UIApplication.shared.fcEndEditing()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let firstResponder = UIResponder.fcFindCurrentFirstResponder() as? UIView else { return false }
            let touchPointInFirstResponder = touch.location(in: firstResponder)
            if firstResponder.bounds.contains(touchPointInFirstResponder) {
                return false
            }

            var view: UIView? = touch.view
            while let currentView = view {
                if currentView is UITextField || currentView is UITextView || currentView is UISearchBar {
                    return false
                }
                view = currentView.superview
            }
            return true
        }
    }
}

private extension UIResponder {
    static weak var fcCurrentFirstResponder: UIResponder?

    static func fcFindCurrentFirstResponder() -> UIResponder? {
        fcCurrentFirstResponder = nil
        UIApplication.shared.sendAction(#selector(fcCaptureFirstResponder), to: nil, from: nil, for: nil)
        return fcCurrentFirstResponder
    }

    @objc private func fcCaptureFirstResponder() {
        UIResponder.fcCurrentFirstResponder = self
    }
}

private extension UIApplication {
    func fcEndEditing() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
#endif

struct FiloGradientBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                FCTheme.background,
                Color(red: 0.975, green: 0.965, blue: 0.930),
                Color(red: 0.955, green: 0.975, blue: 0.955)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}
