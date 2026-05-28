import UIKit
import UserNotifications
import UserNotificationsUI

@objc(NotificationViewController)
final class NotificationViewController: UIViewController, UNNotificationContentExtension {
    private static let defaultHeight: CGFloat = 286
    private static let contentWidth: CGFloat = 380

    private var activePalette = NotificationPalette.default

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        preferredContentSize = CGSize(width: Self.contentWidth, height: Self.defaultHeight)
        render(
            title: "FiloCura",
            subtitle: "",
            body: "Caricamento promemoria...",
            categoryKey: "salute",
            categoryLabel: "Promemoria",
            priorityKey: "medium",
            priorityLabel: "Media",
            memberName: "",
            meta: "",
            primaryAction: nil,
            secondaryAction: nil
        )
    }

    func didReceive(_ notification: UNNotification) {
        let content = notification.request.content
        let categoryKey = stringValue(content.userInfo["filocura.category"]) ?? categoryKey(for: content.categoryIdentifier)
        let priorityKey = stringValue(content.userInfo["filocura.priority"]) ?? "medium"
        let priorityLabel = stringValue(content.userInfo["filocura.priorityLabel"]) ?? label(forPriority: priorityKey)
        let categoryLabel = stringValue(content.userInfo["filocura.categoryLabel"]) ?? categoryLabel(for: categoryKey)
        let memberName = stringValue(content.userInfo["filocura.memberName"]) ?? content.subtitle
        let meta = stringValue(content.userInfo["filocura.meta"]) ?? ""
        let primaryAction = stringValue(content.userInfo["filocura.primaryActionTitle"])
        let secondaryAction = stringValue(content.userInfo["filocura.secondaryActionTitle"])

        activePalette = NotificationPalette.palette(for: categoryKey)
        let height: CGFloat = priorityKey == "high" || priorityKey == "critical" ? 318 : Self.defaultHeight
        preferredContentSize = CGSize(width: Self.contentWidth, height: height)
        render(
            title: content.title,
            subtitle: content.subtitle,
            body: content.body,
            categoryKey: categoryKey,
            categoryLabel: categoryLabel,
            priorityKey: priorityKey,
            priorityLabel: priorityLabel,
            memberName: memberName,
            meta: meta,
            primaryAction: primaryAction,
            secondaryAction: secondaryAction
        )
    }

    private func render(
        title: String,
        subtitle: String,
        body: String,
        categoryKey: String,
        categoryLabel: String,
        priorityKey: String,
        priorityLabel: String,
        memberName: String,
        meta: String,
        primaryAction: String?,
        secondaryAction: String?
    ) {
        view.subviews.forEach { $0.removeFromSuperview() }

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 0.96) : .white
        }
        card.layer.cornerRadius = 24
        card.layer.cornerCurve = .continuous
        card.layer.masksToBounds = true
        view.addSubview(card)

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 12
        stack.alignment = .fill
        card.addSubview(stack)

        if priorityKey == "high" || priorityKey == "critical" {
            stack.addArrangedSubview(highPriorityBand(priorityLabel: priorityLabel))
        }

        let mainRow = UIStackView()
        mainRow.axis = .horizontal
        mainRow.alignment = .top
        mainRow.spacing = 14
        stack.addArrangedSubview(mainRow)

        mainRow.addArrangedSubview(iconTile(for: categoryKey))

        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = 6
        textStack.alignment = .fill
        mainRow.addArrangedSubview(textStack)

        let eyebrowRow = UIStackView()
        eyebrowRow.axis = .horizontal
        eyebrowRow.alignment = .center
        eyebrowRow.spacing = 8
        textStack.addArrangedSubview(eyebrowRow)

        let appLabel = label("FiloCura", size: 13, weight: .semibold, color: .secondaryLabel)
        eyebrowRow.addArrangedSubview(appLabel)
        eyebrowRow.addArrangedSubview(pill(categoryLabel, background: activePalette.tile, text: activePalette.deep, uppercase: true))
        if priorityKey == "medium" {
            eyebrowRow.addArrangedSubview(pill(priorityLabel, background: activePalette.soft, text: activePalette.deep, uppercase: false))
        }
        eyebrowRow.addArrangedSubview(UIView())

        textStack.addArrangedSubview(label(title, size: 20, weight: .bold, color: .label, lines: 2))

        if !subtitle.isEmpty {
            textStack.addArrangedSubview(label(subtitle, size: 14, weight: .semibold, color: activePalette.deep, lines: 1))
        } else if !memberName.isEmpty {
            textStack.addArrangedSubview(label(memberName, size: 14, weight: .semibold, color: activePalette.deep, lines: 1))
        }

        textStack.addArrangedSubview(label(body, size: 15, weight: .regular, color: .secondaryLabel, lines: 3))

        if !meta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let metaView = metaBox(text: meta)
            stack.addArrangedSubview(metaView)
        }

        let actions = [primaryAction, secondaryAction].compactMap { $0 }.filter { !$0.isEmpty }
        if !actions.isEmpty {
            let actionRow = UIStackView()
            actionRow.axis = .horizontal
            actionRow.spacing = 8
            actionRow.alignment = .center
            actionRow.addArrangedSubview(label("Azioni rapide", size: 12, weight: .bold, color: .secondaryLabel, lines: 1))
            for action in actions.prefix(2) {
                actionRow.addArrangedSubview(pill(action, background: activePalette.soft, text: activePalette.deep, uppercase: false))
            }
            actionRow.addArrangedSubview(UIView())
            stack.addArrangedSubview(actionRow)
        }

        NSLayoutConstraint.activate([
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            card.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            card.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8),

            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: card.bottomAnchor, constant: -16)
        ])
    }

    private func highPriorityBand(priorityLabel: String) -> UIView {
        let band = UIView()
        band.translatesAutoresizingMaskIntoConstraints = false
        band.backgroundColor = activePalette.accent
        band.layer.cornerRadius = 14
        band.layer.cornerCurve = .continuous

        let row = UIStackView()
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        band.addSubview(row)

        let pulse = UIView()
        pulse.translatesAutoresizingMaskIntoConstraints = false
        pulse.backgroundColor = .white
        pulse.layer.cornerRadius = 4
        row.addArrangedSubview(pulse)

        row.addArrangedSubview(label("Priorita \(priorityLabel.lowercased()) · richiede attenzione", size: 12, weight: .bold, color: .white, lines: 1))
        row.addArrangedSubview(UIView())

        NSLayoutConstraint.activate([
            band.heightAnchor.constraint(equalToConstant: 38),
            pulse.widthAnchor.constraint(equalToConstant: 8),
            pulse.heightAnchor.constraint(equalToConstant: 8),
            row.leadingAnchor.constraint(equalTo: band.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: band.trailingAnchor, constant: -12),
            row.topAnchor.constraint(equalTo: band.topAnchor),
            row.bottomAnchor.constraint(equalTo: band.bottomAnchor)
        ])

        return band
    }

    private func iconTile(for categoryKey: String) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = activePalette.tile
        container.layer.cornerRadius = 16
        container.layer.cornerCurve = .continuous

        let imageView = UIImageView(image: UIImage(systemName: symbol(for: categoryKey)))
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.tintColor = activePalette.accent
        imageView.contentMode = .scaleAspectFit
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 26, weight: .semibold)
        container.addSubview(imageView)

        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(equalToConstant: 58),
            container.heightAnchor.constraint(equalToConstant: 58),
            imageView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 31),
            imageView.heightAnchor.constraint(equalToConstant: 31)
        ])

        return container
    }

    private func metaBox(text: String) -> UIView {
        let container = UIView()
        container.backgroundColor = activePalette.soft
        container.layer.cornerRadius = 16
        container.layer.cornerCurve = .continuous

        let metaLabel = label(text, size: 13, weight: .medium, color: .secondaryLabel, lines: 2)
        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(metaLabel)

        NSLayoutConstraint.activate([
            metaLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            metaLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            metaLabel.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            metaLabel.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10)
        ])
        return container
    }

    private func label(_ text: String, size: CGFloat, weight: UIFont.Weight, color: UIColor, lines: Int = 1) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.numberOfLines = lines
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    private func pill(_ text: String, background: UIColor, text textColor: UIColor, uppercase: Bool) -> UILabel {
        let label = PaddingLabel(horizontal: 9, vertical: 4)
        label.text = uppercase ? text.uppercased() : text
        label.font = .systemFont(ofSize: 11, weight: .bold)
        label.textColor = textColor
        label.backgroundColor = background
        label.layer.cornerRadius = 10
        label.layer.cornerCurve = .continuous
        label.layer.masksToBounds = true
        label.numberOfLines = 1
        return label
    }

    private func stringValue(_ value: Any?) -> String? {
        if let value = value as? String, !value.isEmpty {
            return value
        }
        return nil
    }

    private func categoryKey(for identifier: String) -> String {
        switch identifier {
        case "Farmaco": "farmaco"
        case "Appuntamento": "appuntamento"
        case "Compito": "compito"
        case "Nota medica": "post"
        case "Spesa": "spesa"
        default: "spesa"
        }
    }

    private func categoryLabel(for key: String) -> String {
        switch key {
        case "farmaco": "Farmaco"
        case "appuntamento": "Appuntamento"
        case "compito": "Compito"
        case "post": "Nuovo post"
        case "spesa": "Spesa / Documento"
        case "salute": "Salute"
        default: "FiloCura"
        }
    }

    private func label(forPriority key: String) -> String {
        switch key {
        case "low": "Bassa"
        case "medium": "Media"
        case "high": "Alta"
        case "critical": "Critica"
        default: "Media"
        }
    }

    private func symbol(for categoryKey: String) -> String {
        switch categoryKey {
        case "farmaco": "pills.fill"
        case "appuntamento": "calendar.badge.clock"
        case "compito": "checklist"
        case "post": "bubble.left.and.bubble.right.fill"
        case "spesa": "doc.text.fill"
        case "salute": "heart.text.square.fill"
        default: "bell.badge.fill"
        }
    }
}

private final class PaddingLabel: UILabel {
    private let insets: UIEdgeInsets

    init(horizontal: CGFloat, vertical: CGFloat) {
        insets = UIEdgeInsets(top: vertical, left: horizontal, bottom: vertical, right: horizontal)
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        insets = .zero
        super.init(coder: coder)
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}

private struct NotificationPalette {
    let accent: UIColor
    let deep: UIColor
    let tile: UIColor
    let soft: UIColor

    static let `default` = NotificationPalette(
        accent: UIColor(hex: 0x1F8076),
        deep: UIColor(hex: 0x125F57),
        tile: UIColor(hex: 0xC7E1DB),
        soft: UIColor(hex: 0xE9F3F1)
    )

    static func palette(for categoryKey: String) -> NotificationPalette {
        switch categoryKey {
        case "farmaco":
            NotificationPalette(accent: UIColor(hex: 0xE0664A), deep: UIColor(hex: 0xB84A33), tile: UIColor(hex: 0xF8DDD3), soft: UIColor(hex: 0xFDF3EF))
        case "appuntamento":
            NotificationPalette(accent: UIColor(hex: 0xE69140), deep: UIColor(hex: 0xB96C20), tile: UIColor(hex: 0xFAE3BE), soft: UIColor(hex: 0xFDF5E8))
        case "compito":
            NotificationPalette(accent: UIColor(hex: 0x5B7FE0), deep: UIColor(hex: 0x3A5BBD), tile: UIColor(hex: 0xD6E2F7), soft: UIColor(hex: 0xEEF3FC))
        case "post":
            NotificationPalette(accent: UIColor(hex: 0x2EA083), deep: UIColor(hex: 0x1F7A64), tile: UIColor(hex: 0xCCE7DC), soft: UIColor(hex: 0xECF6F2))
        case "salute":
            NotificationPalette(accent: UIColor(hex: 0xD04766), deep: UIColor(hex: 0xA52746), tile: UIColor(hex: 0xF6D0DB), soft: UIColor(hex: 0xFCEDF1))
        default:
            .default
        }
    }
}

private extension UIColor {
    convenience init(hex: Int) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
