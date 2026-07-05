import SwiftUI

struct FiloScreen<Content: View>: View {
    let title: String
    var subtitle: String?
    var trailing: AnyView?
    var usesBrandLogo: Bool
    var showsAreaSwitcher: Bool
    @ViewBuilder var content: Content

    init(title: String, subtitle: String? = nil, trailing: AnyView? = nil, usesBrandLogo: Bool = false, showsAreaSwitcher: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
        self.usesBrandLogo = usesBrandLogo
        self.showsAreaSwitcher = showsAreaSwitcher
        self.content = content()
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            if usesBrandLogo {
                                FiloBrandLogo()
                            } else {
                                Text(title)
                                    .font(.system(size: 38, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.tealDark)
                            }
                            if let subtitle {
                                Text(subtitle)
                                    .font(.system(size: 18, weight: .regular))
                                    .foregroundStyle(FCTheme.mutedText)
                            }
                            if showsAreaSwitcher {
                                FiloAreaSwitcherPlacement()
                                    .padding(.top, 8)
                            }
                        }
                        Spacer()
                        trailing
                    }
                    .padding(.top, 10)

                    content
                }
                .padding(.horizontal, FCTheme.screenPadding)
                .padding(.bottom, 88)
            }
            .fcKeyboardDismissal()
            .fcScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct FiloAreaSwitcherPlacement: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var showAreaSwitcher = false

    var body: some View {
        AreaSwitcherButton(area: store.currentArea, canAddHousehold: store.canCreateHouseholdArea) {
            showAreaSwitcher = true
        }
        .sheet(isPresented: $showAreaSwitcher) {
            AreaSwitcherSheet()
                .environmentObject(store)
        }
    }
}

struct FiloBrandLogo: View {
    var body: some View {
        Image("FiloCuraLogoHorizontal")
            .resizable()
            .scaledToFit()
            .frame(width: 184, height: 54, alignment: .leading)
            .shadow(color: FCTheme.teal.opacity(0.10), radius: 10, x: 0, y: 5)
            .accessibilityLabel("FiloCura")
    }
}

struct HeaderIconButton: View {
    let symbol: String
    var badge: Int?
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(FCTheme.tealDark)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(FCTheme.surface))
                    .overlay(Circle().stroke(FCTheme.border.opacity(0.7), lineWidth: 1))
                if let badge, badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(minWidth: 22, minHeight: 22)
                        .background(Circle().fill(FCTheme.coral))
                        .offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityTitle)
    }

    private var accessibilityTitle: String {
        switch symbol {
        case "bell", "bell.badge":
            "Notifiche"
        case "plus":
            "Aggiungi"
        case "person.badge.plus":
            "Invita membro"
        case "person.2.fill":
            "Membri"
        case "line.3.horizontal.decrease.circle":
            "Filtri"
        default:
            "Azione"
        }
    }
}

extension View {
    func medicationEarlyDoseConfirmation(
        pendingMedication: Binding<Medication?>,
        confirm: @escaping (Medication) -> Void
    ) -> some View {
        modifier(
            MedicationEarlyDoseConfirmationModifier(
                pendingMedication: pendingMedication,
                confirm: confirm
            )
        )
    }
}

private struct MedicationEarlyDoseConfirmationModifier: ViewModifier {
    @EnvironmentObject private var store: FiloCuraStore
    @Binding var pendingMedication: Medication?
    let confirm: (Medication) -> Void

    private var isPresented: Binding<Bool> {
        Binding(
            get: { pendingMedication != nil },
            set: { isPresented in
                if !isPresented {
                    pendingMedication = nil
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content
            .alert("Confermi presa anticipata?", isPresented: isPresented) {
                Button("Annulla", role: .cancel) {
                    pendingMedication = nil
                }
                Button("Conferma presa") {
                    guard let medication = pendingMedication else { return }
                    pendingMedication = nil
                    confirm(medication)
                }
            } message: {
                if let medication = pendingMedication,
                   let warning = store.earlyDoseWarning(for: medication) {
                    Text(warning.message)
                } else {
                    Text("La dose e programmata più tardi. Confermi che e già stata data?")
                }
            }
    }
}

struct FiloSegmentedControl<Option: Identifiable & Equatable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options) { option in
                let isSelected = option == selection

                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                        selection = option
                    }
                } label: {
                    Text(title(option))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(isSelected ? Color.white : FCTheme.tealDark)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(isSelected ? FCTheme.teal : FCTheme.surface)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(FCTheme.tealSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(FCTheme.border, lineWidth: 1)
        )
    }
}

struct FCIconBubble: View {
    let symbol: String
    var tint: Color = FCTheme.teal
    var softTint: Color = FCTheme.tealSoft
    var size: CGFloat = 58

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.43, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(Circle().fill(softTint))
    }
}

struct AvatarView: View {
    let name: String
    var seed: String
    var size: CGFloat = 48

    private var initials: String {
        name.split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map(String.init)
            .joined()
    }

    private var gradient: LinearGradient {
        let colors: [Color]
        switch seed {
        case "anna": colors = [Color(red: 0.97, green: 0.73, blue: 0.52), Color(red: 0.78, green: 0.37, blue: 0.25)]
        case "luca": colors = [Color(red: 0.62, green: 0.82, blue: 0.94), Color(red: 0.19, green: 0.43, blue: 0.60)]
        case "marco": colors = [Color(red: 0.95, green: 0.70, blue: 0.25), Color(red: 0.40, green: 0.25, blue: 0.16)]
        case "olena": colors = [Color(red: 0.72, green: 0.87, blue: 0.66), Color(red: 0.16, green: 0.44, blue: 0.32)]
        default: colors = [FCTheme.tealSoft, FCTheme.teal]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        Text(initials)
            .font(.system(size: max(15, size * 0.34), weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(gradient))
            .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 2))
            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
            .accessibilityLabel(name)
    }
}

struct PersonSummaryCard: View {
    let person: CarePerson
    var isHousehold: Bool = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(FCTheme.tealSoft)
                Image(systemName: isHousehold ? "house.fill" : "figure.and.child.holdinghands")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(FCTheme.teal)
            }
            .frame(width: 62, height: 62)

            VStack(alignment: .leading, spacing: 4) {
                Text(person.age > 0 ? "\(person.name), \(person.age)" : person.name)
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)
                Text(person.relationName)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                Text(person.city)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FCTheme.teal)
            }
            Spacer()
            Image(systemName: "chevron.down")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
        }
        .padding(16)
        .fcCard()
    }
}

struct SectionTitle: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.tealDark)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(FCTheme.teal)
            }
        }
    }
}

struct StatusChip: View {
    let title: String
    var tint: Color
    var symbol: String?

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .bold))
            }
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .allowsTightening(true)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Capsule().fill(tint.opacity(0.12)))
        .overlay(Capsule().stroke(tint.opacity(0.24), lineWidth: 1))
    }
}

struct QuickActionTile: View {
    let action: QuickAction
    let tint: Color
    let softTint: Color
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: 10) {
                Image(systemName: action.symbol)
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(height: 30)
                Text(action.rawValue)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 96)
            .background(
                    RoundedRectangle(cornerRadius: FCTheme.smallRadius, style: .continuous)
                    .fill(softTint)
            )
            .overlay(
                RoundedRectangle(cornerRadius: FCTheme.smallRadius, style: .continuous)
                    .stroke(tint.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct DetailLine: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(FCTheme.mutedText)
                .frame(width: 18)
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        }
    }
}

struct MemberStack: View {
    let members: [FamilyMember]
    var maxVisible = 4

    var body: some View {
        HStack(spacing: -10) {
            ForEach(members.prefix(maxVisible)) { member in
                AvatarView(name: member.name, seed: member.avatarSeed, size: 34)
            }
            if members.count > maxVisible {
                Text("+\(members.count - maxVisible)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(FCTheme.tealDark)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(FCTheme.surface))
                    .overlay(Circle().stroke(FCTheme.border, lineWidth: 1))
            }
        }
    }
}

struct DocumentPill: View {
    let name: String
    var tint: Color = FCTheme.teal

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: name.lowercased().contains("pdf") ? "doc.richtext" : "photo")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
            Text(name)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(FCTheme.text)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(FCTheme.border.opacity(0.5), lineWidth: 1))
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    var subtitle: String?
    var symbol: String
    var tint: Color = FCTheme.teal
    var filled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(filled ? FCTheme.tealDark : tint)
                .frame(width: 38, height: 38)
                .background(Circle().fill(filled ? Color.white : tint.opacity(0.12)))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(filled ? Color.white.opacity(0.92) : FCTheme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(value)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(filled ? .white : FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(filled ? Color.white.opacity(0.85) : FCTheme.mutedText)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous)
                .fill(filled ? FCTheme.teal : FCTheme.elevatedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FCTheme.cardRadius, style: .continuous)
                .stroke(filled ? Color.white.opacity(0.14) : FCTheme.border.opacity(0.55), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 14, x: 0, y: 8)
    }
}

struct PrivacyDisclaimer: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.shield")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
            Text("FiloCura aiuta a organizzare la cura familiare. Non sostituisce medici, emergenze o pareri sanitari.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(FCTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.tealSoft))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.teal.opacity(0.12), lineWidth: 1))
    }
}

struct CategoryChip: View {
    let title: String
    let symbol: String
    let isSelected: Bool
    var tint: Color = FCTheme.teal
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? .white : tint)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Capsule().fill(isSelected ? tint : FCTheme.surface))
            .overlay(Capsule().stroke(isSelected ? tint : FCTheme.border.opacity(0.7), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct FirstUseTipCard: View {
    let title: String
    let detail: String
    let symbol: String
    var tint: Color = FCTheme.teal
    var actionTitle: String?
    var action: (() -> Void)?
    var dismissTitle: String?
    var dismiss: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            FCIconBubble(symbol: symbol, tint: tint, softTint: tint.opacity(0.13), size: 48)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(detail)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if let dismiss {
                        Button(action: dismiss) {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(FCTheme.surface))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(dismissTitle ?? "Nascondi")
                    }
                }

                if let actionTitle, let action {
                    Button(action: action) {
                        Label(actionTitle, systemImage: "arrow.right")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(tint.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .layoutPriority(1)
        }
        .padding(15)
        .fcCard(radius: 18)
    }
}

struct FlowWrap: Layout {
    var spacing: CGFloat = 8
    var rowSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, proposal: proposal)
        let width = proposal.width ?? rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + CGFloat(max(0, rows.count - 1)) * rowSpacing
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(for: subviews, proposal: ProposedViewSize(width: bounds.width, height: proposal.height))
        var y = bounds.minY

        for row in rows {
            var x = bounds.minX
            for element in row.elements {
                element.subview.place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: element.size.width, height: element.size.height)
                )
                x += element.size.width + spacing
            }
            y += row.height + rowSpacing
        }
    }

    private func rows(for subviews: Subviews, proposal: ProposedViewSize) -> [FlowRow] {
        let maxWidth = proposal.width ?? .infinity
        var rows: [FlowRow] = []
        var current = FlowRow()

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let nextWidth = current.elements.isEmpty ? size.width : current.width + spacing + size.width

            if nextWidth > maxWidth, !current.elements.isEmpty {
                rows.append(current)
                current = FlowRow()
            }

            current.elements.append(FlowElement(subview: subview, size: size))
            current.width = current.elements.count == 1 ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
        }

        if !current.elements.isEmpty {
            rows.append(current)
        }

        return rows
    }

    private struct FlowElement {
        let subview: LayoutSubview
        let size: CGSize
    }

    private struct FlowRow {
        var elements: [FlowElement] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }
}

struct FiloTabBar: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Binding var selectedTab: AppTab

    private var visibleTabs: [AppTab] {
        store.spaceProfile.prefersMedicationsInTabBar
            ? [.today, .agenda, .folder, .medications, .more]
            : [.today, .agenda, .folder, .expenses, .more]
    }

    private var activeVisibleTab: AppTab {
        visibleTabs.contains(selectedTab) ? selectedTab : .more
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(FCTheme.border.opacity(0.65))

            HStack(alignment: .center, spacing: 6) {
                ForEach(visibleTabs) { tab in
                    tabButton(tab)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity)
        .background(FCTheme.surface.ignoresSafeArea(edges: .bottom))
        .shadow(color: Color.black.opacity(0.08), radius: 18, x: 0, y: -5)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = activeVisibleTab == tab

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 17, weight: .bold))
                    .symbolRenderingMode(.hierarchical)
                Text(store.spaceProfile.tabLabel(for: tab))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .foregroundStyle(isSelected ? FCTheme.teal : FCTheme.mutedText)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? FCTheme.tealSoft : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(store.spaceProfile.tabLabel(for: tab))
        .id(tab.id)
    }
}
