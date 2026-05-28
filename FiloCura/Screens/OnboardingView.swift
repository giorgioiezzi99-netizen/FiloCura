import SwiftUI

struct OnboardingFamilyMemberDraft: Identifiable, Equatable {
    let id: UUID
    var name: String
    var role: MemberRole

    init(id: UUID = UUID(), name: String, role: MemberRole = .familiare) {
        self.id = id
        self.name = name
        self.role = role
    }
}

struct OnboardingConfiguration {
    var usesDemo: Bool
    var personName: String
    var relationName: String
    var city: String
    var userName: String
    var userRole: MemberRole
    var additionalMembers: [OnboardingFamilyMemberDraft]
    var focusAreas: Set<OnboardingFocus>

    var seed: FiloCuraSeed {
        let extraMembers = additionalMembers.enumerated().compactMap { index, draft -> FamilyMember? in
            let cleanName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleanName.isEmpty == false else { return nil }
            return FamilyMember(
                id: draft.id,
                name: cleanName,
                relation: draft.role.rawValue,
                role: draft.role,
                phone: "",
                email: "",
                avatarSeed: "onboarding-\(index)",
                notificationsEnabled: true
            )
        }

        return FiloCuraSeed.starter(
            personName: personName,
            relationName: relationName,
            city: city,
            userName: userName,
            userRole: userRole,
            additionalMembers: extraMembers
        )
    }
}

enum OnboardingFocus: String, CaseIterable, Identifiable {
    case medicines = "Farmaci"
    case appointments = "Visite"
    case documents = "Documenti"
    case expenses = "Spese"
    case tasks = "Compiti"
    case diary = "Bacheca"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .medicines: "pills.fill"
        case .appointments: "calendar"
        case .documents: "folder.fill"
        case .expenses: "wallet.pass.fill"
        case .tasks: "checklist"
        case .diary: "rectangle.stack.fill"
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
    @State private var selectedPlan: OnboardingPlan = .monthly
    @State private var personName = ""
    @State private var relationName = "Mamma"
    @State private var city = ""
    @State private var userName = ""
    @State private var userRole: MemberRole = .referente
    @State private var invitedMembers: [OnboardingFamilyMemberDraft] = []
    @State private var inviteName = ""
    @State private var inviteRole: MemberRole = .familiare
    @State private var focusAreas: Set<OnboardingFocus> = Set(OnboardingFocus.allCases)

    private let relations = ["Mamma", "Papa", "Nonna", "Nonno", "Partner", "Persona cara"]
    private let introPages = OnboardingIntroPage.pages

    private var finalIntroStep: Int { introPages.count }
    private var profileStep: Int { introPages.count + 1 }
    private var roleStepIndex: Int { introPages.count + 2 }
    private var familyStepIndex: Int { introPages.count + 3 }
    private var welcomeStepIndex: Int { introPages.count + 4 }

    var body: some View {
        ZStack {
            if step <= finalIntroStep {
                Color.white.ignoresSafeArea()
                introFlow
            } else {
                FiloGradientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        header

                        switch step {
                        case profileStep:
                            personStep
                        case roleStepIndex:
                            roleStep
                        case familyStepIndex:
                            familyStep
                        default:
                            welcomeStep
                        }
                    }
                    .padding(.horizontal, FCTheme.screenPadding)
                    .padding(.top, 26)
                    .padding(.bottom, 38)
                }
                .fcKeyboardDismissal()
            }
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

    private var introFlow: some View {
        VStack(spacing: 0) {
            OnboardingProgressDots(current: step, total: introPages.count + 1)
                .padding(.top, 56)
                .padding(.bottom, 24)

            TabView(selection: $step) {
                ForEach(introPages) { page in
                    OnboardingIntroSlide(page: page) {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
                            step = min(step + 1, finalIntroStep)
                        }
                    }
                    .tag(page.id)
                }

                OnboardingStartPanel(
                    selectedPlan: $selectedPlan,
                    start: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
                            step = profileStep
                        }
                    }
                )
                .tag(finalIntroStep)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .padding(.horizontal, 28)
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
                    step = roleStepIndex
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
                    step = familyStepIndex
                }
            }
        }
    }

    private var familyStep: some View {
        OnboardingCard(title: "Chi altro aiuta?", subtitle: "Aggiungi le persone che devono vedere promemoria e aggiornamenti. Puoi saltare e completare dopo.") {
            if invitedMembers.isEmpty {
                FirstUseTipCard(
                    title: "La cura funziona meglio insieme",
                    detail: "Puoi aggiungere fratelli, parenti o assistenti ora, poi completare telefono, email e permessi più avanti.",
                    symbol: "person.2.fill",
                    tint: FCTheme.teal
                )
            } else {
                VStack(spacing: 8) {
                    ForEach(invitedMembers) { member in
                        OnboardingInvitedMemberRow(
                            member: member,
                            remove: {
                                invitedMembers.removeAll { $0.id == member.id }
                            }
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                OnboardingTextField(title: "Nome", placeholder: "Es. Luca", symbol: "person.badge.plus", text: $inviteName)

                Text("Ruolo")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)

                HStack(spacing: 8) {
                    ForEach(MemberRole.allCases, id: \.self) { role in
                        OnboardingRoleChip(
                            title: shortRoleTitle(role),
                            symbol: roleSymbol(role),
                            tint: roleTint(role),
                            isSelected: inviteRole == role
                        ) {
                            inviteRole = role
                        }
                    }
                }
            }

            Button {
                addInvitedMember()
            } label: {
                Label("Aggiungi persona", systemImage: "plus")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(canAddInvite ? FCTheme.teal : FCTheme.mutedText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(canAddInvite ? FCTheme.tealSoft.opacity(0.85) : FCTheme.surface))
                    .overlay(Capsule().stroke(canAddInvite ? FCTheme.teal.opacity(0.28) : FCTheme.border.opacity(0.45), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!canAddInvite)

            OnboardingPrimaryButton(title: "Continua", symbol: "arrow.right") {
                continueFromFamilyStep()
            }
        }
    }

    private var welcomeStep: some View {
        OnboardingCard(title: "Benvenuto in FiloCura", subtitle: "La base è pronta. Ora puoi entrare e aggiungere farmaci, visite, documenti o persone quando servono.") {
            VStack(spacing: 10) {
                OnboardingWelcomeRow(
                    symbol: "heart.text.square.fill",
                    title: assistedPersonName,
                    detail: "Profilo della persona assistita",
                    tint: FCTheme.teal
                )

                OnboardingWelcomeRow(
                    symbol: roleSymbol(userRole),
                    title: currentUserName,
                    detail: "\(userRole.rawValue) della cerchia",
                    tint: roleTint(userRole)
                )

                OnboardingWelcomeRow(
                    symbol: "person.2.fill",
                    title: invitedMembers.isEmpty ? "Famiglia da completare" : "\(invitedMembers.count) persone aggiunte",
                    detail: invitedMembers.isEmpty ? "Puoi invitare altri dalla sezione Membri." : "Potrai completare contatti e permessi dopo.",
                    tint: FCTheme.blue
                )
            }

            FirstUseTipCard(
                title: "Parti senza stress",
                detail: "Home ti guiderà passo passo: completa il profilo, poi aggiungi solo le cose davvero utili per oggi.",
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
                        additionalMembers: invitedMembers,
                        focusAreas: focusAreas
                    )
                )
            }
        }
    }

    private var canAddInvite: Bool {
        inviteName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    private var assistedPersonName: String {
        let cleanName = personName.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleanName.isEmpty ? "Persona assistita" : cleanName
    }

    private var currentUserName: String {
        let cleanName = userName.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleanName.isEmpty ? "Io" : cleanName
    }

    private func addInvitedMember() {
        let cleanName = inviteName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanName.isEmpty == false else { return }
        invitedMembers.append(OnboardingFamilyMemberDraft(name: cleanName, role: inviteRole))
        inviteName = ""
        inviteRole = .familiare
    }

    private func continueFromFamilyStep() {
        if canAddInvite {
            addInvitedMember()
        }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
            step = welcomeStepIndex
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
        case .badante: "Aggiorna bacheca, farmaci e attivita quotidiane."
        }
    }

    private func shortRoleTitle(_ role: MemberRole) -> String {
        switch role {
        case .referente: "Referente"
        case .familiare: "Famiglia"
        case .badante: "Assistente"
        }
    }
}

private enum OnboardingPlan {
    case monthly
    case annual
}

private let onboardingTitleColor = Color(red: 0.025, green: 0.105, blue: 0.145)
private let onboardingBodyColor = Color(red: 0.250, green: 0.290, blue: 0.350)

private enum OnboardingArtworkKind {
    case family
    case medications
    case agenda
    case updates

    var assetName: String {
        switch self {
        case .family: "OnboardingFamily"
        case .medications: "OnboardingMedications"
        case .agenda: "OnboardingAgenda"
        case .updates: "OnboardingUpdates"
        }
    }
}

private struct OnboardingIntroPage: Identifiable {
    let id: Int
    let title: String
    let subtitle: String
    let artwork: OnboardingArtworkKind
    let footer: String?

    static let pages = [
        OnboardingIntroPage(
            id: 0,
            title: "Prendersi cura,\ninsieme",
            subtitle: "Organizza farmaci, visite e aggiornamenti familiari in un unico posto.",
            artwork: .family,
            footer: "Pensata per famiglie e caregiver"
        ),
        OnboardingIntroPage(
            id: 1,
            title: "Farmaci sempre\nsotto controllo",
            subtitle: "Ricevi promemoria, segna le prese e condividi lo stato con la famiglia.",
            artwork: .medications,
            footer: "Promemoria chiari, senza confusione"
        ),
        OnboardingIntroPage(
            id: 2,
            title: "Visite e compiti\nchiari",
            subtitle: "Agenda, scadenze e responsabilità visibili a tutti.",
            artwork: .agenda,
            footer: "Meno messaggi, più coordinamento"
        ),
        OnboardingIntroPage(
            id: 3,
            title: "Tutti aggiornati",
            subtitle: "Note, foto, documenti e spese restano ordinati nella bacheca familiare.",
            artwork: .updates,
            footer: "Ogni informazione al posto giusto"
        )
    ]
}

private struct OnboardingProgressDots: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<total, id: \.self) { index in
                ZStack {
                    Circle()
                        .fill(dotColor(for: index))

                    if index < current {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: dotSize(for: index), height: dotSize(for: index))
                .animation(.spring(response: 0.28, dampingFraction: 0.82), value: current)

                if index < total - 1 {
                    Rectangle()
                        .fill(index < current ? FCTheme.teal : Color(red: 0.855, green: 0.865, blue: 0.870))
                        .frame(width: 44, height: 2)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Passaggio \(current + 1) di \(total)")
    }

    private func dotSize(for index: Int) -> CGFloat {
        if index == current { return 22 }
        if index < current { return 18 }
        return 15
    }

    private func dotColor(for index: Int) -> Color {
        if index <= current { return FCTheme.teal }
        return Color(red: 0.855, green: 0.865, blue: 0.870)
    }
}

private struct OnboardingIntroSlide: View {
    let page: OnboardingIntroPage
    let continueAction: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Text(page.title)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(onboardingTitleColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(7)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 3)

                Text(page.subtitle)
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(onboardingBodyColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(.bottom, 26)

            OnboardingHeroArtwork(kind: page.artwork)
                .frame(maxWidth: .infinity)
                .frame(height: 338)
                .padding(.bottom, 10)

            Spacer(minLength: 0)

            Button(action: continueAction) {
                Text("Continua")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FCTheme.teal))
            }
            .buttonStyle(.plain)

            if let footer = page.footer {
                Text(footer)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(onboardingBodyColor)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)
            }
        }
        .frame(maxHeight: .infinity)
    }
}

private struct OnboardingStartPanel: View {
    @Binding var selectedPlan: OnboardingPlan
    let start: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 7) {
                Text("Inizia con FiloCura")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(onboardingTitleColor)
                    .multilineTextAlignment(.center)
                Text("Sblocca collaborazione familiare, promemoria e archivio condiviso.")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(onboardingBodyColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(.bottom, 2)

            ZStack {
                Circle()
                    .fill(FCTheme.tealSoft.opacity(0.75))
                    .frame(width: 82, height: 82)
                Circle()
                    .stroke(Color(red: 0.820, green: 0.845, blue: 0.850), style: StrokeStyle(lineWidth: 2, dash: [7, 8]))
                    .frame(width: 102, height: 102)
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(FCTheme.teal)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(FCTheme.green)
                    .background(Circle().fill(.white))
                    .offset(x: 33, y: 31)
            }
            .frame(height: 108)

            VStack(alignment: .leading, spacing: 7) {
                OnboardingBenefitRow(symbol: "bell", title: "Promemoria illimitati")
                OnboardingBenefitRow(symbol: "person.2", title: "Famiglia condivisa")
                OnboardingBenefitRow(symbol: "folder", title: "Documenti e spese")
                OnboardingBenefitRow(symbol: "shield.checkered", title: "Backup sicuro")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 34)

            VStack(spacing: 8) {
                OnboardingPlanButton(
                    title: "7 giorni gratis",
                    subtitle: "poi 4,99 € / mese",
                    badge: nil,
                    selected: selectedPlan == .monthly
                ) {
                    selectedPlan = .monthly
                }

                OnboardingPlanButton(
                    title: "Annuale",
                    subtitle: "49,99 € / anno",
                    badge: "Risparmia",
                    selected: selectedPlan == .annual
                ) {
                    selectedPlan = .annual
                }
            }

            Button(action: start) {
                Text("Prova gratis")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FCTheme.teal))
            }
            .buttonStyle(.plain)

            VStack(spacing: 6) {
                OnboardingAuthButton(symbol: "apple.logo", title: "Continua con Apple")
                OnboardingGoogleButton(title: "Continua con Google")
                OnboardingAuthButton(symbol: "envelope", title: "Email")
            }

            Text("Ripristina  ·  Termini  ·  Privacy")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .padding(.top, 1)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct OnboardingHeroArtwork: View {
    let kind: OnboardingArtworkKind

    var body: some View {
        Image(kind.assetName)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

private struct OnboardingBenefitRow: View {
    let symbol: String
    let title: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 22, height: 22)
                .background(Circle().fill(FCTheme.tealSoft.opacity(0.8)))
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(onboardingTitleColor)
            Spacer(minLength: 0)
        }
    }
}

private struct OnboardingPlanButton: View {
    let title: String
    let subtitle: String
    let badge: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(selected ? FCTheme.teal : FCTheme.border)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(onboardingTitleColor)
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(onboardingBodyColor)
                }
                Spacer()
                if let badge {
                    Text(badge)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(FCTheme.text)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(FCTheme.amberSoft))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? FCTheme.tealSoft.opacity(0.72) : .white))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(selected ? FCTheme.teal : FCTheme.border.opacity(0.65), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }
}

private struct OnboardingAuthButton: View {
    let symbol: String
    let title: String

    var body: some View {
        Button {} label: {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 22)
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(onboardingTitleColor)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct OnboardingGoogleButton: View {
    let title: String

    var body: some View {
        Button {} label: {
            HStack(spacing: 10) {
                Text("G")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.coral)
                    .frame(width: 22)
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(onboardingTitleColor)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
        }
        .buttonStyle(.plain)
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

private struct OnboardingInvitedMemberRow: View {
    let member: OnboardingFamilyMemberDraft
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            FCIconBubble(symbol: symbol, tint: tint, softTint: tint.opacity(0.14), size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(member.name)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                Text(member.role.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FCTheme.mutedText)
            }
            Spacer(minLength: 8)
            Button(action: remove) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(FCTheme.surface))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Rimuovi \(member.name)")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
    }

    private var symbol: String {
        switch member.role {
        case .referente: "key.fill"
        case .familiare: "person.fill"
        case .badante: "heart.text.square.fill"
        }
    }

    private var tint: Color {
        switch member.role {
        case .referente: FCTheme.teal
        case .familiare: FCTheme.blue
        case .badante: FCTheme.green
        }
    }
}

private struct OnboardingRoleChip: View {
    let title: String
    let symbol: String
    let tint: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(isSelected ? .white : tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(isSelected ? tint : tint.opacity(0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(isSelected ? tint : tint.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct OnboardingWelcomeRow: View {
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(detail)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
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
