import SwiftUI

struct AgendaView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Binding private var focusDate: Date?
    @State private var mode: AgendaMode = .day
    @State private var showAddEvent = false
    @State private var selectedDate = AgendaCalendar.referenceDate
    @State private var visibleWeekStart = AgendaCalendar.startOfWeek(for: AgendaCalendar.referenceDate)
    @State private var visibleMonth = AgendaCalendar.startOfMonth(for: AgendaCalendar.referenceDate)
    @State private var openedMonthDay: AgendaDayRoute?
    @State private var selectedEvent: CareEvent?

    init(focusDate: Binding<Date?> = .constant(nil)) {
        _focusDate = focusDate
    }

    var body: some View {
        FiloScreen(
            title: "Agenda",
            subtitle: "Visite, esami e impegni importanti",
            trailing: AnyView(HeaderIconButton(symbol: "plus") { showAddEvent = true })
        ) {
            FiloSegmentedControl(options: AgendaMode.allCases, selection: $mode) { $0.rawValue }

            if agendaEvents.isEmpty {
                FirstUseTipCard(
                    title: "Aggiungi il primo appuntamento",
                    detail: "Salva visite, esami, trasporti e scadenze importanti. Ogni evento puo avere orario, luogo, note e priorita.",
                    symbol: "calendar.badge.plus",
                    tint: FCTheme.amber,
                    actionTitle: "Aggiungi visita",
                    action: {
                    showAddEvent = true
                    }
                )
            }

            if mode != .month {
                WeekStrip(selectedDate: $selectedDate, visibleWeekStart: $visibleWeekStart)
            }

            switch mode {
            case .day:
                DayTimeline(events: AgendaCalendar.events(agendaEvents, on: selectedDate), selectedDate: selectedDate) { event in
                    selectedEvent = event
                }
            case .week:
                WeekOverview(events: agendaEvents, weekStart: visibleWeekStart) { event in
                    selectedEvent = event
                }
            case .month:
                MonthOverview(
                    events: agendaEvents,
                    selectedDate: $selectedDate,
                    visibleWeekStart: $visibleWeekStart,
                    visibleMonth: $visibleMonth
                ) { date in
                    selectedDate = date
                    visibleWeekStart = AgendaCalendar.startOfWeek(for: date)
                    openedMonthDay = AgendaDayRoute(date: date)
                }
            }
        }
        .sheet(isPresented: $showAddEvent) {
            QuickAgendaForm(initialDate: selectedDate) { savedDate in
                focus(on: savedDate)
            }
                .environmentObject(store)
        }
        .sheet(item: $openedMonthDay) { route in
            AgendaDayAppointmentsSheet(date: route.date, events: AgendaCalendar.events(agendaEvents, on: route.date)) {
                openedMonthDay = nil
                selectedDate = route.date
                showAddEvent = true
            }
            .environmentObject(store)
        }
        .sheet(item: $selectedEvent) { event in
            AgendaEventDetailSheet(event: event)
                .environmentObject(store)
        }
        .onAppear {
            consumeFocusDateIfNeeded()
        }
        .onChange(of: focusDate) { _, _ in
            consumeFocusDateIfNeeded()
        }
    }

    private func consumeFocusDateIfNeeded() {
        guard let focusDate else { return }
        focus(on: focusDate)
        self.focusDate = nil
    }

    private func focus(on date: Date) {
        selectedDate = date
        visibleWeekStart = AgendaCalendar.startOfWeek(for: date)
        visibleMonth = AgendaCalendar.startOfMonth(for: date)
    }

    private var agendaEvents: [CareEvent] {
        AgendaCalendar.visibleEvents(store.events)
    }
}

private struct AgendaDayRoute: Identifiable {
    let id = UUID()
    let date: Date
}

private enum AgendaMode: String, CaseIterable, Identifiable {
    case day = "Giorno"
    case week = "Settimana"
    case month = "Mese"
    var id: String { rawValue }
}

private struct WeekStrip: View {
    @Binding var selectedDate: Date
    @Binding var visibleWeekStart: Date

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    moveWeek(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settimana precedente")
                Spacer()
                Text(AgendaCalendar.monthTitle(for: visibleWeekStart))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                Spacer()
                Button {
                    moveWeek(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settimana successiva")
            }
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(FCTheme.text)

            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { offset in
                    let date = AgendaCalendar.addingDays(offset, to: visibleWeekStart)
                    let isSelected = AgendaCalendar.isSameDay(date, selectedDate)
                    let isSunday = AgendaCalendar.isSunday(date)
                    Button {
                        selectedDate = date
                    } label: {
                        VStack(spacing: 7) {
                            Text(AgendaCalendar.weekdayLabel(for: date))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(isSunday ? FCTheme.coral : FCTheme.mutedText)
                            Text("\(AgendaCalendar.dayNumber(for: date))")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(isSelected ? .white : (isSunday ? FCTheme.coral : FCTheme.text))
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(isSelected ? FCTheme.teal : Color.clear))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 12)
    }

    private func moveWeek(by direction: Int) {
        visibleWeekStart = AgendaCalendar.addingDays(direction * 7, to: visibleWeekStart)
        selectedDate = visibleWeekStart
    }
}

private struct DayTimeline: View {
    let events: [CareEvent]
    let selectedDate: Date
    let openEvent: (CareEvent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(AgendaCalendar.fullDateTitle(for: selectedDate))
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(FCTheme.tealDark)

            if events.isEmpty {
                EmptyAgendaDay()
            } else {
                VStack(spacing: 0) {
                    ForEach(events.sorted { $0.timeText < $1.timeText }) { event in
                        EventTimelineRow(event: event) {
                            openEvent(event)
                        }
                    }
                }
            }
        }
        .padding(.top, 4)
    }
}

private struct EmptyAgendaDay: View {
    var body: some View {
        HStack(spacing: 14) {
            FCIconBubble(symbol: "calendar.badge.checkmark", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text("Nessun impegno")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text("La giornata e libera. Puoi aggiungere una visita, un turno o una scadenza importante.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
            }
        }
        .padding(16)
        .fcCard()
    }
}

private struct EventTimelineRow: View {
    let event: CareEvent
    let openEvent: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 7) {
                Text(event.timeText)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                Circle()
                    .fill(FCTheme.tint(for: event.category))
                    .frame(width: 9, height: 9)
            }
            .frame(width: 58)

            Button(action: openEvent) {
                AgendaEventCard(event: event, showsTime: false, compact: false, showsAttachments: false)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 14)
        }
    }
}

private struct AgendaEventCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    let event: CareEvent
    var showsTime: Bool
    var compact: Bool
    var showsAttachments: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 10) {
            HStack(alignment: .top, spacing: 12) {
                FCIconBubble(
                    symbol: event.category.symbol,
                    tint: FCTheme.tint(for: event.category),
                    softTint: FCTheme.softTint(for: event.category),
                    size: compact ? 44 : 50
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(showsTime ? "\(event.timeText) · \(event.category.rawValue)" : event.category.rawValue)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FCTheme.tint(for: event.category))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Text(event.title)
                        .font(.system(size: compact ? 18 : 20, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Con \(store.memberName(for: event.assignedTo))")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                .layoutPriority(1)

                if compact {
                    VStack(alignment: .trailing, spacing: 6) {
                        StatusChip(title: event.category.shortName, tint: FCTheme.tint(for: event.category), symbol: nil)
                        StatusChip(title: event.priority.rawValue, tint: FCTheme.taskTint(event.priority), symbol: "flag.fill")
                    }
                }
            }

            if !compact {
                DetailLine(symbol: "mappin.and.ellipse", text: event.location)
                if !event.notes.isEmpty {
                    DetailLine(symbol: "note.text", text: event.notes)
                }

                if showsAttachments, !event.attachments.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(event.attachments, id: \.self) { attachment in
                                DocumentPill(name: attachment, tint: FCTheme.tint(for: event.category))
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    AvatarView(
                        name: store.memberName(for: event.assignedTo),
                        seed: store.members.first(where: { $0.id == event.assignedTo })?.avatarSeed ?? "family",
                        size: 28
                    )
                    Text(store.memberName(for: event.assignedTo))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 7) {
                        StatusChip(title: event.priority.rawValue, tint: FCTheme.taskTint(event.priority), symbol: "flag.fill")
                        StatusChip(title: event.status.rawValue, tint: FCTheme.statusTint(event.status), symbol: event.status == .completed ? "checkmark.circle" : "clock")
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(FCTheme.tint(for: event.category).opacity(0.18), lineWidth: 1)
        )
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(FCTheme.tint(for: event.category))
                .frame(width: 4)
                .padding(.vertical, 14)
        }
        .shadow(color: Color.black.opacity(0.035), radius: 12, x: 0, y: 6)
    }
}

private struct WeekOverview: View {
    let events: [CareEvent]
    let weekStart: Date
    let openEvent: (CareEvent) -> Void

    var body: some View {
        VStack(spacing: 14) {
            SectionTitle(title: "Prossimi 7 giorni")
            ForEach(0..<7, id: \.self) { offset in
                let date = AgendaCalendar.addingDays(offset, to: weekStart)
                let dayEvents = AgendaCalendar.events(events, on: date)
                if !dayEvents.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(AgendaCalendar.shortDateTitle(for: date))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                        ForEach(dayEvents.sorted { $0.timeText < $1.timeText }) { event in
                            Button {
                                openEvent(event)
                            } label: {
                                AgendaEventCard(event: event, showsTime: true, compact: true, showsAttachments: false)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                    .fcCard(radius: 18)
                }
            }
        }
    }
}

private struct MonthOverview: View {
    let events: [CareEvent]
    @Binding var selectedDate: Date
    @Binding var visibleWeekStart: Date
    @Binding var visibleMonth: Date
    let openDay: (Date) -> Void
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
    private let labels = ["L", "M", "M", "G", "V", "S", "D"]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button {
                    moveMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mese precedente")
                Spacer()
                Text(AgendaCalendar.monthTitle(for: visibleMonth))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                Spacer()
                Button {
                    moveMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mese successivo")
            }
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(FCTheme.text)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
                    Text(label)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(label == "D" ? FCTheme.coral : FCTheme.mutedText)
                        .frame(maxWidth: .infinity)
                }

                ForEach(AgendaCalendar.monthGridDays(for: visibleMonth)) { day in
                    let date = day.date
                    MonthDayCell(
                        day: AgendaCalendar.dayNumber(for: date),
                        isInVisibleMonth: day.isInVisibleMonth,
                        isSunday: AgendaCalendar.isSunday(date),
                        isSelected: AgendaCalendar.isSameDay(date, selectedDate),
                        hasEvent: !AgendaCalendar.events(events, on: date).isEmpty
                    ) {
                        visibleMonth = AgendaCalendar.startOfMonth(for: date)
                        visibleWeekStart = AgendaCalendar.startOfWeek(for: date)
                        selectedDate = date
                        openDay(date)
                    }
                }
            }
            .padding(14)
            .fcCard()

            VStack(alignment: .leading, spacing: 10) {
                Text("Categorie in agenda")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.tealDark)
                FlowLegend(categories: EventCategory.agendaCases)
            }
            .padding(16)
            .fcCard()
        }
    }

    private func moveMonth(by value: Int) {
        visibleMonth = AgendaCalendar.addingMonths(value, to: visibleMonth)
    }
}

private struct AgendaDayAppointmentsSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let date: Date
    let events: [CareEvent]
    let addEvent: () -> Void
    @State private var selectedEvent: CareEvent?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(AgendaCalendar.fullDateTitle(for: date))
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                        Text(events.isEmpty ? "Nessun appuntamento programmato" : "\(events.count) appuntamenti in agenda")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }

                    if events.isEmpty {
                        EmptyAgendaDay()
                    } else {
                        VStack(spacing: 12) {
                            ForEach(events.sorted { $0.timeText < $1.timeText }) { event in
                                Button {
                                    selectedEvent = event
                                } label: {
                                    MonthDayAppointmentCard(event: event)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button {
                        dismiss()
                        addEvent()
                    } label: {
                        Label("Aggiungi evento", systemImage: "plus")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Capsule().fill(FCTheme.teal))
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Appuntamenti")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(item: $selectedEvent) { event in
            AgendaEventDetailSheet(event: event)
                .environmentObject(store)
        }
        .presentationDetents([.medium, .large])
    }
}

private struct MonthDayAppointmentCard: View {
    let event: CareEvent

    var body: some View {
        AgendaEventCard(event: event, showsTime: true, compact: false, showsAttachments: true)
    }
}

private struct AgendaEventDetailSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let event: CareEvent
    @State private var priority: TaskPriority
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    init(event: CareEvent) {
        self.event = event
        _priority = State(initialValue: event.priority)
    }

    private var currentEvent: CareEvent {
        store.events.first { $0.id == event.id } ?? event
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                let displayEvent = currentEvent
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 14) {
                            FCIconBubble(
                                symbol: displayEvent.category.symbol,
                                tint: FCTheme.tint(for: displayEvent.category),
                                softTint: FCTheme.softTint(for: displayEvent.category),
                                size: 60
                            )

                            VStack(alignment: .leading, spacing: 5) {
                                Text(displayEvent.title)
                                    .font(.system(size: 25, weight: .bold, design: .rounded))
                                    .foregroundStyle(FCTheme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("\(displayEvent.category.rawValue) · \(displayEvent.timeText)")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(FCTheme.tealDark)
                            }
                            .layoutPriority(1)
                        }

                        DetailLine(symbol: "calendar", text: displayEvent.dateText)
                        DetailLine(symbol: "mappin.and.ellipse", text: displayEvent.location)
                        DetailLine(symbol: "person.crop.circle", text: "Con \(store.memberName(for: displayEvent.assignedTo))")
                        if !displayEvent.notes.isEmpty {
                            DetailLine(symbol: "note.text", text: displayEvent.notes)
                        }

                        HStack(spacing: 8) {
                            StatusChip(title: displayEvent.status.rawValue, tint: FCTheme.statusTint(displayEvent.status), symbol: displayEvent.status == .completed ? "checkmark.circle" : "clock")
                            StatusChip(title: "\(priority.rawValue) priorita", tint: FCTheme.taskTint(priority), symbol: "flag.fill")
                        }
                    }
                    .padding(18)
                    .fcCard()

                    CalendarEditorSection {
                        Picker("Priorita", selection: $priority) {
                            ForEach(TaskPriority.allCases, id: \.self) { priority in
                                Text(priority.rawValue).tag(priority)
                            }
                        }
                        .tint(FCTheme.teal)
                    }

                    VStack(spacing: 10) {
                        Button {
                            showEdit = true
                        } label: {
                            Label("Modifica appuntamento", systemImage: "pencil")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(FCTheme.teal))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Label("Elimina appuntamento", systemImage: "trash")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.coral)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                                .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(18)
                    .fcCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Azioni")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)

                        Link(destination: mapsURL) {
                            AgendaActionRow(symbol: "map", title: "Apri in Mappe", detail: displayEvent.location)
                        }

                        if let doctor = matchedDoctor, let url = phoneURL(for: doctor.phone) {
                            Link(destination: url) {
                                AgendaActionRow(symbol: "phone", title: "Chiama \(doctor.name)", detail: doctor.phone)
                            }
                        }

                        if let member = assignedMember, let url = phoneURL(for: member.phone) {
                            Link(destination: url) {
                                AgendaActionRow(symbol: "person.crop.circle.badge.checkmark", title: "Chiama \(member.name)", detail: member.phone)
                            }
                        }
                    }
                    .padding(18)
                    .fcCard()

                    if !displayEvent.attachments.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Documenti")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                            ForEach(displayEvent.attachments, id: \.self) { attachment in
                                DocumentPill(name: attachment, tint: FCTheme.tint(for: displayEvent.category))
                            }
                        }
                        .padding(18)
                        .fcCard()
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Appuntamento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .onChange(of: priority) { _, newValue in
            store.updateCalendarEventPriority(currentEvent, priority: newValue)
        }
        .sheet(isPresented: $showEdit) {
            AgendaEventEditorSheet(event: currentEvent)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare \(currentEvent.title)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina appuntamento", role: .destructive) {
                store.deleteCalendarEvent(currentEvent)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("L'appuntamento verra rimosso dall'agenda.")
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }

    private var assignedMember: FamilyMember? {
        store.members.first { $0.id == currentEvent.assignedTo }
    }

    private var matchedDoctor: DoctorContact? {
        let haystack = normalized("\(currentEvent.title) \(currentEvent.location) \(currentEvent.notes)")
        return store.doctors.first { doctor in
            let lastName = doctor.name
                .split(separator: " ")
                .last
                .map(String.init)
                .map(normalized) ?? ""
            let specialty = normalized(doctor.specialty)
            return (!lastName.isEmpty && haystack.contains(lastName))
                || (!specialty.isEmpty && haystack.contains(specialty))
                || haystack.contains(normalized(doctor.location.replacingOccurrences(of: "Studio:", with: "")))
        }
    }

    private var mapsURL: URL {
        let query = currentEvent.location.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? currentEvent.location
        return URL(string: "http://maps.apple.com/?q=\(query)") ?? URL(string: "http://maps.apple.com/")!
    }

    private func phoneURL(for phone: String) -> URL? {
        let number = phone.filter { $0.isNumber || $0 == "+" }
        guard !number.isEmpty else { return nil }
        return URL(string: "tel:\(number)")
    }

    private func normalized(_ value: String) -> String {
        value
            .lowercased()
            .replacingOccurrences(of: "dott.ssa", with: "")
            .replacingOccurrences(of: "dott.", with: "")
            .replacingOccurrences(of: ":", with: " ")
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: ".", with: " ")
    }
}

private struct AgendaEventEditorSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let event: CareEvent
    @State private var title: String
    @State private var location: String
    @State private var notes: String
    @State private var category: EventCategory
    @State private var priority: TaskPriority
    @State private var assignee: UUID
    @State private var isAllDay: Bool
    @State private var startDate: Date
    @State private var attachmentsText: String

    init(event: CareEvent) {
        self.event = event
        _title = State(initialValue: event.title)
        _location = State(initialValue: event.location)
        _notes = State(initialValue: event.notes)
        _category = State(initialValue: event.category)
        _priority = State(initialValue: event.priority)
        _assignee = State(initialValue: event.assignedTo)
        _isAllDay = State(initialValue: event.timeText == "Tutto il giorno")
        _startDate = State(initialValue: event.scheduledDate ?? Self.date(from: event.timeText))
        _attachmentsText = State(initialValue: event.attachments.joined(separator: ", "))
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(FCTheme.tint(for: category))
                                .frame(width: 14, height: 14)
                            TextField("Titolo evento", text: $title)
                                .font(.system(size: 25, weight: .bold, design: .rounded))
                                .fcInputText()
                        }
                        TextField("Luogo", text: $location)
                            .font(.system(size: 17, weight: .medium))
                            .fcInputText()
                    }
                    .padding(18)
                    .fcCard()

                    CalendarEditorSection {
                        Toggle("Tutto il giorno", isOn: $isAllDay)
                            .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        DatePicker(
                            isAllDay ? "Data" : "Data e ora",
                            selection: $startDate,
                            displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
                        )
                        .environment(\.locale, Locale(identifier: "it_IT"))
                    }

                    CalendarEditorSection {
                        Picker("Categoria", selection: $category) {
                            ForEach(EventCategory.agendaCases) { category in
                                Label(category.rawValue, systemImage: category.symbol).tag(category)
                            }
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Priorita", selection: $priority) {
                            ForEach(TaskPriority.allCases, id: \.self) { priority in
                                Text(priority.rawValue).tag(priority)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Assegnato a", selection: $assignee) {
                            ForEach(store.members) { member in
                                Text(member.name).tag(member.id)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Note e documenti")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        TextField("Aggiungi note", text: $notes, axis: .vertical)
                            .font(.system(size: 16, weight: .medium))
                            .fcInputText()
                            .lineLimit(4...7)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))

                        TextField("Allegati separati da virgola", text: $attachmentsText)
                            .font(.system(size: 16, weight: .medium))
                            .fcInputText()
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
                    }
                    .padding(18)
                    .fcCard()
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Modifica evento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        save()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }

    private func save() {
        let attachments = attachmentsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        store.updateCalendarEvent(
            eventID: event.id,
            title: title,
            category: category,
            dateText: AgendaCalendar.eventDateText(for: startDate),
            scheduledDate: startDate,
            timeText: isAllDay ? "Tutto il giorno" : AgendaCalendar.timeText(for: startDate),
            location: location,
            assignedTo: assignee,
            notes: notes,
            attachments: attachments,
            priority: priority
        )
    }

    private static func date(from timeText: String) -> Date {
        let parts = timeText.split(separator: ":").compactMap { Int($0) }
        let hour = parts.indices.contains(0) ? parts[0] : 11
        let minute = parts.indices.contains(1) ? parts[1] : 30
        return AgendaCalendar.settingTime(hour: min(max(hour, 0), 23), minute: min(max(minute, 0), 59), on: AgendaCalendar.referenceDate)
    }
}

private struct AgendaActionRow: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 38, height: 38)
                .background(Circle().fill(FCTheme.tealSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(FCTheme.mutedText)
        }
        .padding(.vertical, 4)
    }
}

private struct MonthDayCell: View {
    let day: Int
    let isInVisibleMonth: Bool
    let isSunday: Bool
    let isSelected: Bool
    let hasEvent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text("\(day)")
                    .font(.system(size: 15, weight: isSelected ? .bold : .semibold, design: .rounded))
                    .foregroundStyle(dayColor)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(isSelected ? FCTheme.teal : Color.clear))
                HStack(spacing: 2) {
                    if hasEvent {
                        Circle().fill(FCTheme.teal).frame(width: 4, height: 4)
                        Circle().fill(FCTheme.amber).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 5)
                .opacity(isInVisibleMonth ? 1 : 0.45)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .opacity(isInVisibleMonth ? 1 : 0.42)
        }
        .buttonStyle(.plain)
    }

    private var dayColor: Color {
        if isSelected {
            return .white
        }
        if !isInVisibleMonth {
            return FCTheme.mutedText
        }
        return isSunday ? FCTheme.coral : FCTheme.text
    }
}

private struct FlowLegend: View {
    let categories: [EventCategory]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 10) {
            ForEach(categories) { category in
                Label(category.rawValue, systemImage: category.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(FCTheme.tint(for: category))
                    .lineLimit(1)
            }
        }
    }
}

struct QuickAgendaForm: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let initialDate: Date
    @State private var title = ""
    @State private var location = "Ospedale San Raffaele, Milano"
    @State private var notes = "Portare tessera sanitaria e ultimi referti."
    @State private var category: EventCategory = .visitaMedica
    @State private var priority: TaskPriority = .medium
    @State private var assignee = FiloCuraSeed.lucaID
    @State private var isAllDay = false
    @State private var startDate: Date
    @State private var firstReminder: EventReminderOption = .thirtyMinutes
    @State private var secondReminder: EventReminderOption = .none
    @State private var customReminderText = "2 giorni prima"
    @State private var hasAttachment = true
    private let onSave: (Date) -> Void

    init(initialDate: Date, onSave: @escaping (Date) -> Void = { _ in }) {
        self.initialDate = initialDate
        self.onSave = onSave
        let start = AgendaCalendar.settingTime(hour: 11, minute: 30, on: initialDate)
        _startDate = State(initialValue: start)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(FCTheme.tint(for: category))
                                .frame(width: 14, height: 14)
                            TextField("Titolo evento", text: $title)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .fcInputText()
                        }
                        TextField("Luogo", text: $location)
                            .font(.system(size: 17, weight: .medium))
                            .fcInputText()
                    }
                    .padding(18)
                    .fcCard()

                    CalendarEditorSection {
                        Toggle("Tutto il giorno", isOn: $isAllDay)
                            .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        DatePicker(
                            isAllDay ? "Data" : "Data e ora",
                            selection: $startDate,
                            displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
                        )
                        .environment(\.locale, Locale(identifier: "it_IT"))
                    }

                    CalendarEditorSection {
                        Picker("Categoria", selection: $category) {
                            ForEach(EventCategory.agendaCases) { category in
                                Label(category.rawValue, systemImage: category.symbol).tag(category)
                            }
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Priorita", selection: $priority) {
                            ForEach(TaskPriority.allCases, id: \.self) { priority in
                                Text(priority.rawValue).tag(priority)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Assegnato a", selection: $assignee) {
                            ForEach(store.members) { member in
                                Text(member.name).tag(member.id)
                            }
                        }
                    }

                    CalendarEditorSection {
                        HStack {
                            Label("Promemoria", systemImage: "bell")
                                .font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Picker("Primo promemoria", selection: $firstReminder) {
                                ForEach(EventReminderOption.allCases) { reminder in
                                    Text(reminder.rawValue).tag(reminder)
                                }
                            }
                            .labelsHidden()
                            .tint(FCTheme.teal)
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        HStack {
                            Label("Secondo", systemImage: "bell.badge")
                                .font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Picker("Secondo promemoria", selection: $secondReminder) {
                                ForEach(EventReminderOption.allCases) { reminder in
                                    Text(reminder.rawValue).tag(reminder)
                                }
                            }
                            .labelsHidden()
                            .tint(FCTheme.teal)
                        }

                        if firstReminder == .other || secondReminder == .other {
                            Divider().overlay(FCTheme.border.opacity(0.45))

                            TextField("Altro promemoria", text: $customReminderText)
                                .font(.system(size: 16, weight: .medium))
                                .fcInputText()
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Toggle("Allega documento", isOn: $hasAttachment)
                            .tint(FCTheme.teal)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Note")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(FCTheme.mutedText)
                        TextField("Aggiungi note", text: $notes, axis: .vertical)
                            .font(.system(size: 16, weight: .medium))
                            .fcInputText()
                            .lineLimit(4...7)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.55), lineWidth: 1))
                    }
                    .padding(18)
                    .fcCard()
                }
                .padding(20)
                .padding(.bottom, 78)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Nuovo evento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                        .accessibilityLabel("Annulla evento")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        save()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .accessibilityLabel("Salva evento")
                }
            }
            .onAppear {
                if title.isEmpty {
                    title = "Visita di controllo"
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }

    private func save() {
        store.addCalendarEvent(
            title: title.isEmpty ? "Nuovo evento" : title,
            category: category,
            dateText: AgendaCalendar.eventDateText(for: startDate),
            scheduledDate: startDate,
            timeText: isAllDay ? "Tutto il giorno" : AgendaCalendar.timeText(for: startDate),
            location: location,
            assignedTo: assignee,
            notes: notesWithReminders,
            attachments: hasAttachment ? ["Promemoria visita.pdf"] : [],
            priority: priority
        )
        onSave(startDate)
    }

    private var notesWithReminders: String {
        let reminders = [firstReminder.displayText(custom: customReminderText), secondReminder.displayText(custom: customReminderText)]
            .compactMap { $0 }
        guard !reminders.isEmpty else { return notes }
        return "\(notes)\nPromemoria: \(reminders.joined(separator: ", "))"
    }
}

private enum EventReminderOption: String, CaseIterable, Identifiable {
    case none = "Nessuno"
    case atTime = "Al momento"
    case tenMinutes = "10 min prima"
    case thirtyMinutes = "30 min prima"
    case oneHour = "1 ora prima"
    case oneDay = "1 giorno prima"
    case other = "Altro"

    var id: String { rawValue }

    func displayText(custom: String) -> String? {
        switch self {
        case .none: nil
        case .other: custom.isEmpty ? rawValue : custom
        default: rawValue
        }
    }
}

private struct CalendarEditorSection<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 14) {
            content
                .font(.system(size: 16, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
    }
}

enum AgendaCalendar {
    static let referenceDate: Date = {
        var components = DateComponents()
        components.year = 2026
        components.month = 5
        components.day = 14
        return calendar.date(from: components) ?? Date()
    }()

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "it_IT")
        calendar.firstWeekday = 2
        return calendar
    }

    static func startOfWeek(for date: Date) -> Date {
        let start = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: start)
        let distanceFromMonday = (weekday - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -distanceFromMonday, to: start) ?? start
    }

    static func startOfMonth(for date: Date) -> Date {
        let components = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: components) ?? date
    }

    static func addingDays(_ value: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: value, to: date) ?? date
    }

    static func addingMonths(_ value: Int, to date: Date) -> Date {
        calendar.date(byAdding: .month, value: value, to: date) ?? date
    }

    static func addingMinutes(_ value: Int, to date: Date) -> Date {
        calendar.date(byAdding: .minute, value: value, to: date) ?? date
    }

    static func settingTime(hour: Int, minute: Int, on date: Date) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components) ?? date
    }

    static func weekdayLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "EEE"
        return String(formatter.string(from: date).uppercased().prefix(3))
    }

    static func monthTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date).capitalized
    }

    static func fullDateTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "EEEE d MMMM"
        return formatter.string(from: date).capitalized
    }

    static func shortDateTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "EEE d MMM"
        return formatter.string(from: date).capitalized
    }

    static func eventDateText(for date: Date) -> String {
        if isSameDay(date, referenceDate) {
            return "Oggi"
        }
        if isSameDay(date, addingDays(1, to: referenceDate)) {
            return "Domani"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }

    static func timeText(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func dayNumber(for date: Date) -> Int {
        calendar.component(.day, from: date)
    }

    static func isSunday(_ date: Date) -> Bool {
        calendar.component(.weekday, from: date) == 1
    }

    static func isSameDay(_ lhs: Date, _ rhs: Date) -> Bool {
        calendar.isDate(lhs, inSameDayAs: rhs)
    }

    static func daysInMonth(for date: Date) -> Int {
        calendar.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    static func leadingBlankDays(for month: Date) -> Int {
        let weekday = calendar.component(.weekday, from: month)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    static func monthGridDays(for month: Date) -> [AgendaCalendarDay] {
        let monthStart = startOfMonth(for: month)
        let firstGridDate = addingDays(-leadingBlankDays(for: monthStart), to: monthStart)
        return (0..<42).map { offset in
            let date = addingDays(offset, to: firstGridDate)
            return AgendaCalendarDay(date: date, isInVisibleMonth: isSameMonth(date, monthStart))
        }
    }

    static func isSameMonth(_ lhs: Date, _ rhs: Date) -> Bool {
        let lhsComponents = calendar.dateComponents([.year, .month], from: lhs)
        let rhsComponents = calendar.dateComponents([.year, .month], from: rhs)
        return lhsComponents.year == rhsComponents.year && lhsComponents.month == rhsComponents.month
    }

    static func date(in month: Date, day: Int) -> Date {
        var components = calendar.dateComponents([.year, .month], from: month)
        components.day = day
        return calendar.date(from: components) ?? month
    }

    static func events(_ events: [CareEvent], on date: Date) -> [CareEvent] {
        events.filter { event in
            guard let eventDate = eventDate(for: event) else { return false }
            return isSameDay(eventDate, date)
        }
    }

    static func visibleEvents(_ events: [CareEvent]) -> [CareEvent] {
        events.filter { $0.category != .farmaco }
    }

    static func eventDate(for event: CareEvent) -> Date? {
        if let scheduledDate = event.scheduledDate {
            return calendar.startOfDay(for: scheduledDate)
        }

        let dateText = event.dateText.trimmingCharacters(in: .whitespacesAndNewlines)
        if dateText == "Oggi" {
            return referenceDate
        }
        if dateText == "Domani" {
            return addingDays(1, to: referenceDate)
        }
        if let parsedDate = parseItalianDateText(dateText) {
            return parsedDate
        }
        return nil
    }

    private static func parseItalianDateText(_ dateText: String) -> Date? {
        let normalized = dateText
            .lowercased()
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: ".", with: " ")
        let tokens = normalized.split(separator: " ")
        let numbers = tokens.compactMap { token -> Int? in
            let digits = token.filter(\.isNumber)
            return digits.isEmpty ? nil : Int(digits)
        }

        guard let day = numbers.first(where: { (1...31).contains($0) }) else {
            return nil
        }

        let referenceComponents = calendar.dateComponents([.year, .month], from: referenceDate)
        let month = tokens.compactMap { monthNumbers[String($0)] }.first ?? referenceComponents.month ?? 1
        let year = numbers.first(where: { $0 > 31 }) ?? referenceComponents.year ?? 2026

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return calendar.date(from: components)
    }

    private static let monthNumbers = [
        "gen": 1, "gennaio": 1,
        "feb": 2, "febbraio": 2,
        "mar": 3, "marzo": 3,
        "apr": 4, "aprile": 4,
        "mag": 5, "maggio": 5,
        "giu": 6, "giugno": 6,
        "lug": 7, "luglio": 7,
        "ago": 8, "agosto": 8,
        "set": 9, "sett": 9, "settembre": 9,
        "ott": 10, "ottobre": 10,
        "nov": 11, "novembre": 11,
        "dic": 12, "dicembre": 12
    ]
}

struct AgendaCalendarDay: Identifiable {
    let date: Date
    let isInVisibleMonth: Bool

    var id: Date { date }
}

private extension EventCategory {
    static var agendaCases: [EventCategory] {
        allCases.filter { $0 != .farmaco }
    }
}
