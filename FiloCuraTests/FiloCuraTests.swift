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
}
