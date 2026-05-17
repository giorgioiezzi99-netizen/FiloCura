import SwiftUI

struct OnboardingConfiguration {
    var usesDemo: Bool
    var personName: String
    var relationName: String
    var city: String
    var userName: String
    var userRole: MemberRole
    var focusAreas: Set<OnboardingFocus>

    var seed: FiloCuraSeed {
        .starter(
            personName: personName,
            relationName: relationName,
            city: city,
            userName: userName,
            userRole: userRole
        )
    }
}

enum OnboardingFocus: String, CaseIterable, Identifiable {
    case medicines = "Farmaci"
    case appointments = "Visite"
    case documents = "Documenti"
    case expenses = "Spese"
    case tasks = "Compiti"
    case diary = "Diario"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .medicines: "pills.fill"
        case .appointments: "calendar"
        case .documents: "folder.fill"
        case .expenses: "wallet.pass.fill"
        case .tasks: "checklist"
        case .diary: "text.bubble.fill"
        }
    }

    var tint: Color {
        switch self {
        case .medicines: FCTheme.coral
        case .appointments: FCTheme.teal
        case .documents: FCTheme.blue
        case .expenses: FCTheme.green
        case .tasks: FCTheme.amber
        case .diary: FCTheme.coral
        }
    }
}

struct FirstRunOnboardingView: View {
    let finish: (OnboardingConfiguration) -> Void

    @State private var step = 0
    @State private var personName = ""
    @State private var relationName = "Mamma"
    @State private var city = ""
    @State private var userName = ""
    @State private var userRole: MemberRole = .referente
    @State private var focusAreas: Set<OnboardingFocus> = [.medicines, .appointments, .documents]

    private let relations = ["Mamma", "Papa", "Nonna", "Nonno", "Partner", "Persona cara"]

    var body: some View {
        ZStack {
            FiloGradientBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header

                    switch step {
                    case 0:
                        welcomeStep
                    case 1:
                        personStep
                    case 2:
                        roleStep
                    default:
                        focusStep
                    }
                }
                .padding(.horizontal, FCTheme.screenPadding)
                .padding(.top, 26)
                .padding(.bottom, 38)
            }
            .fcKeyboardDismissal()
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            FiloBrandLogo()
            Spacer()
            if step > 0 {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                        step -= 1
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(FCTheme.tealDark)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(FCTheme.surface))
                        .overlay(Circle().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Indietro")
            }
        }
    }

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("La cura di famiglia, senza perdere il filo.")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Organizza farmaci, visite, documenti, spese e aggiornamenti in uno spazio privato per la famiglia.")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 10) {
                OnboardingFeatureRow(symbol: "pills.fill", title: "Farmaci chiari", detail: "Vedi cosa va preso oggi e segna le dosi fatte.", tint: FCTheme.coral)
                OnboardingFeatureRow(symbol: "folder.fill", title: "Documenti sempre pronti", detail: "Foto, PDF, ricette e referti nello stesso fascicolo.", tint: FCTheme.blue)
                OnboardingFeatureRow(symbol: "person.2.fill", title: "Famiglia coordinata", detail: "Compiti, note e spese condivise con chi aiuta.", tint: FCTheme.green)
            }

            VStack(spacing: 11) {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                        step = 1
                    }
                } label: {
                    Label("Inizia da zero", systemImage: "sparkles")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Capsule().fill(FCTheme.teal))
                }
                .buttonStyle(.plain)

                Button {
                    finish(
                        OnboardingConfiguration(
                            usesDemo: true,
                            personName: "",
                            relationName: "",
                            city: "",
                            userName: "",
                            userRole: .referente,
                            focusAreas: []
                        )
                    )
                } label: {
                    Label("Prova con dati demo", systemImage: "play.circle")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.tealDark)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Capsule().fill(FCTheme.surface))
                        .overlay(Capsule().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
    }

    private var personStep: some View {
        OnboardingCard(title: "Chi stai aiutando?", subtitle: "Partiamo solo dalle informazioni essenziali. I documenti personali si possono aggiungere dopo.") {
            OnboardingTextField(title: "Nome", placeholder: "Es. Maria", symbol: "figure.and.child.holdinghands", text: $personName)
            OnboardingTextField(title: "Citta", placeholder: "Es. Milano", symbol: "mappin.and.ellipse", text: $city)

            VStack(alignment: .leading, spacing: 10) {
                Text("Relazione")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                FlowWrap(spacing: 8, rowSpacing: 8) {
                    ForEach(relations, id: \.self) { relation in
                        CategoryChip(title: relation, symbol: "heart", isSelected: relationName == relation, tint: FCTheme.teal) {
                            relationName = relation
                        }
                    }
                }
            }

            OnboardingPrimaryButton(title: "Continua", symbol: "arrow.right") {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                    step = 2
                }
            }
        }
    }

    private var roleStep: some View {
        OnboardingCard(title: "Tu chi sei?", subtitle: "Questo aiuta FiloCura a usare parole e promemoria piu adatti.") {
            OnboardingTextField(title: "Il tuo nome", placeholder: "Es. Anna", symbol: "person.fill", text: $userName)

            VStack(alignment: .leading, spacing: 10) {
                Text("Ruolo")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                VStack(spacing: 9) {
                    ForEach(MemberRole.allCases, id: \.self) { role in
                        Button {
                            userRole = role
                        } label: {
                            HStack(spacing: 12) {
                                FCIconBubble(symbol: roleSymbol(role), tint: roleTint(role), softTint: roleTint(role).opacity(0.13), size: 42)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(role.rawValue)
                                        .font(.system(size: 17, weight: .bold, design: .rounded))
                                        .foregroundStyle(FCTheme.text)
                                    Text(roleDetail(role))
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(FCTheme.mutedText)
                                }
                                Spacer()
                                Image(systemName: userRole == role ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(userRole == role ? roleTint(role) : FCTheme.border)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke((userRole == role ? roleTint(role) : FCTheme.border).opacity(0.35), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            OnboardingPrimaryButton(title: "Continua", symbol: "arrow.right") {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                    step = 3
                }
            }
        }
    }

    private var focusStep: some View {
        OnboardingCard(title: "Cosa vuoi gestire subito?", subtitle: "Scegli le aree piu urgenti. Home ti mostrera una checklist semplice per partire.") {
            FlowWrap(spacing: 8, rowSpacing: 8) {
                ForEach(OnboardingFocus.allCases) { focus in
                    CategoryChip(title: focus.rawValue, symbol: focus.symbol, isSelected: focusAreas.contains(focus), tint: focus.tint) {
                        if focusAreas.contains(focus) {
                            focusAreas.remove(focus)
                        } else {
                            focusAreas.insert(focus)
                        }
                    }
                }
            }

            FirstUseTipCard(
                title: "Non serve completare tutto ora",
                detail: "Puoi entrare con pochi dati e aggiungere farmaci, visite, documenti e familiari quando ti servono.",
                symbol: "checkmark.seal.fill",
                tint: FCTheme.green
            )

            OnboardingPrimaryButton(title: "Entra in FiloCura", symbol: "checkmark") {
                finish(
                    OnboardingConfiguration(
                        usesDemo: false,
                        personName: personName,
                        relationName: relationName,
                        city: city,
                        userName: userName,
                        userRole: userRole,
                        focusAreas: focusAreas
                    )
                )
            }
        }
    }

    private func roleSymbol(_ role: MemberRole) -> String {
        switch role {
        case .referente: "key.fill"
        case .familiare: "person.fill"
        case .badante: "heart.text.square.fill"
        }
    }

    private func roleTint(_ role: MemberRole) -> Color {
        switch role {
        case .referente: FCTheme.teal
        case .familiare: FCTheme.blue
        case .badante: FCTheme.green
        }
    }

    private func roleDetail(_ role: MemberRole) -> String {
        switch role {
        case .referente: "Coordina famiglia, fascicolo e impostazioni."
        case .familiare: "Aiuta con compiti, visite, spese e aggiornamenti."
        case .badante: "Aggiorna diario, farmaci e attivita quotidiane."
        }
    }
}

private struct OnboardingCard<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content
        }
        .padding(18)
        .fcCard(radius: 22)
    }
}

private struct OnboardingFeatureRow: View {
    let symbol: String
    let title: String
    let detail: String
    let tint: Color

    var body: some View {
        HStack(spacing: 13) {
            FCIconBubble(symbol: symbol, tint: tint, softTint: tint.opacity(0.13), size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text(detail)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .fcCard(radius: 18)
    }
}

private struct OnboardingTextField: View {
    let title: String
    let placeholder: String
    let symbol: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
            TextField(placeholder, text: $text)
                .font(.system(size: 17, weight: .medium))
                .fcInputText()
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.6), lineWidth: 1))
        }
    }
}

private struct OnboardingPrimaryButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(FCTheme.teal))
        }
        .buttonStyle(.plain)
    }
}
