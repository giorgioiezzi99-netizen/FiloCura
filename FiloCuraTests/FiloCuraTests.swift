//
//  FiloCuraTests.swift
//  FiloCuraTests
//
//  Created by Giorgio Iezzi on 2026-05-13.
//

import Testing
import Foundation
@testable import FiloCura

struct FiloCuraTests {

    @Test func savedCalendarEventsAppearOnTheirExactDate() async throws {
        let store = FiloCuraStore()
        let savedDate = AgendaCalendar.settingTime(
            hour: 11,
            minute: 30,
            on: AgendaCalendar.addingMonths(1, to: AgendaCalendar.referenceDate)
        )

        store.addCalendarEvent(
            title: "Controllo prova",
            category: .visitaMedica,
            dateText: AgendaCalendar.eventDateText(for: savedDate),
            scheduledDate: savedDate,
            timeText: AgendaCalendar.timeText(for: savedDate),
            location: "Studio medico",
            assignedTo: FiloCuraSeed.annaID,
            notes: "",
            attachments: []
        )

        #expect(AgendaCalendar.events(store.events, on: savedDate).contains { $0.title == "Controllo prova" })
    }

    @Test func agendaHidesMedicationCategoryEvents() async throws {
        let store = FiloCuraStore()
        let visibleEvents = AgendaCalendar.visibleEvents(store.events)

        #expect(visibleEvents.allSatisfy { $0.category != .farmaco })
        #expect(visibleEvents.contains { $0.category == .visitaMedica })
    }

    @Test func homeUsesFirstVisibleAppointmentOfTheDay() async throws {
        let store = FiloCuraStore()

        let firstAppointment = AgendaCalendar
            .events(AgendaCalendar.visibleEvents(store.events), on: AgendaCalendar.referenceDate)
            .sorted { $0.timeText < $1.timeText }
            .first

        #expect(firstAppointment?.title == "CUP - prenotare ecografia")
        #expect(firstAppointment?.category != .farmaco)
    }

    @Test func calendarEventPriorityCanBeSetAndUpdated() async throws {
        let store = FiloCuraStore()

        store.addCalendarEvent(
            title: "Visita prioritaria",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: AgendaCalendar.referenceDate,
            timeText: "12:00",
            location: "Studio medico",
            assignedTo: FiloCuraSeed.annaID,
            notes: "",
            attachments: [],
            priority: .high
        )

        let event = try #require(store.events.first { $0.title == "Visita prioritaria" })
        #expect(event.priority == .high)

        store.updateCalendarEventPriority(event, priority: .low)

        let updated = try #require(store.events.first { $0.id == event.id })
        #expect(updated.priority == .low)
    }

    @Test func calendarEventsCanBeEditedAndDeleted() async throws {
        let store = FiloCuraStore()
        let event = try #require(store.events.first { $0.category == .visitaMedica })
        let updatedDate = AgendaCalendar.settingTime(hour: 16, minute: 15, on: AgendaCalendar.referenceDate)

        store.updateCalendarEvent(
            eventID: event.id,
            title: "Visita ortopedica aggiornata",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: updatedDate,
            timeText: "16:15",
            location: "Nuovo studio",
            assignedTo: FiloCuraSeed.marcoID,
            notes: "Portare documenti.",
            attachments: ["Nuovo.pdf"],
            priority: .high
        )

        let updated = try #require(store.events.first { $0.id == event.id })
        #expect(updated.title == "Visita ortopedica aggiornata")
        #expect(updated.timeText == "16:15")
        #expect(updated.assignedTo == FiloCuraSeed.marcoID)
        #expect(updated.attachments == ["Nuovo.pdf"])

        store.deleteCalendarEvent(updated)

        #expect(store.events.contains { $0.id == event.id } == false)
    }

    @Test func calendarEventDeletionRemovesManagedAttachmentFiles() async throws {
        let store = FiloCuraStore()
        let sourceURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("filocura-event-delete-\(UUID().uuidString).pdf")
        try Data("event attachment".utf8).write(to: sourceURL)
        let copiedURL = try #require(FiloDocumentStorage.copyImportedFile(sourceURL))

        store.addCalendarEvent(
            title: "Visita con allegato",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: AgendaCalendar.referenceDate,
            timeText: "12:00",
            location: "Studio",
            assignedTo: FiloCuraSeed.annaID,
            notes: "",
            attachments: [copiedURL.lastPathComponent]
        )

        let event = try #require(store.events.first { $0.title == "Visita con allegato" })
        #expect(FiloDocumentStorage.storedFileURL(named: copiedURL.lastPathComponent) != nil)

        store.deleteCalendarEvent(event)

        #expect(FiloDocumentStorage.storedFileURL(named: copiedURL.lastPathComponent) == nil)
    }

    @Test func calendarEventUpdateRemovesDetachedAttachmentFiles() async throws {
        let store = FiloCuraStore()
        let sourceURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("filocura-event-update-\(UUID().uuidString).pdf")
        try Data("event attachment".utf8).write(to: sourceURL)
        let copiedURL = try #require(FiloDocumentStorage.copyImportedFile(sourceURL))

        store.addCalendarEvent(
            title: "Visita da aggiornare",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: AgendaCalendar.referenceDate,
            timeText: "13:00",
            location: "Studio",
            assignedTo: FiloCuraSeed.annaID,
            notes: "",
            attachments: [copiedURL.lastPathComponent]
        )

        let event = try #require(store.events.first { $0.title == "Visita da aggiornare" })
        store.updateCalendarEvent(
            eventID: event.id,
            title: event.title,
            category: event.category,
            dateText: event.dateText,
            scheduledDate: event.scheduledDate,
            timeText: event.timeText,
            location: event.location,
            assignedTo: event.assignedTo,
            notes: event.notes,
            attachments: [],
            priority: event.priority
        )

        #expect(FiloDocumentStorage.storedFileURL(named: copiedURL.lastPathComponent) == nil)
    }

    @Test func quickAppointmentsKeepPickedCalendarDateAndLocation() async throws {
        let store = FiloCuraStore()
        let pickedDate = AgendaCalendar.settingTime(hour: 14, minute: 45, on: AgendaCalendar.addingDays(5, to: AgendaCalendar.referenceDate))

        store.addQuickAppointment(
            title: "Controllo diabetologo",
            date: pickedDate,
            location: "Ospedale San Raffaele",
            assignedTo: FiloCuraSeed.annaID,
            priority: .medium
        )

        let event = try #require(store.events.first { $0.title == "Controllo diabetologo" })
        #expect(event.scheduledDate == pickedDate)
        #expect(event.timeText == "14:45")
        #expect(event.location == "Ospedale San Raffaele")
    }

    @Test func medicationCanCreateMultipleDailyDoses() async throws {
        let store = FiloCuraStore()

        store.addMedication(
            name: "Metformina",
            dosage: "850 mg",
            frequency: "Ogni giorno",
            timeTexts: ["08:00", "20:00"],
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "Dopo i pasti."
        )

        let created = store.medications.filter { $0.name == "Metformina" }
        #expect(created.count == 2)
        #expect(Set(created.map(\.timeText)) == Set(["08:00", "20:00"]))
        #expect(created.allSatisfy { $0.frequency == "Ogni giorno" })
    }

    @Test func earlyMedicationConfirmationTriggersOnlyWhenDoseIsFarAhead() async throws {
        let store = FiloCuraStore()
        let now = DateComponents(
            calendar: Calendar(identifier: .gregorian),
            year: 2026,
            month: 5,
            day: 25,
            hour: 11,
            minute: 0
        ).date!

        let earlyMedication = Medication(
            id: UUID(),
            name: "Metformina",
            dosage: "850 mg",
            frequency: "Ogni giorno",
            timeText: "13:00",
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "",
            notifyMembers: [],
            todayStatus: .pending
        )
        let closeMedication = Medication(
            id: UUID(),
            name: "Vitamina D",
            dosage: "10 gocce",
            frequency: "Ogni giorno",
            timeText: "11:45",
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "",
            notifyMembers: [],
            todayStatus: .pending
        )
        let alreadyTaken = Medication(
            id: UUID(),
            name: "Cardioaspirina",
            dosage: "1 compressa",
            frequency: "Ogni giorno",
            timeText: "13:00",
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "",
            notifyMembers: [],
            todayStatus: .taken
        )

        let warning = try #require(store.earlyDoseWarning(for: earlyMedication, now: now))
        #expect(warning.minutesEarly == 120)
        #expect(warning.scheduledTimeText == "13:00")
        #expect(store.earlyDoseWarning(for: closeMedication, now: now) == nil)
        #expect(store.earlyDoseWarning(for: alreadyTaken, now: now) == nil)
    }

    @Test func medicationsCanBeEditedFromTherapyList() async throws {
        let store = FiloCuraStore()
        let medication = try #require(store.medications.first)

        store.updateMedication(
            medicationID: medication.id,
            name: "Cardioaspirina aggiornata",
            dosage: "1 compressa",
            frequency: "Ogni mattina",
            timeText: "09:00",
            startDate: "01/05/2026",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "Dopo colazione."
        )

        let updated = try #require(store.medications.first { $0.id == medication.id })
        #expect(updated.name == "Cardioaspirina aggiornata")
        #expect(updated.timeText == "09:00")

        store.deleteMedication(updated)

        #expect(store.medications.contains { $0.id == medication.id } == false)
    }

    @Test func membersCanBeEditedAndRemovedFromCircle() async throws {
        let store = FiloCuraStore()
        store.addMember(name: "Giulia Rossi", relation: "Nipote", role: .familiare, phone: "+39 333 000 1111", email: "giulia@example.it")

        let member = try #require(store.members.first { $0.name == "Giulia Rossi" })
        store.updateMember(
            memberID: member.id,
            name: "Giulia Verdi",
            relation: "Caregiver",
            role: .badante,
            phone: "+39 333 222 3333",
            email: "giulia.verdi@example.it"
        )

        let updated = try #require(store.members.first { $0.id == member.id })
        #expect(updated.name == "Giulia Verdi")
        #expect(updated.role == .badante)
        #expect(updated.phone == "+39 333 222 3333")

        store.deleteMember(updated)

        #expect(store.members.contains { $0.id == member.id } == false)
    }

    @Test func medicationNotificationsUseUpcomingConcreteDoseTimes() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 13, minute: 0))!
        let medication = Medication(
            id: UUID(),
            name: "Metformina",
            dosage: "850 mg",
            frequency: "Ogni giorno",
            timeText: "13:15",
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "Dopo pranzo.",
            notifyMembers: [FiloCuraSeed.annaID],
            todayStatus: .pending
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [medication],
            events: [],
            tasks: [],
            members: [],
            now: now,
            calendar: calendar
        )

        let notification = try #require(schedule.first)
        #expect(notification.kind == .medication)
        #expect(notification.repeats == false)
        #expect(notification.triggerComponents.year == 2026)
        #expect(notification.triggerComponents.month == 5)
        #expect(notification.triggerComponents.day == 18)
        #expect(notification.triggerComponents.hour == 13)
        #expect(notification.triggerComponents.minute == 15)
        #expect(notification.priority == .medium)
    }

    @Test func medicationNotificationsDoNotSkipSameMinuteDoseDuringManualTest() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 13, minute: 15, second: 40))!
        let medication = Medication(
            id: UUID(),
            name: "Test farmaco",
            dosage: "1 compressa",
            frequency: "Ogni giorno",
            timeText: "13:15",
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "Test.",
            notifyMembers: [FiloCuraSeed.annaID],
            todayStatus: .pending
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [medication],
            events: [],
            tasks: [],
            members: [],
            now: now,
            calendar: calendar
        )

        let notification = try #require(schedule.first)
        #expect(notification.triggerComponents.year == 2026)
        #expect(notification.triggerComponents.month == 5)
        #expect(notification.triggerComponents.day == 18)
        #expect(notification.triggerComponents.hour == 13)
        #expect(notification.triggerComponents.minute == 15)
        #expect((notification.triggerComponents.second ?? 0) > 40)
    }

    @Test func medicationNotificationsRespectShortItalianEndDates() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 8, minute: 0))!
        let medication = Medication(
            id: UUID(),
            name: "Terapia finita",
            dosage: "1 compressa",
            frequency: "Ogni giorno",
            timeText: "09:00",
            startDate: "1 mag",
            endDate: "17 mag",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "",
            notifyMembers: [],
            todayStatus: .pending
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [medication],
            events: [],
            tasks: [],
            members: [],
            now: now,
            calendar: calendar
        )

        #expect(schedule.isEmpty)
    }

    @Test func notificationMedicationActionStaysInSheetAndMarksDoseTaken() async throws {
        let store = FiloCuraStore()
        let notification = try #require(store.notifications.first { $0.kind == .medication })
        let medicationID = try #require(notification.relatedItemID)

        store.handleNotificationPrimaryAction(notification)

        let medication = try #require(store.medications.first { $0.id == medicationID })
        let updatedNotification = try #require(store.notifications.first { $0.id == notification.id })
        #expect(medication.todayStatus == .taken)
        #expect(updatedNotification.isRead)
    }

    @Test func dailyRefreshResetsMedicationStatusesOnlyOnNewDay() async throws {
        let suiteName = "FiloCuraTests.dailyRefresh.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let calendar = Calendar(identifier: .gregorian)
        let firstDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 8, minute: 0))!
        let secondDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 19, hour: 8, minute: 0))!
        let store = FiloCuraStore()

        #expect(store.medications.contains { $0.todayStatus == .taken })

        store.refreshForCurrentDay(now: firstDay, defaults: defaults)
        #expect(store.medications.contains { $0.todayStatus == .taken })

        store.refreshForCurrentDay(now: secondDay, defaults: defaults)
        #expect(store.medications.allSatisfy { $0.todayStatus == .pending })
    }

    @Test func taskDueTextUsesStoredDateInsteadOfStaleRelativeLabel() async throws {
        let today = Calendar.current.date(bySettingHour: 14, minute: 30, second: 0, of: Date())!
        let task = CareTask(
            id: UUID(),
            title: "Vai alla palestra",
            dueText: "Domani, 14:30",
            dueDate: today,
            assignedTo: FiloCuraSeed.annaID,
            priority: .medium,
            status: .open,
            comments: [],
            relatedCategory: .casa
        )

        #expect(TaskDueDateText.isDueToday(task))
        #expect(TaskDueDateText.string(for: task).localizedCaseInsensitiveContains("Oggi"))
    }

    @Test func taskDueTodayFilterTrustsDateOverStaleText() async throws {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let task = CareTask(
            id: UUID(),
            title: "Chiamare CUP",
            dueText: "Oggi, 09:00",
            dueDate: tomorrow,
            assignedTo: FiloCuraSeed.annaID,
            priority: .medium,
            status: .open,
            comments: [],
            relatedCategory: .visita
        )

        #expect(TaskDueDateText.isDueToday(task) == false)
        #expect(TaskDueDateText.string(for: task).localizedCaseInsensitiveContains("Domani"))
    }

    @Test func eventAndTaskNotificationsUseUpcomingCalendarDates() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 9, minute: 0))!
        let eventDate = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 15, minute: 30))!
        let taskDate = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 12, minute: 0))!
        let event = CareEvent(
            id: UUID(),
            title: "Visita cardiologica",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: eventDate,
            timeText: "15:30",
            location: "Ospedale",
            assignedTo: FiloCuraSeed.annaID,
            notes: "",
            attachments: [],
            status: .pending,
            priority: .high
        )
        let task = CareTask(
            id: UUID(),
            title: "Portare documenti",
            dueText: "Oggi, 12:00",
            dueDate: taskDate,
            assignedTo: FiloCuraSeed.annaID,
            priority: .medium,
            status: .open,
            comments: [],
            relatedCategory: .visita
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [],
            events: [event],
            tasks: [task],
            members: [FamilyMember(id: FiloCuraSeed.annaID, name: "Anna Rossi", relation: "Figlia", role: .referente, phone: "", email: "", avatarSeed: "anna", notificationsEnabled: true)],
            now: now,
            calendar: calendar
        )

        #expect(schedule.contains { $0.id.contains("before30") && $0.triggerComponents.hour == 15 && $0.triggerComponents.minute == 0 })
        #expect(schedule.contains { $0.id.contains("atTime") && $0.triggerComponents.hour == 15 && $0.triggerComponents.minute == 30 })
        #expect(schedule.contains { $0.kind == .task && $0.triggerComponents.hour == 12 && $0.triggerComponents.minute == 0 })
    }

    @Test func eventNotificationsUseStoredScheduledDateInsteadOfRelativeLabel() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 9, minute: 0))!
        let scheduledDate = calendar.date(from: DateComponents(year: 2026, month: 5, day: 19, hour: 15, minute: 30))!
        let event = CareEvent(
            id: UUID(),
            title: "Visita ortopedica",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: scheduledDate,
            timeText: "15:30",
            location: "Studio medico",
            assignedTo: FiloCuraSeed.lucaID,
            notes: "",
            attachments: [],
            status: .pending,
            priority: .high
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [],
            events: [event],
            tasks: [],
            members: [FamilyMember(id: FiloCuraSeed.lucaID, name: "Luca Rossi", relation: "Figlio", role: .familiare, phone: "", email: "", avatarSeed: "luca", notificationsEnabled: true)],
            now: now,
            calendar: calendar
        )

        let atTime = try #require(schedule.first { $0.id.contains("atTime") })
        #expect(atTime.triggerComponents.year == 2026)
        #expect(atTime.triggerComponents.month == 5)
        #expect(atTime.triggerComponents.day == 19)
        #expect(atTime.triggerComponents.hour == 15)
        #expect(atTime.triggerComponents.minute == 30)
    }

    @Test func eventNotificationsUseSavedReminderChoices() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 12, minute: 0))!
        let scheduledDate = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 15, minute: 30))!
        let event = CareEvent(
            id: UUID(),
            title: "Visita cardiologica",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: scheduledDate,
            timeText: "15:30",
            location: "Ospedale",
            assignedTo: FiloCuraSeed.annaID,
            notes: "Portare referti.\nPromemoria: 15 min prima, 2 ore prima",
            attachments: [],
            status: .pending,
            priority: .medium
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [],
            events: [event],
            tasks: [],
            members: [FamilyMember(id: FiloCuraSeed.annaID, name: "Anna Rossi", relation: "Figlia", role: .referente, phone: "", email: "", avatarSeed: "anna", notificationsEnabled: true)],
            now: now,
            calendar: calendar
        )

        #expect(schedule.contains { $0.id.contains("before15") && $0.triggerComponents.hour == 15 && $0.triggerComponents.minute == 15 })
        #expect(schedule.contains { $0.id.contains("before120") && $0.triggerComponents.hour == 13 && $0.triggerComponents.minute == 30 })
        #expect(schedule.contains { $0.id.contains("before30") } == false)
        #expect(schedule.contains { $0.id.contains("atTime") && $0.triggerComponents.hour == 15 && $0.triggerComponents.minute == 30 })
    }

    @Test func eventNotificationsRespectNoSavedReminder() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 12, minute: 0))!
        let scheduledDate = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 15, minute: 30))!
        let event = CareEvent(
            id: UUID(),
            title: "Controllo",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: scheduledDate,
            timeText: "15:30",
            location: "",
            assignedTo: FiloCuraSeed.annaID,
            notes: "Promemoria: Nessuno",
            attachments: [],
            status: .pending,
            priority: .medium
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [],
            events: [event],
            tasks: [],
            members: [FamilyMember(id: FiloCuraSeed.annaID, name: "Anna Rossi", relation: "Figlia", role: .referente, phone: "", email: "", avatarSeed: "anna", notificationsEnabled: true)],
            now: now,
            calendar: calendar
        )

        #expect(schedule.contains { $0.id.contains("before") } == false)
        #expect(schedule.contains { $0.id.contains("atTime") })
    }

    @Test func sampleDataSchedulesMedicationAndCalendarNotificationsForToday() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "it_IT")
        let today = calendar.startOfDay(for: Date())
        let now = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: today)!
        let store = FiloCuraStore()
        let todayDay = calendar.component(.day, from: today)

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: store.medications,
            events: store.events,
            tasks: store.tasks,
            members: store.members,
            now: now,
            calendar: calendar
        )

        #expect(schedule.contains { $0.kind == .medication && $0.repeats == false })
        #expect(schedule.contains { $0.kind == .appointment && $0.triggerComponents.day == todayDay })
    }

    @Test func systemNotificationPrivacyRedactsSensitiveDetails() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "it_IT")
        let now = DateComponents(calendar: calendar, year: 2026, month: 5, day: 25, hour: 11, minute: 0).date!
        let medicationID = UUID()
        let memberID = UUID()
        let medication = Medication(
            id: medicationID,
            name: "Bisoprololo",
            dosage: "mezza compressa",
            frequency: "Ogni giorno",
            timeText: "13:00",
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: "Dopo cena con bicchiere d'acqua",
            notifyMembers: [],
            todayStatus: .pending
        )
        let eventDate = calendar.date(byAdding: .hour, value: 2, to: now)!
        let member = FamilyMember(
            id: memberID,
            name: "Anna Rossi",
            relation: "Figlia",
            role: .familiare,
            phone: "",
            email: "",
            avatarSeed: "anna",
            notificationsEnabled: true
        )
        let event = CareEvent(
            id: UUID(),
            title: "Visita cardiologica",
            category: .visitaMedica,
            dateText: "Oggi",
            scheduledDate: eventDate,
            timeText: "13:00",
            location: "Ospedale Chieti",
            assignedTo: memberID,
            notes: "Portare referto privato.\nPromemoria: 30 minuti",
            attachments: [],
            status: .pending,
            priority: .high
        )

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [medication],
            events: [event],
            tasks: [],
            members: [member],
            assistedPersonName: "Maria Rossi",
            now: now,
            calendar: calendar
        )
        let medicationNotification = try #require(schedule.first { $0.kind == .medication })
        let appointmentNotification = try #require(schedule.first { $0.kind == .appointment })
        let medicationPrivacyText = privacyText(for: medicationNotification)
        let appointmentPrivacyText = privacyText(for: appointmentNotification)

        #expect(medicationPrivacyText.localizedCaseInsensitiveContains("Bisoprololo") == false)
        #expect(medicationPrivacyText.localizedCaseInsensitiveContains("mezza compressa") == false)
        #expect(medicationPrivacyText.localizedCaseInsensitiveContains("Maria Rossi") == false)
        #expect(medicationPrivacyText.localizedCaseInsensitiveContains("bicchiere") == false)
        #expect(appointmentPrivacyText.localizedCaseInsensitiveContains("cardiologica") == false)
        #expect(appointmentPrivacyText.localizedCaseInsensitiveContains("Ospedale Chieti") == false)
        #expect(appointmentPrivacyText.localizedCaseInsensitiveContains("Anna Rossi") == false)
        #expect(appointmentPrivacyText.localizedCaseInsensitiveContains("referto") == false)
        #expect(medicationNotification.privacySafeUserInfo[FiloNotificationUserInfoKey.relatedItemID] == medicationID.uuidString)
        #expect(medicationNotification.privacySafeUserInfo[FiloNotificationUserInfoKey.primaryActionTitle] == "Segna presa")
    }

    @Test func reimbursementPaidStateUpdatesPendingTotal() async throws {
        let store = FiloCuraStore()
        let reimbursement = try #require(store.reimbursements.first)
        let initialTotal = store.pendingReimbursementTotal

        store.toggleReimbursementPaid(reimbursement)

        let updated = try #require(store.reimbursements.first { $0.id == reimbursement.id })
        #expect(updated.isPaid)
        #expect(store.pendingReimbursementTotal == initialTotal - reimbursement.amount)
    }

    @Test func expensesCanUseOtherCategory() async throws {
        let store = FiloCuraStore()

        store.addQuickExpense(
            title: "Chiavi duplicate",
            amount: 12,
            paidBy: FiloCuraSeed.annaID,
            category: .other,
            receiptName: "Ricevuta chiavi",
            notes: "Spesa extra."
        )

        #expect(store.expenses.first?.category == .other)
        #expect(store.expenses.first?.title == "Chiavi duplicate")
    }

    @Test func expensesDefaultToPayerOnlyUnlessShared() async throws {
        let store = FiloCuraStore()

        store.addQuickExpense(
            title: "Spesa personale",
            amount: 18,
            paidBy: FiloCuraSeed.annaID,
            category: .other
        )

        let expense = try #require(store.expenses.first { $0.title == "Spesa personale" })
        #expect(expense.splitBetween == [FiloCuraSeed.annaID])
        #expect(store.reimbursements.contains { $0.sourceExpenseID == expense.id } == false)
    }

    @Test func quickExpensesRejectEmptyOrInvalidValues() async throws {
        let store = FiloCuraStore()
        let initialExpenseCount = store.expenses.count
        let initialReimbursementCount = store.reimbursements.count

        store.addQuickExpense(title: "   ", amount: 18, paidBy: FiloCuraSeed.annaID)
        store.addQuickExpense(title: "Importo zero", amount: 0, paidBy: FiloCuraSeed.annaID)
        store.addQuickExpense(title: "Importo negativo", amount: -12, paidBy: FiloCuraSeed.annaID)

        #expect(store.expenses.count == initialExpenseCount)
        #expect(store.reimbursements.count == initialReimbursementCount)
    }

    @Test func sharedExpensesCreateReimbursementsToPayer() async throws {
        let store = FiloCuraStore()

        store.addQuickExpense(
            title: "Farmaci condivisi",
            amount: 30,
            paidBy: FiloCuraSeed.annaID,
            category: .pharmacy,
            splitBetween: [FiloCuraSeed.annaID, FiloCuraSeed.lucaID, FiloCuraSeed.marcoID]
        )

        let expense = try #require(store.expenses.first { $0.title == "Farmaci condivisi" })
        let generated = store.reimbursements.filter { $0.sourceExpenseID == expense.id }
        #expect(generated.count == 2)
        #expect(generated.allSatisfy { $0.creditor == FiloCuraSeed.annaID })
        #expect(Set(generated.map(\.debtor)) == Set([FiloCuraSeed.lucaID, FiloCuraSeed.marcoID]))
        #expect(generated.allSatisfy { $0.amount == 10 })
    }

    @Test func expensesCanBeEditedAndDeleted() async throws {
        let store = FiloCuraStore()

        store.addQuickExpense(
            title: "Taxi ospedale",
            amount: 22.5,
            paidBy: FiloCuraSeed.annaID,
            category: .transport,
            receiptName: "Taxi.jpg",
            notes: "Andata visita."
        )

        let expense = try #require(store.expenses.first { $0.title == "Taxi ospedale" })

        store.updateExpense(
            expenseID: expense.id,
            title: "Taxi ospedale aggiornato",
            amount: 24,
            paidBy: FiloCuraSeed.lucaID,
            category: .other,
            dateText: "Ieri",
            receiptName: "Taxi-aggiornato.jpg",
            notes: "Andata e ritorno.",
            splitBetween: [FiloCuraSeed.annaID, FiloCuraSeed.lucaID]
        )

        let updated = try #require(store.expenses.first { $0.id == expense.id })
        #expect(updated.title == "Taxi ospedale aggiornato")
        #expect(updated.amount == 24)
        #expect(updated.paidBy == FiloCuraSeed.lucaID)
        #expect(updated.category == .other)
        #expect(updated.splitBetween.count == 2)

        store.deleteExpense(updated)

        #expect(store.expenses.contains { $0.id == expense.id } == false)
    }

    @Test func expenseReceiptsKeepPhotoAndPDFPreviewContent() async throws {
        let store = FiloCuraStore()
        let imageData = Data([0xFF, 0xD8, 0xFF, 0xD9])

        store.addQuickExpense(
            title: "Farmacia con foto",
            amount: 18.4,
            paidBy: FiloCuraSeed.annaID,
            category: .pharmacy,
            receiptName: "scontrino-foto.jpg",
            receiptImageData: imageData
        )

        let photoExpense = try #require(store.expenses.first { $0.title == "Farmacia con foto" })
        #expect(photoExpense.hasReceiptPreview)
        #expect(photoExpense.receiptImageData == imageData)

        let pdfURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("ricevuta-spesa-test.pdf")
        try Data("pdf".utf8).write(to: pdfURL)

        store.updateExpense(
            expenseID: photoExpense.id,
            title: photoExpense.title,
            amount: photoExpense.amount,
            paidBy: photoExpense.paidBy,
            category: photoExpense.category,
            dateText: photoExpense.dateText,
            receiptName: "ricevuta-spesa-test.pdf",
            notes: photoExpense.notes,
            splitBetween: photoExpense.splitBetween,
            receiptFileURL: pdfURL,
            receiptImageData: nil,
            updateReceiptAttachment: true
        )

        let pdfExpense = try #require(store.expenses.first { $0.id == photoExpense.id })
        #expect(pdfExpense.hasReceiptPreview)
        #expect(pdfExpense.receiptFileURL == pdfURL)
        #expect(pdfExpense.receiptImageData == nil)
    }

    @Test func diaryTaskCommentsUpdateTaskAndActivityFeed() async throws {
        let store = FiloCuraStore()
        let task = try #require(store.openTasks.first)

        store.addTaskComment(task, comment: "Portare documenti aggiornati")

        let updatedTask = try #require(store.tasks.first { $0.id == task.id })
        #expect(updatedTask.comments.contains("Portare documenti aggiornati"))
        #expect(store.notes.first?.relatedTaskID == task.id)
    }

    @Test func diaryNotesCanBeEditedDeletedAndPreviewAttachments() async throws {
        let store = FiloCuraStore()
        let imageData = Data([0xFF, 0xD8, 0xFF, 0xD9])

        store.addQuickNote(
            message: "Foto prova diario",
            category: .casa,
            attachmentName: "foto-diario.jpg",
            attachmentImageData: imageData
        )

        let note = try #require(store.notes.first { $0.message == "Foto prova diario" })
        #expect(note.hasAttachmentPreview)

        store.updateCareNote(noteID: note.id, message: "Nota aggiornata", category: .salute, attachmentName: "foto-diario.jpg")

        let updated = try #require(store.notes.first { $0.id == note.id })
        #expect(updated.message == "Nota aggiornata")
        #expect(updated.category == .salute)
        #expect(updated.attachmentImageData == imageData)

        store.deleteCareNote(updated)

        #expect(store.notes.contains { $0.id == note.id } == false)
    }

    @Test func diaryTasksCanBeEditedAndDeleted() async throws {
        let store = FiloCuraStore()
        let dueDate = TaskDueDateText.date(AgendaCalendar.referenceDate, settingHour: 10, minute: 30)
        let updatedDueDate = TaskDueDateText.date(AgendaCalendar.addingDays(1, to: AgendaCalendar.referenceDate), settingHour: 9, minute: 0)

        store.addQuickTask(title: "Preparare borsa", assignee: FiloCuraSeed.annaID, dueText: "Oggi, 10:30", dueDate: dueDate, relatedCategory: .casa, priority: .high)
        let task = try #require(store.tasks.first { $0.title == "Preparare borsa" })
        #expect(task.priority == .high)
        #expect(task.dueDate == dueDate)

        store.updateCareTask(
            taskID: task.id,
            title: "Preparare borsa ospedale",
            dueText: "Domani, 09:00",
            dueDate: updatedDueDate,
            assignedTo: FiloCuraSeed.lucaID,
            priority: .low,
            status: .inProgress,
            relatedCategory: .visita
        )

        let updated = try #require(store.tasks.first { $0.id == task.id })
        #expect(updated.title == "Preparare borsa ospedale")
        #expect(updated.assignedTo == FiloCuraSeed.lucaID)
        #expect(updated.priority == .low)
        #expect(updated.status == .inProgress)
        #expect(updated.relatedCategory == .visita)
        #expect(updated.dueDate == updatedDueDate)

        store.deleteCareTask(updated)

        #expect(store.tasks.contains { $0.id == task.id } == false)
    }

    @Test func fascicoloPlacesCanBeSavedAndFavorited() async throws {
        let store = FiloCuraStore()
        let initialCount = store.places.count

        store.addSavedPlace(
            name: "Bar vicino al parco",
            kind: .wellness,
            address: "Via Palestro 1, Milano",
            notes: "Comodo dopo la passeggiata."
        )

        let saved = try #require(store.places.first)
        #expect(store.places.count == initialCount + 1)
        #expect(saved.name == "Bar vicino al parco")
        #expect(store.notes.first?.message.contains("Nuovo posto salvato") == true)

        store.togglePlaceFavorite(saved)

        let updated = try #require(store.places.first { $0.id == saved.id })
        #expect(updated.isFavorite)

        store.updateSavedPlace(placeID: saved.id, name: "Farmacia vicino al parco", kind: .pharmacy, address: "Via Palestro 3, Milano", notes: "Aperta la domenica.")
        let edited = try #require(store.places.first { $0.id == saved.id })
        #expect(edited.name == "Farmacia vicino al parco")
        #expect(edited.kind == .pharmacy)

        store.deleteSavedPlace(edited)

        #expect(store.places.count == initialCount)
    }

    @Test func fascicoloDoctorNotesPersistInStore() async throws {
        let store = FiloCuraStore()
        let doctor = try #require(store.doctors.first)

        store.addDoctorNote(doctorID: doctor.id, note: "Preferisce visite al mattino.")

        let updatedDoctor = try #require(store.doctors.first { $0.id == doctor.id })
        #expect(updatedDoctor.lastNotes == "Preferisce visite al mattino.")
        #expect(store.notes.first?.message.contains("Preferisce visite al mattino.") == true)
    }

    @Test func fascicoloDoctorProfilesCanBeUpdated() async throws {
        let store = FiloCuraStore()
        let doctor = try #require(store.doctors.first)

        store.updateDoctor(
            doctorID: doctor.id,
            name: "Dott. Paolo Bianchi",
            specialty: "Ortopedico aggiornato",
            location: "Via Roma 14, Milano",
            phone: "+39 02 0000 0000",
            email: "nuovo@example.it",
            notes: "Riceve il martedi mattina.",
            symbol: "person.text.rectangle"
        )

        let updated = try #require(store.doctors.first { $0.id == doctor.id })
        #expect(updated.specialty == "Ortopedico aggiornato")
        #expect(updated.location == "Via Roma 14, Milano")
        #expect(updated.email == "nuovo@example.it")
    }

    @Test func fascicoloCanAddVisitsAndDocumentsFromTopAction() async throws {
        let store = FiloCuraStore()
        let doctor = try #require(store.doctors.first)
        let visitDate = FiloDateText.date(from: "16 maggio 2026, 14:30", defaultHour: 10, defaultMinute: 0)

        store.addClinicalVisit(
            doctorID: doctor.id,
            dateText: FiloDateText.dateTimeString(from: visitDate),
            reason: "Controllo prova",
            notes: "Portare esami.",
            diagnosis: "Quadro stabile.",
            nextSteps: "Richiamare tra 30 giorni.",
            prescribedMedicines: "Vitamina D, Bisoprololo",
            attachmentName: "Controllo.pdf"
        )
        store.addDoctorDocument(doctorID: doctor.id, name: "Documento prova.pdf", detail: "Caricato dal test", kind: .pdf, tags: [.ricetta, .importante])

        #expect(store.visits.first?.reason == "Controllo prova")
        #expect(store.visits.first?.dateText.contains("14:30") == true)
        #expect(store.visits.first?.prescribedMedicines == ["Vitamina D", "Bisoprololo"])
        #expect(store.doctorDocuments.first?.name == "Documento prova.pdf")
        #expect(store.doctorDocuments.first?.tags == [.ricetta, .importante])

        let visit = try #require(store.visits.first)
        store.updateClinicalVisit(
            visitID: visit.id,
            doctorID: doctor.id,
            dateText: "17 maggio 2026",
            reason: "Controllo aggiornato",
            notes: "Portare esami nuovi.",
            diagnosis: "Stabile.",
            nextSteps: "Richiamare tra 60 giorni.",
            prescribedMedicines: "Magnesio",
            attachmentsText: "Aggiornato.pdf"
        )
        let updatedVisit = try #require(store.visits.first { $0.id == visit.id })
        #expect(updatedVisit.reason == "Controllo aggiornato")
        #expect(updatedVisit.attachments == ["Aggiornato.pdf"])

        let document = try #require(store.doctorDocuments.first)
        store.updateDoctorDocument(documentID: document.id, doctorID: doctor.id, name: "Documento aggiornato.pdf", detail: "Dettaglio aggiornato", kind: .scan, tags: [.esame])
        let updatedDocument = try #require(store.doctorDocuments.first { $0.id == document.id })
        #expect(updatedDocument.name == "Documento aggiornato.pdf")
        #expect(updatedDocument.kind == .scan)
        #expect(updatedDocument.tags == [.esame])

        store.deleteDoctorDocument(updatedDocument)
        store.deleteClinicalVisit(updatedVisit)

        #expect(store.doctorDocuments.contains { $0.id == document.id } == false)
        #expect(store.visits.contains { $0.id == visit.id } == false)
    }

    @Test func uploadedDocumentsKeepPreviewContent() async throws {
        let store = FiloCuraStore()
        let doctor = try #require(store.doctors.first)
        let tempURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("preview-test.pdf")
        try Data("pdf".utf8).write(to: tempURL)
        let imageData = Data([0xFF, 0xD8, 0xFF, 0xD9])

        store.addDoctorDocument(doctorID: doctor.id, name: "Preview.pdf", detail: "PDF test", kind: .pdf, fileURL: tempURL)
        store.addPersonDocument(name: "Documento.jpg", detail: "Foto test", kind: .identity, sourceKind: .photo, imageData: imageData)

        let doctorDocument = try #require(store.doctorDocuments.first { $0.name == "Preview.pdf" })
        let personDocument = try #require(store.personDocuments.first { $0.name == "Documento.jpg" })

        #expect(doctorDocument.fileURL == tempURL)
        #expect(doctorDocument.hasPreviewContent)
        #expect(personDocument.imageData == imageData)
        #expect(personDocument.hasPreviewContent)
    }

    @Test func fascicoloDoctorsCanBeDeletedWithLinkedItems() async throws {
        let store = FiloCuraStore()

        store.addDoctor(name: "Farmacia Test", specialty: "Farmacia", location: "Via Test 1", phone: "+39 02 123", email: "test@example.it", notes: "Da eliminare", symbol: "cross.case")
        let doctor = try #require(store.doctors.first { $0.name == "Farmacia Test" })
        store.addDoctorDocument(doctorID: doctor.id, name: "Documento farmacia.pdf", detail: "Collegato", kind: .pdf)
        store.addClinicalVisit(doctorID: doctor.id, dateText: "Oggi", reason: "Controllo farmacia", notes: "", diagnosis: "", nextSteps: "", prescribedMedicines: "", attachmentName: nil)

        store.deleteDoctor(doctor)

        #expect(store.doctors.contains { $0.id == doctor.id } == false)
        #expect(store.doctorDocuments.contains { $0.doctorID == doctor.id } == false)
        #expect(store.visits.contains { $0.doctorID == doctor.id } == false)
    }

    @Test func fascicoloFavoritesWorkForDoctorsVisitsAndDocuments() async throws {
        let store = FiloCuraStore()
        let doctor = try #require(store.doctors.first)
        let visit = try #require(store.visits.first)

        store.addDoctorDocument(doctorID: doctor.id, name: "Preferito.pdf", detail: "Da tenere a portata", kind: .pdf)
        let document = try #require(store.doctorDocuments.first)

        store.toggleDoctorFavorite(doctor)
        store.toggleVisitFavorite(visit)
        store.toggleDoctorDocumentFavorite(document)

        #expect(store.doctors.first { $0.id == doctor.id }?.isFavorite == true)
        #expect(store.visits.first { $0.id == visit.id }?.isFavorite == true)
        #expect(store.doctorDocuments.first { $0.id == document.id }?.isFavorite == true)
    }

    @Test func assistedPersonProfileAndDocumentsCanBeUpdated() async throws {
        let store = FiloCuraStore()

        store.updatePerson(
            name: "Maria Rossi",
            ageText: "83",
            relationName: "La mamma",
            city: "Milano",
            summary: "Preferisce appuntamenti al mattino.",
            fiscalCode: "RSSMRA43A01F205X",
            identityDocumentNumber: "CA1234567",
            disabilityInfo: "Verbale invalidita caricato.",
            parkingPermitInfo: "Contrassegno parcheggio in scadenza a dicembre."
        )
        store.addPersonDocument(name: "Carta identita.pdf", detail: "PDF importato", kind: .identity, sourceKind: .pdf, tags: [.documento, .daRinnovare])

        #expect(store.person.age == 83)
        #expect(store.person.fiscalCode == "RSSMRA43A01F205X")
        #expect(store.personDocuments.first?.name == "Carta identita.pdf")
        #expect(store.personDocuments.first?.kind == .identity)
        #expect(store.personDocuments.first?.tags == [.documento, .daRinnovare])

        let document = try #require(store.personDocuments.first { $0.name == "Carta identita.pdf" })
        store.updatePersonDocument(documentID: document.id, name: "Carta identita aggiornata.pdf", detail: "Fronte e retro verificati", kind: .fiscalCode, tags: [.documento, .importante])
        let updatedDocument = try #require(store.personDocuments.first { $0.id == document.id })
        #expect(updatedDocument.name == "Carta identita aggiornata.pdf")
        #expect(updatedDocument.detail == "Fronte e retro verificati")
        #expect(updatedDocument.kind == .fiscalCode)
        #expect(updatedDocument.tags == [.documento, .importante])

        store.deletePersonDocument(updatedDocument)

        #expect(store.personDocuments.contains { $0.id == document.id } == false)
    }

    @Test func storeSnapshotPreservesFreshUserData() async throws {
        let store = FiloCuraStore(seed: .starter(personName: "Maria", relationName: "Mamma", city: "Milano", userName: "Giorgio", userRole: .referente))
        let dueDate = TaskDueDateText.date(AgendaCalendar.referenceDate, settingHour: 12, minute: 0)

        store.addMedication(name: "Terapia prova", dosage: "1 compressa", frequency: "Ogni giorno", timeText: "08:00", prescribingDoctorID: FiloCuraSeed.ferriID, notes: "Dopo colazione.")
        store.addQuickTask(title: "Chiamare medico", assignee: FiloCuraSeed.annaID, dueText: "Oggi, 12:00", dueDate: dueDate, priority: .medium)
        store.addPersonDocument(name: "Tessera sanitaria", detail: "Da verificare", kind: .fiscalCode, sourceKind: .pdf, tags: [.documento])

        let encoded = try JSONEncoder().encode(FiloCuraStoreSnapshot(store: store))
        let decoded = try JSONDecoder().decode(FiloCuraStoreSnapshot.self, from: encoded)

        #expect(decoded.person.name == "Maria")
        #expect(decoded.medications.contains { $0.name == "Terapia prova" })
        #expect(decoded.tasks.contains { $0.title == "Chiamare medico" })
        #expect(decoded.personDocuments.first?.name == "Tessera sanitaria")
    }

    @Test func householdAreaIsPrivateAndHiddenFromSiblingAccess() async throws {
        let store = FiloCuraStore()

        #expect(store.visibleCareAreas(for: FiloCuraSeed.annaID).count == 1)
        #expect(store.visibleCareAreas(for: FiloCuraSeed.lucaID).count == 1)

        #expect(store.createHouseholdArea())

        let annaAreas = store.visibleCareAreas(for: FiloCuraSeed.annaID)
        let lucaAreas = store.visibleCareAreas(for: FiloCuraSeed.lucaID)

        #expect(annaAreas.contains { $0.kind == .household })
        #expect(lucaAreas.contains { $0.kind == .household } == false)
        #expect(lucaAreas.map(\.name) == ["Cura di Maria"])
    }

    @Test func areaSwitchingKeepsHouseholdDataOutOfPrimaryCare() async throws {
        let store = FiloCuraStore()
        let primaryAreaID = store.selectedAreaID
        let primaryMedicationCount = store.medications.count

        #expect(store.createHouseholdArea())
        let householdAreaID = store.selectedAreaID

        #expect(store.medications.isEmpty)
        store.addQuickTask(
            title: "Portare i bambini a scuola",
            assignee: FiloCuraSeed.annaID,
            dueText: "Domani, 08:00",
            dueDate: nil,
            relatedCategory: .casa,
            priority: .medium
        )

        #expect(store.tasks.contains { $0.title == "Portare i bambini a scuola" })

        store.selectArea(id: primaryAreaID)

        #expect(store.medications.count == primaryMedicationCount)
        #expect(store.tasks.contains { $0.title == "Portare i bambini a scuola" } == false)

        store.selectArea(id: householdAreaID)

        #expect(store.tasks.contains { $0.title == "Portare i bambini a scuola" })
        #expect(store.notifications.allSatisfy { notification in
            notification.detail.localizedCaseInsensitiveContains("Maria") == false
        })
    }

    @Test func widgetMedicationActionStillUpdatesAuthorizedNonSelectedArea() async throws {
        let store = FiloCuraStore()
        let primaryAreaID = store.selectedAreaID

        #expect(store.createHouseholdArea())
        let householdAreaID = store.selectedAreaID
        let medicationID = UUID()
        store.medications = [
            Medication(
                id: medicationID,
                name: "Farmaco casa",
                dosage: "1 compressa",
                frequency: "Ogni giorno",
                timeText: "13:00",
                startDate: "Oggi",
                endDate: "Continuativa",
                prescribingDoctorID: FiloCuraSeed.ferriID,
                notes: "",
                notifyMembers: [],
                todayStatus: .pending
            )
        ]

        store.selectArea(id: primaryAreaID)
        let didApply = store.applyWidgetMedicationTakenFromWidget(
            areaID: householdAreaID,
            medicationID: medicationID,
            medicationName: nil,
            medicationTime: nil
        )

        let householdContent = try #require(store.areaContentsByID[householdAreaID])
        #expect(didApply)
        #expect(householdContent.medications.first { $0.id == medicationID }?.todayStatus == .taken)
    }

    @Test func widgetMedicationActionIgnoresAreaWithoutCurrentUserAccess() async throws {
        let store = FiloCuraStore()
        let primaryAreaID = store.selectedAreaID

        #expect(store.createHouseholdArea())
        let householdAreaID = store.selectedAreaID
        let medicationID = UUID()
        store.medications = [
            Medication(
                id: medicationID,
                name: "Farmaco privato",
                dosage: "1 compressa",
                frequency: "Ogni giorno",
                timeText: "13:00",
                startDate: "Oggi",
                endDate: "Continuativa",
                prescribingDoctorID: FiloCuraSeed.ferriID,
                notes: "",
                notifyMembers: [],
                todayStatus: .pending
            )
        ]

        store.selectArea(id: primaryAreaID)
        let areaIndex = try #require(store.careAreas.firstIndex { $0.id == householdAreaID })
        store.careAreas[areaIndex].memberships.removeAll { $0.memberID == store.currentUserID }

        let didApply = store.applyWidgetMedicationTakenFromWidget(
            areaID: householdAreaID,
            medicationID: medicationID,
            medicationName: nil,
            medicationTime: nil
        )

        let householdContent = try #require(store.areaContentsByID[householdAreaID])
        #expect(didApply == false)
        #expect(householdContent.medications.first { $0.id == medicationID }?.todayStatus == .pending)
    }

    @Test func accountSupportsAtMostThreeActiveAreas() async throws {
        let store = FiloCuraStore()

        #expect(store.createHouseholdArea())
        #expect(store.createCareCircleArea(name: "Genitori di Luca"))
        #expect(store.visibleCareAreas.count == FiloCuraStore.maxActiveAreasPerAccount)
        #expect(store.createCareCircleArea(name: "Zia Teresa") == false)
    }

    @Test func careAreasCanBeRenamedAndReorderedWithinThreeAreaLimit() async throws {
        let store = FiloCuraStore()
        let primaryAreaID = store.selectedAreaID

        #expect(store.createHouseholdArea(name: "La mia casa"))
        let householdAreaID = store.selectedAreaID
        #expect(store.createCareCircleArea(name: "Partner's Parents"))
        let careCircleAreaID = store.selectedAreaID

        store.renameArea(id: householdAreaID, name: "Casa Rossi")
        #expect(store.visibleCareAreas.first { $0.id == householdAreaID }?.name == "Casa Rossi")

        store.moveVisibleArea(id: householdAreaID, direction: .up)
        #expect(Array(store.visibleCareAreas.map(\.id).prefix(2)) == [householdAreaID, primaryAreaID])

        store.moveVisibleArea(id: householdAreaID, direction: .down)
        #expect(Array(store.visibleCareAreas.map(\.id).prefix(2)) == [primaryAreaID, householdAreaID])

        store.reorderVisibleAreas([careCircleAreaID, householdAreaID, primaryAreaID])
        #expect(store.visibleCareAreas.map(\.id) == [careCircleAreaID, householdAreaID, primaryAreaID])

        #expect(store.createCareCircleArea(name: "Zia Teresa") == false)
    }

    @Test func viewOnlyAreaMembersCannotRenameAreas() async throws {
        let store = FiloCuraStore()
        let areaID = store.selectedAreaID
        let originalName = store.currentArea.name

        store.updateAreaAccess(memberID: FiloCuraSeed.annaID, accessRole: .canView)
        store.renameArea(id: areaID, name: "Nome privato")
        #expect(store.currentArea.name == originalName)

        guard let areaIndex = store.careAreas.firstIndex(where: { $0.id == areaID }),
              let membershipIndex = store.careAreas[areaIndex].memberships.firstIndex(where: { $0.memberID == FiloCuraSeed.annaID }) else {
            Issue.record("Missing test membership")
            return
        }
        store.careAreas[areaIndex].memberships[membershipIndex].accessRole = .canManage
        store.renameArea(id: areaID, name: "Cura di mamma")
        #expect(store.currentArea.name == "Cura di mamma")
    }

    @Test func viewOnlyAreaMembersCannotMutateCareData() async throws {
        let store = FiloCuraStore()
        let originalMedicationCount = store.medications.count
        let originalTaskCount = store.tasks.count
        let doctor = try #require(store.doctors.first)
        let originalDoctorName = doctor.name
        let medication = try #require(store.medications.first)
        let task = try #require(store.tasks.first)

        store.updateAreaAccess(memberID: FiloCuraSeed.annaID, accessRole: .canView)
        store.addMedication(name: "Farmaco privato", dosage: "1", frequency: "Ogni giorno", timeText: "09:00", prescribingDoctorID: doctor.id, notes: "")
        store.addQuickTask(title: "Compito privato", assignee: FiloCuraSeed.annaID, dueText: "Oggi", priority: .medium)
        store.updateDoctor(doctorID: doctor.id, name: "Nome non autorizzato", specialty: "", location: "", phone: "", email: "", notes: "", symbol: "stethoscope")
        store.setMedicationStatus(medicationID: medication.id, status: .taken)
        store.markTaskDone(taskID: task.id)

        #expect(store.medications.count == originalMedicationCount)
        #expect(store.tasks.count == originalTaskCount)
        #expect(store.doctors.first?.name == originalDoctorName)
        #expect(store.medications.first { $0.id == medication.id }?.todayStatus == medication.todayStatus)
        #expect(store.tasks.first { $0.id == task.id }?.status == task.status)
    }

    @Test func notificationPersistenceUpdatesAreaSnapshots() async throws {
        var snapshot = FiloCuraStoreSnapshot(store: FiloCuraStore())
        let medicationID = try #require(snapshot.areas.first?.content.medications.first?.id)
        let taskID = try #require(snapshot.areas.first?.content.tasks.first?.id)

        let didUpdateMedication = snapshot.updateMedicationStatusEverywhere(medicationID: medicationID, status: .taken)
        let didUpdateTask = snapshot.updateTaskStatusEverywhere(taskID: taskID, status: .done)

        #expect(didUpdateMedication)
        #expect(didUpdateTask)

        #expect(snapshot.medications.first { $0.id == medicationID }?.todayStatus == .taken)
        #expect(snapshot.areas.first?.content.medications.first { $0.id == medicationID }?.todayStatus == .taken)
        #expect(snapshot.tasks.first { $0.id == taskID }?.status == .done)
        #expect(snapshot.areas.first?.content.tasks.first { $0.id == taskID }?.status == .done)
    }

    @Test func notificationPersistenceRespectsAreaManagementRole() async throws {
        let store = FiloCuraStore()
        let medication = try #require(store.medications.first)
        let task = try #require(store.tasks.first)

        store.updateAreaAccess(memberID: FiloCuraSeed.annaID, accessRole: .canView)
        var snapshot = FiloCuraStoreSnapshot(store: store)

        let didUpdateMedication = snapshot.updateMedicationStatusEverywhere(medicationID: medication.id, status: .taken)
        let didUpdateTask = snapshot.updateTaskStatusEverywhere(taskID: task.id, status: .done)

        #expect(didUpdateMedication == false)
        #expect(didUpdateTask == false)
        #expect(snapshot.medications.first { $0.id == medication.id }?.todayStatus == medication.todayStatus)
        #expect(snapshot.areas.first?.content.medications.first { $0.id == medication.id }?.todayStatus == medication.todayStatus)
        #expect(snapshot.tasks.first { $0.id == task.id }?.status == task.status)
        #expect(snapshot.areas.first?.content.tasks.first { $0.id == task.id }?.status == task.status)
    }

    @Test func spaceProfileAdaptsVocabularyAndSectionsForHousehold() async throws {
        let care = SpaceProfile.profile(for: .primaryCare)
        let circle = SpaceProfile.profile(for: .careCircle)
        let household = SpaceProfile.profile(for: .household)

        #expect(care.folderTitle == "Fascicolo")
        #expect(circle.folderTitle == "Fascicolo")
        #expect(household.folderTitle == "Documenti")
        #expect(household.contactsLabel == "Contatti")
        #expect(household.prefersMedicationsInTabBar == false)
        #expect(household.includesMedicationSetupGuide == false)
        #expect(household.showsCareProfileFields == false)
        #expect(care.prefersMedicationsInTabBar)
        #expect(care.defaultEventCategory == .visitaMedica)
        #expect(household.defaultEventCategory == .altro)
        #expect(household.eventCategories.contains(.farmaco) == false)
        #expect(care.eventCategories.contains(.farmaco) == false)
    }

    @Test func spaceProfileKeepsCurrentCategorySelectableWhenEditing() async throws {
        let household = SpaceProfile.profile(for: .household)

        #expect(household.eventCategories.contains(.turnoAssistenza) == false)
        #expect(household.eventCategories(including: .turnoAssistenza).contains(.turnoAssistenza))
        #expect(household.expenseCategories(including: .assistance).contains(.assistance))
        #expect(household.noteCategories(including: .umore).contains(.umore))
        #expect(household.eventCategories(including: .altro).filter { $0 == .altro }.count == 1)
    }

    @Test func householdMedicationNotificationsSkipCareVocabulary() async throws {
        let calendar = Calendar.current
        let now = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: Date())!
        let medication = Medication(
            id: UUID(),
            name: "Vitamina C",
            dosage: "1 compressa",
            frequency: "Ogni giorno",
            timeText: "08:00",
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: UUID(),
            notes: "",
            notifyMembers: [],
            todayStatus: .pending
        )

        let householdSchedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [medication],
            events: [],
            tasks: [],
            members: [],
            assistedPersonName: "La mia casa",
            spaceProfile: SpaceProfile.profile(for: .household),
            now: now,
            calendar: calendar
        )
        let careSchedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [medication],
            events: [],
            tasks: [],
            members: [],
            assistedPersonName: "Maria Rossi",
            spaceProfile: SpaceProfile.profile(for: .primaryCare),
            now: now,
            calendar: calendar
        )

        let householdSubtitles = householdSchedule.map(\.subtitle)
        #expect(!householdSubtitles.isEmpty)
        #expect(householdSubtitles.allSatisfy { !$0.contains("La mia casa") })
        #expect(householdSubtitles.allSatisfy { !$0.contains("terapia") })
        #expect(careSchedule.contains { $0.subtitle.contains("Maria Rossi") })
    }

    @Test func timeOfDayParsesAndNormalizesLooseInput() async throws {
        #expect(FiloTimeOfDay.parse("08:00")?.minutesFromMidnight == 480)
        #expect(FiloTimeOfDay.parse("8")?.text == "08:00")
        #expect(FiloTimeOfDay.parse("8.30")?.text == "08:30")
        #expect(FiloTimeOfDay.parse("25:00") == nil)
        #expect(FiloTimeOfDay.parse("orario") == nil)
        #expect(FiloTimeOfDay.firstIn("Oggi, 14:30")?.text == "14:30")
        #expect(FiloTimeOfDay.normalized("9.5") == "09:05")
        #expect(FiloTimeOfDay.normalized("testo libero") == "testo libero")
        // Ordinamento numerico, non alfabetico: 9:00 viene prima di 13:00.
        #expect(FiloTimeOfDay.sortValue(of: "9:00") < FiloTimeOfDay.sortValue(of: "13:00"))
        #expect(FiloTimeOfDay.sortValue(of: "non valido") == 24 * 60)
    }

    @Test func medicationTimesAreNormalizedOnSave() async throws {
        let store = FiloCuraStore()
        store.addMedication(
            name: "Test orario",
            dosage: "1",
            frequency: "Ogni giorno",
            timeTexts: ["8", "20.30"],
            startDate: "Oggi",
            endDate: "Continuativa",
            prescribingDoctorID: FiloCuraSeed.ferriID,
            notes: ""
        )

        let saved = store.medications.filter { $0.name == "Test orario" }.map(\.timeText).sorted()
        #expect(saved == ["08:00", "20:30"])
    }

    @Test func expenseAmountsAreRoundedToCentsOnEntry() async throws {
        let store = FiloCuraStore()
        store.addQuickExpense(title: "Arrotondamento", amount: 12.345678, paidBy: FiloCuraSeed.annaID)
        let expense = try #require(store.expenses.first { $0.title == "Arrotondamento" })
        #expect(expense.amount == 12.35)
    }

    @Test func activityAuthorIsCurrentUser() async throws {
        let customUserID = UUID()
        let seed = FiloCuraSeed.starter(personName: "Test", relationName: "Mamma", city: "Milano", userName: "Io", userRole: .referente)
        let store = FiloCuraStore(seed: seed, currentUserID: FiloCuraSeed.annaID)
        store.addQuickNote(message: "Nota mia", category: .salute)

        #expect(store.notes.first?.authorID == store.currentUserID)
        _ = customUserID
    }

    @Test func documentExpiryGeneratesRemindersBeforeDeadline() async throws {
        let calendar = Calendar.current
        let now = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: Date())!
        let expiry = calendar.date(byAdding: .day, value: 40, to: now)!
        let document = PersonDocument(id: UUID(), name: "Contrassegno", detail: "N. 123", kind: .parkingPermit, sourceKind: .photo, expiryDate: expiry)
        let documentWithoutExpiry = PersonDocument(id: UUID(), name: "Tessera", detail: "", kind: .identity, sourceKind: .photo)

        let schedule = FiloLocalNotificationScheduler.makeSchedule(
            medications: [], events: [], tasks: [], members: [],
            personDocuments: [document, documentWithoutExpiry],
            now: now, calendar: calendar
        )

        let documentItems = schedule.filter { $0.id.contains("document.") }
        #expect(documentItems.count == 3) // 30 e 7 giorni prima + giorno stesso
        #expect(documentItems.allSatisfy { $0.id.contains(document.id.uuidString) })
        #expect(documentItems.contains { $0.body.contains("scade tra 30 giorni") })
        #expect(documentItems.contains { $0.body.contains("scade oggi") })
    }

    @Test func secondaryAreasCanBeDeletedWithTheirContent() async throws {
        let store = FiloCuraStore()
        #expect(store.createHouseholdArea())
        let householdID = store.selectedAreaID
        store.addQuickExpense(title: "Spesa casa", amount: 12, paidBy: FiloCuraSeed.annaID)

        #expect(store.canDeleteArea(id: FiloCuraSeed.primaryCareAreaID) == false)
        #expect(store.canDeleteArea(id: householdID))
        #expect(store.deleteArea(id: householdID))

        #expect(store.careAreas.contains { $0.id == householdID } == false)
        #expect(store.areaContentsByID[householdID] == nil)
        #expect(store.selectedAreaID == FiloCuraSeed.primaryCareAreaID)
        // L'unica area rimasta non deve essere eliminabile.
        #expect(store.canDeleteArea(id: FiloCuraSeed.primaryCareAreaID) == false)
    }

    @Test func expensesCSVUsesItalianFormat() async throws {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 9))!
        let expenses = [
            Expense(id: UUID(), title: "Farmacia; sciroppo", amount: 12.5, category: .pharmacy, dateText: "9 mar", date: date, paidBy: FiloCuraSeed.annaID, receiptName: "", notes: "Nota \"tra virgolette\"", splitBetween: [FiloCuraSeed.annaID])
        ]

        let csv = FiloExport.expensesCSV(expenses) { _ in "Anna Rossi" }
        let lines = csv.split(separator: "\n").map(String.init)

        #expect(lines.first == "Data;Titolo;Categoria;Importo;Pagato da;Note")
        #expect(lines.count == 2)
        #expect(lines[1].contains("09/03/2026"))
        #expect(lines[1].contains("12,50"))
        #expect(lines[1].contains("\"Farmacia; sciroppo\""))
        #expect(lines[1].contains("Anna Rossi"))
    }

    @Test func doseLogRecordsTakenAndClearsOnRevert() async throws {
        let store = FiloCuraStore()
        let medication = try #require(store.medications.first { $0.todayStatus == .pending })

        store.setMedicationStatus(medicationID: medication.id, status: .taken)
        #expect(store.doseLog.contains { $0.medicationID == medication.id && $0.status == .taken })

        store.setMedicationStatus(medicationID: medication.id, status: .pending)
        #expect(store.doseLog.contains { $0.medicationID == medication.id } == false)

        store.setMedicationStatus(medicationID: medication.id, status: .missed)
        let entries = store.doseLog.filter { $0.medicationID == medication.id }
        #expect(entries.count == 1)
        #expect(entries.first?.status == .missed)
    }

    @Test func dailyRolloverLogsUntakenDosesAsMissed() async throws {
        let suiteName = "FiloCuraTests.rolloverLog.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let calendar = Calendar(identifier: .gregorian)
        let firstDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 8))!
        let secondDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 19, hour: 8))!

        let store = FiloCuraStore()
        let untakenCount = store.medications.filter { $0.todayStatus != .taken }.count
        #expect(untakenCount > 0)

        store.refreshForCurrentDay(now: firstDay, defaults: defaults)
        store.refreshForCurrentDay(now: secondDay, defaults: defaults)

        let missedEntries = store.doseLog.filter { $0.dayKey == "2026-5-18" && $0.status == .missed }
        #expect(missedEntries.count == untakenCount)

        // Il rollover non deve duplicare le voci gia registrate.
        let thirdDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 8))!
        store.refreshForCurrentDay(now: thirdDay, defaults: defaults)
        #expect(store.doseLog.filter { $0.dayKey == "2026-5-18" }.count == missedEntries.count)
    }

    @Test func doseAdherenceCombinesLogAndToday() async throws {
        let store = FiloCuraStore()
        let medication = try #require(store.medications.first { $0.todayStatus == .pending })
        store.setMedicationStatus(medicationID: medication.id, status: .taken)

        let days = store.doseAdherence(lastDays: 7)
        #expect(days.count == 7)
        let today = try #require(days.last)
        #expect(today.total == store.medications.count)
        #expect(today.taken == store.medications.filter { $0.todayStatus == .taken }.count)
    }

    @Test func measurementsAreRecordedAndListedByKind() async throws {
        let store = FiloCuraStore()
        store.addMeasurement(kind: .pressure, value: 125, secondaryValue: 78)
        store.addMeasurement(kind: .weight, value: 63.5)
        store.addMeasurement(kind: .weight, value: 0) // invalida: ignorata

        #expect(store.measurements.count == 2)
        let pressure = try #require(store.measurements(of: .pressure).first)
        #expect(pressure.displayValue == "125/78")
        let weight = try #require(store.measurements(of: .weight).first)
        #expect(weight.displayValue == "63.5")
        #expect(weight.secondaryValue == nil)
        #expect(store.notes.first?.message.contains("Pressione") == false || store.notes.count >= 2)
    }

    @Test func imageBytesAreDroppedFromEncodingOnceFileExists() async throws {
        let expense = Expense(
            id: UUID(), title: "Con ricevuta", amount: 10, category: .other, dateText: "Oggi",
            paidBy: FiloCuraSeed.annaID, receiptName: "Ricevuta", notes: "", splitBetween: [FiloCuraSeed.annaID],
            receiptFileURL: URL(fileURLWithPath: "/tmp/ricevuta.jpg"), receiptImageData: Data("bytes".utf8)
        )
        let decoded = try JSONDecoder().decode(Expense.self, from: JSONEncoder().encode(expense))

        #expect(decoded.receiptFileURL != nil)
        #expect(decoded.receiptImageData == nil)
    }

    @Test func legacyEmbeddedImageBytesSurviveEncodingUntilMigrated() async throws {
        let expense = Expense(
            id: UUID(), title: "Solo bytes", amount: 10, category: .other, dateText: "Oggi",
            paidBy: FiloCuraSeed.annaID, receiptName: "Ricevuta", notes: "", splitBetween: [FiloCuraSeed.annaID],
            receiptFileURL: nil, receiptImageData: Data("bytes".utf8)
        )
        let decoded = try JSONDecoder().decode(Expense.self, from: JSONEncoder().encode(expense))

        #expect(decoded.receiptImageData == Data("bytes".utf8))
    }

    @Test func migrationMovesEmbeddedImagesToFiles() async throws {
        var content = CareAreaContent(seed: .sample)
        content.expenses.append(
            Expense(id: UUID(), title: "Da migrare", amount: 5, category: .other, dateText: "Oggi", paidBy: FiloCuraSeed.annaID, receiptName: "R", notes: "", splitBetween: [FiloCuraSeed.annaID], receiptImageData: Data("ricevuta".utf8))
        )
        content.notes.append(
            CareNote(id: UUID(), authorID: FiloCuraSeed.annaID, dateText: "Ora", message: "Foto", category: .casa, attachmentName: "foto.jpg", attachmentImageData: Data("nota".utf8), relatedTaskID: nil)
        )
        content.personDocuments.append(
            PersonDocument(id: UUID(), name: "Tessera", detail: "", kind: .identity, sourceKind: .photo, imageData: Data("doc".utf8))
        )

        let didChange = FiloCuraStore.migrateEmbeddedImages(in: &content)
        defer {
            for url in [content.expenses.last?.receiptFileURL, content.notes.last?.attachmentFileURL, content.personDocuments.last?.fileURL].compactMap({ $0 }) {
                FiloDocumentStorage.deleteStoredFile(at: url)
            }
        }

        #expect(didChange)
        let migratedExpenseURL = try #require(content.expenses.last?.receiptFileURL)
        let migratedNoteURL = try #require(content.notes.last?.attachmentFileURL)
        let migratedDocumentURL = try #require(content.personDocuments.last?.fileURL)
        #expect(FileManager.default.fileExists(atPath: migratedExpenseURL.path))
        #expect(FileManager.default.fileExists(atPath: migratedNoteURL.path))
        #expect(FileManager.default.fileExists(atPath: migratedDocumentURL.path))
        // I byte restano disponibili in memoria per le anteprime correnti.
        #expect(content.expenses.last?.receiptImageData != nil)
        // E una seconda passata non deve duplicare i file.
        #expect(FiloCuraStore.migrateEmbeddedImages(in: &content) == false)
    }

    @Test func monthlyTotalCountsOnlyCurrentMonthExpenses() async throws {
        let store = FiloCuraStore(seed: .starter(personName: "Test", relationName: "Mamma", city: "Milano", userName: "Anna", userRole: .referente))
        let calendar = Calendar.current
        let today = Date()
        let twoMonthsAgo = try #require(calendar.date(byAdding: .month, value: -2, to: today))

        store.addQuickExpense(title: "Spesa di oggi", amount: 50, paidBy: FiloCuraSeed.annaID, date: today)
        store.addQuickExpense(title: "Spesa vecchia", amount: 200, paidBy: FiloCuraSeed.annaID, dateText: FiloDateText.dateString(from: twoMonthsAgo), date: twoMonthsAgo)

        // Le spese salvate prima del campo `date` hanno solo il testo:
        // se il testo indica oggi devono contare nel mese corrente.
        store.expenses.append(
            Expense(id: UUID(), title: "Spesa legacy", amount: 10, category: .other, dateText: "Oggi", paidBy: FiloCuraSeed.annaID, receiptName: "", notes: "", splitBetween: [FiloCuraSeed.annaID])
        )

        #expect(store.monthlyTotal == 60)
        #expect(store.allTimeExpenseTotal == 260)
        #expect(store.monthlyExpenses.count == 2)
        #expect(store.expenses.count == 3)
    }

    @Test func editingSharedExpenseKeepsPaidReimbursements() async throws {
        let store = FiloCuraStore()
        store.addQuickExpense(
            title: "Spesa condivisa",
            amount: 90,
            paidBy: FiloCuraSeed.annaID,
            splitBetween: [FiloCuraSeed.annaID, FiloCuraSeed.lucaID, FiloCuraSeed.marcoID]
        )
        let expense = try #require(store.expenses.first)
        let lucaShare = try #require(store.reimbursements.first { $0.sourceExpenseID == expense.id && $0.debtor == FiloCuraSeed.lucaID })
        store.toggleReimbursementPaid(lucaShare)

        store.updateExpense(
            expenseID: expense.id,
            title: "Spesa condivisa aggiornata",
            amount: 90,
            paidBy: FiloCuraSeed.annaID,
            category: expense.category,
            dateText: expense.dateText,
            receiptName: expense.receiptName,
            notes: expense.notes,
            splitBetween: [FiloCuraSeed.annaID, FiloCuraSeed.lucaID, FiloCuraSeed.marcoID]
        )

        let updatedLucaShare = try #require(store.reimbursements.first { $0.sourceExpenseID == expense.id && $0.debtor == FiloCuraSeed.lucaID })
        let updatedMarcoShare = try #require(store.reimbursements.first { $0.sourceExpenseID == expense.id && $0.debtor == FiloCuraSeed.marcoID })
        #expect(updatedLucaShare.isPaid)
        #expect(updatedLucaShare.id == lucaShare.id)
        #expect(updatedMarcoShare.isPaid == false)
    }

    @Test func reimbursementSharesAreRoundedToCents() async throws {
        let store = FiloCuraStore()
        store.addQuickExpense(
            title: "Spesa non divisibile",
            amount: 10,
            paidBy: FiloCuraSeed.annaID,
            splitBetween: [FiloCuraSeed.annaID, FiloCuraSeed.lucaID, FiloCuraSeed.marcoID]
        )
        let expense = try #require(store.expenses.first { $0.title == "Spesa non divisibile" })
        let shares = store.reimbursements.filter { $0.sourceExpenseID == expense.id }

        #expect(shares.count == 2)
        #expect(shares.allSatisfy { $0.amount == 3.33 })
    }

    @Test func activityNotesCarryCreationDate() async throws {
        let store = FiloCuraStore()
        store.addQuickNote(message: "Nota con orario reale", category: .salute)

        let note = try #require(store.notes.first)
        let createdAt = try #require(note.createdAt)
        #expect(Calendar.current.isDateInToday(createdAt))
        #expect(note.displayDateText != "Ora")
        #expect(note.displayDateText.contains("Oggi"))
    }

    @Test func snoozeNotificationsSurviveSchedulerResync() async throws {
        let pending = [
            "filocura.medication.ABC.2026-7-4-8-0",
            "filocura.medication.ABC.2026-7-4-8-0.followup15",
            "filocura.medication.ABC.2026-7-4-8-0.snooze.1751600000",
            "filocura.event.DEF.atTime",
            "altra-app.notifica"
        ]

        let replaceable = FiloLocalNotificationScheduler.replaceableFiloIdentifiers(in: pending)

        #expect(replaceable.contains("filocura.medication.ABC.2026-7-4-8-0"))
        #expect(replaceable.contains("filocura.medication.ABC.2026-7-4-8-0.followup15"))
        #expect(replaceable.contains("filocura.event.DEF.atTime"))
        #expect(replaceable.allSatisfy { !$0.contains(".snooze.") })
        #expect(replaceable.allSatisfy { $0.hasPrefix("filocura.") })
    }

    @Test func dailyRefreshResetsMedicationsInAllAreas() async throws {
        let suiteName = "FiloCuraTests.dailyRefreshAllAreas.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let calendar = Calendar(identifier: .gregorian)
        let firstDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 18, hour: 8, minute: 0))!
        let secondDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 19, hour: 8, minute: 0))!

        let store = FiloCuraStore()
        #expect(store.medications.contains { $0.todayStatus == .taken })

        // Passando all'area casa, i farmaci della cura primaria restano
        // nel contenuto non selezionato: il refresh deve resettare anche quelli.
        #expect(store.createHouseholdArea())
        #expect(store.selectedAreaID != FiloCuraSeed.primaryCareAreaID)

        store.refreshForCurrentDay(now: firstDay, defaults: defaults)
        store.refreshForCurrentDay(now: secondDay, defaults: defaults)

        let primaryContent = try #require(store.areaContentsByID[FiloCuraSeed.primaryCareAreaID])
        #expect(primaryContent.medications.allSatisfy { $0.todayStatus == .pending })
    }

    @Test func dailyRefreshMigratesLegacyPerAreaKey() async throws {
        let suiteName = "FiloCuraTests.dailyRefreshLegacy.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = FiloCuraStore()
        #expect(store.medications.contains { $0.todayStatus == .taken })

        let legacyKey = "filocura.lastMedicationStatusDay.\(store.selectedAreaID.uuidString)"
        defaults.set("2026-5-18", forKey: legacyKey)

        let calendar = Calendar(identifier: .gregorian)
        let newDay = calendar.date(from: DateComponents(year: 2026, month: 5, day: 19, hour: 8, minute: 0))!
        store.refreshForCurrentDay(now: newDay, defaults: defaults)

        #expect(store.medications.allSatisfy { $0.todayStatus == .pending })
        #expect(defaults.string(forKey: legacyKey) == nil)
    }

    @Test func unreadableStoreFileIsPreservedInsteadOfDiscarded() async throws {
        let fileManager = FileManager.default
        let storeURL = FiloCuraPersistence.fileURL
        let directory = storeURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        // Mette al sicuro un eventuale store reale prima della prova.
        let safetyURL = directory.appendingPathComponent("filocura-store.test-safety.json")
        let hadExistingStore = fileManager.fileExists(atPath: storeURL.path)
        if hadExistingStore {
            try? fileManager.removeItem(at: safetyURL)
            try fileManager.moveItem(at: storeURL, to: safetyURL)
        }
        defer {
            try? fileManager.removeItem(at: storeURL)
            for url in (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            where url.lastPathComponent.hasPrefix("filocura-store.corrotto-") {
                try? fileManager.removeItem(at: url)
            }
            if hadExistingStore {
                try? fileManager.moveItem(at: safetyURL, to: storeURL)
            }
        }

        try Data("{ json non valido".utf8).write(to: storeURL)

        #expect(FiloCuraPersistence.load() == nil)
        #expect(fileManager.fileExists(atPath: storeURL.path) == false)

        let preserved = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))?
            .filter { $0.lastPathComponent.hasPrefix("filocura-store.corrotto-") } ?? []
        #expect(preserved.count == 1)
    }

    @Test func directionsRejectLookalikeMapHosts() async throws {
        #expect(FiloDirections.isGoogleMapURL(URL(string: "https://maps.google.com/maps?q=ospedale")!))
        #expect(FiloDirections.isGoogleMapURL(URL(string: "https://maps.app.goo.gl/abc")!))
        #expect(FiloDirections.isAppleMapURL(URL(string: "https://maps.apple.com/?q=ospedale")!))
        #expect(FiloDirections.isGoogleMapURL(URL(string: "https://evilgoogle.com/maps?q=ospedale")!) == false)
        #expect(FiloDirections.isGoogleMapURL(URL(string: "https://maps.google.evil.example/maps?q=ospedale")!) == false)
        #expect(FiloDirections.isAppleMapURL(URL(string: "https://maps.apple.com.evil.example/?q=ospedale")!) == false)
    }

    private func privacyText(for notification: FiloScheduledNotification) -> String {
        [
            notification.privacySafeTitle,
            notification.privacySafeSubtitle,
            notification.privacySafeBody,
            notification.privacySafeUserInfo.values.joined(separator: " ")
        ].joined(separator: " ")
    }
}
