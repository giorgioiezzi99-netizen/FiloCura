import UIKit
import UserNotifications

extension Notification.Name {
    static let filoMedicationStatusChanged = Notification.Name("filocura.medicationStatusChanged")
    static let filoTaskCompleted = Notification.Name("filocura.taskCompleted")
}

enum FiloNotificationPayload {
    static let itemID = "itemID"
    static let status = "status"
}

final class FiloNotificationAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        FiloNotificationCategories.register()
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        FiloNotificationResponseHandler.handle(response)
    }
}

private enum FiloNotificationActionID {
    static let medicationTaken = "filocura.action.medication.taken"
    static let medicationSnooze = "filocura.action.medication.snooze"
    static let taskComplete = "filocura.action.task.complete"
    static let open = "filocura.action.open"
    static let directions = "filocura.action.directions"
    static let markRead = "filocura.action.markRead"
}

private enum FiloNotificationCategories {
    static func register() {
        let medication = UNNotificationCategory(
            identifier: NotificationKind.medication.rawValue,
            actions: [
                UNNotificationAction(
                    identifier: FiloNotificationActionID.medicationTaken,
                    title: "Segna presa",
                    options: []
                ),
                UNNotificationAction(
                    identifier: FiloNotificationActionID.medicationSnooze,
                    title: "Ricordamelo",
                    options: []
                )
            ],
            intentIdentifiers: []
        )

        let appointment = UNNotificationCategory(
            identifier: NotificationKind.appointment.rawValue,
            actions: [
                UNNotificationAction(
                    identifier: FiloNotificationActionID.open,
                    title: "Apri agenda",
                    options: [.foreground]
                ),
                UNNotificationAction(
                    identifier: FiloNotificationActionID.directions,
                    title: "Indicazioni",
                    options: [.foreground]
                )
            ],
            intentIdentifiers: []
        )

        let post = UNNotificationCategory(
            identifier: NotificationKind.doctorNote.rawValue,
            actions: [
                UNNotificationAction(
                    identifier: FiloNotificationActionID.markRead,
                    title: "Letta",
                    options: []
                ),
                UNNotificationAction(
                    identifier: FiloNotificationActionID.open,
                    title: "Leggi",
                    options: [.foreground]
                )
            ],
            intentIdentifiers: []
        )

        let expense = UNNotificationCategory(
            identifier: NotificationKind.expense.rawValue,
            actions: [
                UNNotificationAction(
                    identifier: FiloNotificationActionID.open,
                    title: "Vedi spesa",
                    options: [.foreground]
                )
            ],
            intentIdentifiers: []
        )

        let task = UNNotificationCategory(
            identifier: NotificationKind.task.rawValue,
            actions: [
                UNNotificationAction(
                    identifier: FiloNotificationActionID.taskComplete,
                    title: "Completa",
                    options: []
                ),
                UNNotificationAction(
                    identifier: FiloNotificationActionID.open,
                    title: "Apri",
                    options: [.foreground]
                )
            ],
            intentIdentifiers: []
        )

        UNUserNotificationCenter.current().setNotificationCategories([medication, appointment, post, expense, task])
    }
}

private enum FiloNotificationResponseHandler {
    static func handle(_ response: UNNotificationResponse) {
        let request = response.notification.request
        switch response.actionIdentifier {
        case FiloNotificationActionID.medicationTaken:
            updateMedicationStatus(from: request.identifier, status: .taken)
        case FiloNotificationActionID.medicationSnooze:
            snooze(request)
        case FiloNotificationActionID.taskComplete:
            completeTask(from: request.identifier)
        case FiloNotificationActionID.markRead:
            break
        default:
            break
        }
    }

    private static func updateMedicationStatus(from identifier: String, status: MedicationDoseStatus) {
        guard let medicationID = uuid(in: identifier, after: "filocura.medication.") else { return }
        var didUpdate = false
        FiloCuraPersistence.update { snapshot in
            guard let index = snapshot.medications.firstIndex(where: { $0.id == medicationID }) else { return }
            snapshot.medications[index].todayStatus = status
            didUpdate = true
        }
        if didUpdate {
            removePendingRequests(containing: "filocura.medication.\(medicationID.uuidString)")
            NotificationCenter.default.post(
                name: .filoMedicationStatusChanged,
                object: nil,
                userInfo: [
                    FiloNotificationPayload.itemID: medicationID,
                    FiloNotificationPayload.status: status.rawValue
                ]
            )
        }
    }

    private static func completeTask(from identifier: String) {
        guard let taskID = uuid(in: identifier, after: "filocura.task.") else { return }
        var didUpdate = false
        FiloCuraPersistence.update { snapshot in
            guard let index = snapshot.tasks.firstIndex(where: { $0.id == taskID }) else { return }
            snapshot.tasks[index].status = .done
            didUpdate = true
        }
        if didUpdate {
            removePendingRequests(containing: "filocura.task.\(taskID.uuidString)")
            NotificationCenter.default.post(
                name: .filoTaskCompleted,
                object: nil,
                userInfo: [FiloNotificationPayload.itemID: taskID]
            )
        }
    }

    private static func snooze(_ request: UNNotificationRequest) {
        let content = request.content.mutableCopy() as? UNMutableNotificationContent ?? UNMutableNotificationContent()
        content.title = request.content.title
        content.subtitle = request.content.subtitle
        content.body = request.content.body
        content.sound = .default
        content.threadIdentifier = request.content.threadIdentifier
        content.categoryIdentifier = request.content.categoryIdentifier
        content.userInfo = request.content.userInfo

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 15 * 60, repeats: false)
        let snoozeRequest = UNNotificationRequest(
            identifier: "\(request.identifier).snooze.\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(snoozeRequest)
    }

    private static func removePendingRequests(containing identifierFragment: String) {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let matchingIdentifiers = requests
                .map(\.identifier)
                .filter { $0.contains(identifierFragment) }
            guard !matchingIdentifiers.isEmpty else { return }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: matchingIdentifiers)
        }
    }

    private static func uuid(in identifier: String, after prefix: String) -> UUID? {
        guard identifier.hasPrefix(prefix) else { return nil }
        let remainder = identifier.dropFirst(prefix.count)
        let uuidText = remainder.split(separator: ".").first.map(String.init) ?? String(remainder)
        return UUID(uuidString: uuidText)
    }
}
