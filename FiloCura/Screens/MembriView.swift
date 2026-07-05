import SwiftUI
import UniformTypeIdentifiers

struct MembriView: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var invitePresented = false
    @State private var selectedMember: FamilyMember?
    @State private var showPersonProfile = false

    var body: some View {
        FiloScreen(
            title: "Membri",
            subtitle: store.currentArea.name,
            trailing: AnyView(HeaderIconButton(symbol: "person.badge.plus") { invitePresented = true }),
            showsAreaSwitcher: true
        ) {
            Button {
                showPersonProfile = true
            } label: {
                PersonSummaryCard(person: store.person, isHousehold: store.spaceProfile.isHousehold)
            }
            .buttonStyle(.plain)

            if store.members.count <= 1 {
                FirstUseTipCard(
                    title: store.spaceProfile.isHousehold ? "Aggiungi chi vive con te" : "Invita chi ti aiuta",
                    detail: store.spaceProfile.isHousehold ? "Aggiungi le persone di casa così compiti, spese e promemoria restano condivisi." : "Aggiungi familiari o assistenti così ognuno vede compiti, note e promemoria utili.",
                    symbol: "person.badge.plus",
                    tint: FCTheme.green,
                    actionTitle: "Invita membro",
                    action: {
                    invitePresented = true
                    }
                )
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: store.spaceProfile.membersSectionTitle)
                Text("\(store.currentArea.name) e accessibile solo alle persone invitate qui.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 14) {
                ForEach(store.members) { member in
                    MemberCard(member: member) {
                        selectedMember = member
                    }
                }
            }

            SectionTitle(title: "Permessi")
            PermissionsCard()

            SectionTitle(title: "Privacy")
            AppLockCard()

            if !store.spaceProfile.isHousehold {
                SectionTitle(title: "Per la visita")
                DoctorReportCard()
            }

            PrivacyDisclaimer()
        }
        .sheet(isPresented: $invitePresented) {
            InviteMemberSheet()
                .environmentObject(store)
        }
        .sheet(item: $selectedMember) { member in
            MemberContactSheet(member: member)
                .environmentObject(store)
        }
        .sheet(isPresented: $showPersonProfile) {
            PersonProfileSheet()
                .environmentObject(store)
        }
    }
}

private struct MemberCard: View {
    let member: FamilyMember
    let openMember: () -> Void

    var roleTint: Color {
        switch member.role {
        case .referente: FCTheme.teal
        case .familiare: FCTheme.blue
        case .badante: FCTheme.green
        }
    }

    var body: some View {
        Button(action: openMember) {
            HStack(spacing: 14) {
                AvatarView(name: member.name, seed: member.avatarSeed, size: 58)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(member.name)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                            .lineLimit(2)
                            .minimumScaleFactor(0.86)
                            .layoutPriority(1)
                        Spacer()
                        StatusChip(title: member.role.rawValue, tint: roleTint, symbol: member.role == .referente ? "key.fill" : "person.fill")
                    }
                    Text(member.relation)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FCTheme.tealDark)
                    DetailLine(symbol: "phone", text: member.phone)
                    DetailLine(symbol: "envelope", text: member.email)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText.opacity(0.65))
            }
            .padding(16)
            .fcCard()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Apri contatto \(member.name)")
    }
}

private struct MemberContactSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let member: FamilyMember
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var currentMember: FamilyMember {
        store.members.first(where: { $0.id == member.id }) ?? member
    }

    private var cleanPhoneForCall: String {
        currentMember.phone.filter { $0.isNumber || $0 == "+" }
    }

    private var whatsAppPhone: String {
        currentMember.phone.filter(\.isNumber)
    }

    private var subtitle: String {
        currentMember.relation == currentMember.role.rawValue ? currentMember.role.rawValue : "\(currentMember.relation) · \(currentMember.role.rawValue)"
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    VStack(spacing: 12) {
                        AvatarView(name: currentMember.name, seed: currentMember.avatarSeed, size: 76)
                        VStack(spacing: 4) {
                            Text(currentMember.name)
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                                .multilineTextAlignment(.center)
                            Text(subtitle)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(FCTheme.tealDark)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)

                    VStack(spacing: 10) {
                        MemberActionButton(
                            title: "Chiama",
                            detail: currentMember.phone,
                            symbol: "phone.fill",
                            tint: FCTheme.teal
                        ) {
                            openCall()
                        }

                        MemberActionButton(
                            title: "WhatsApp",
                            detail: "Scrivi a \(currentMember.name)",
                            symbol: "message.fill",
                            tint: FCTheme.green
                        ) {
                            openWhatsApp()
                        }

                        MemberActionButton(
                            title: "Email",
                            detail: currentMember.email,
                            symbol: "envelope.fill",
                            tint: FCTheme.blue
                        ) {
                            openEmail()
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Dettagli contatto")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.tealDark)
                        DetailLine(symbol: "phone", text: currentMember.phone)
                        DetailLine(symbol: "envelope", text: currentMember.email)
                        DetailLine(symbol: "bell.badge", text: currentMember.notificationsEnabled ? "Notifiche attive" : "Notifiche disattivate")
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fcCard(radius: 18)

                    HStack(spacing: 12) {
                        Button {
                            showEdit = true
                        } label: {
                            Label("Modifica", systemImage: "pencil")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.teal)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Capsule().fill(FCTheme.tealSoft))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Label("Elimina", systemImage: "trash")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.coral)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                        }
                        .buttonStyle(.plain)
                        .disabled(store.members.count <= 1)
                        .opacity(store.members.count <= 1 ? 0.45 : 1)
                    }
                    .padding(14)
                    .fcCard(radius: 18)

                    Text("WhatsApp si apre se disponibile sul telefono. In alternativa viene usato WhatsApp Web.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(20)
                .padding(.bottom, 28)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Contatto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            InviteMemberSheet(member: currentMember)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare \(currentMember.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina membro", role: .destructive) {
                store.deleteMember(currentMember)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Il membro verra rimosso dalla cerchia e dai promemoria farmaci.")
        }
        .presentationDetents([.height(560), .large])
        .presentationBackground(FCTheme.background)
    }

    private func openCall() {
        guard let url = URL(string: "tel://\(cleanPhoneForCall)") else { return }
        openURL(url)
    }

    private func openEmail() {
        guard let url = URL(string: "mailto:\(currentMember.email)") else { return }
        openURL(url)
    }

    private func openWhatsApp() {
        guard !whatsAppPhone.isEmpty else { return }
        let appURL = URL(string: "whatsapp://send?phone=\(whatsAppPhone)")
        let webURL = URL(string: "https://wa.me/\(whatsAppPhone)")

        if let appURL {
            openURL(appURL) { accepted in
                if !accepted, let webURL {
                    openURL(webURL)
                }
            }
        } else if let webURL {
            openURL(webURL)
        }
    }
}

private struct PersonProfileSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var ageText = ""
    @State private var relationName = ""
    @State private var city = ""
    @State private var summary = ""
    @State private var fiscalCode = ""
    @State private var identityDocumentNumber = ""
    @State private var disabilityInfo = ""
    @State private var parkingPermitInfo = ""
    @State private var documentKind: PersonDocumentKind = .identity
    @State private var showScanner = false
    @State private var showCamera = false
    @State private var showPDFImporter = false
    @State private var selectedPersonDocument: PersonDocument?
    @State private var draftDocumentName = ""
    @State private var draftDocumentDetail = ""
    @State private var draftSourceKind: DoctorDocumentKind = .photo
    @State private var draftFileURL: URL?
    @State private var draftImageData: Data?
    @State private var draftTags: Set<DocumentTag> = []
    @State private var draftHasExpiry = false
    @State private var draftExpiryDate = Date()
    @State private var hasDraftDocument = false
    @State private var documentFeedbackMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    InviteFormSection(title: "Informazioni base") {
                        InviteTextField(title: "Nome", placeholder: store.spaceProfile.isHousehold ? "Es. Famiglia Rossi" : "Nome assistito", symbol: "person", text: $name)
                        if store.spaceProfile.showsCareProfileFields {
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            InviteTextField(title: "Età", placeholder: "82", symbol: "calendar", text: $ageText)
                                .keyboardType(.numberPad)
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            InviteTextField(title: "Relazione", placeholder: "La mamma", symbol: "heart.text.square", text: $relationName)
                        }
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        InviteTextField(title: "Città", placeholder: "Milano", symbol: "mappin.and.ellipse", text: $city)
                    }

                    InviteFormSection(title: "Dati personali") {
                        InviteTextField(title: "Codice fiscale", placeholder: "RSSMRA...", symbol: "number", text: $fiscalCode)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        InviteTextField(title: "Documento identità", placeholder: "Numero carta/documento", symbol: "person.text.rectangle", text: $identityDocumentNumber)
                    }

                    if store.spaceProfile.showsCareProfileFields {
                        InviteFormSection(title: "Permessi e fragilità") {
                            ProfileTextArea(title: "Note salute/fragilità", placeholder: "Indicazioni utili per famiglia e assistenti", symbol: "cross.case", text: $summary)
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            ProfileTextArea(title: "Invalidita", placeholder: "Percentuale, scadenze, note", symbol: "figure.roll", text: $disabilityInfo)
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            ProfileTextArea(title: "Contrassegno parcheggio", placeholder: "Numero, scadenza, auto autorizzate", symbol: "parkingsign.circle", text: $parkingPermitInfo)
                        }
                    } else {
                        InviteFormSection(title: "Note") {
                            ProfileTextArea(title: "Note utili", placeholder: "Indicazioni utili per casa e famiglia", symbol: "note.text", text: $summary)
                        }
                    }

                    InviteFormSection(title: "Documenti personali") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Tipo documento")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(FCTheme.mutedText)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(PersonDocumentKind.allCases) { kind in
                                        CategoryChip(title: kind.rawValue, symbol: kind.symbol, isSelected: documentKind == kind, tint: kind.tint) {
                                            documentKind = kind
                                        }
                                    }
                                }
                            }
                        }

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        VStack(spacing: 10) {
                            ProfileDocumentAction(title: "Scansiona documento", detail: "Usa scanner documenti quando disponibile", symbol: "doc.viewfinder", tint: FCTheme.teal) {
                                showScanner = true
                            }
                            ProfileDocumentAction(title: "Scatta foto", detail: "Foto rapida del documento", symbol: "camera.fill", tint: FCTheme.green) {
                                showCamera = true
                            }
                            ProfileDocumentAction(title: "Carica PDF", detail: "Importa file già salvato", symbol: "doc.fill", tint: FCTheme.coral) {
                                showPDFImporter = true
                            }
                        }

                        if let documentFeedbackMessage {
                            StatusChip(title: documentFeedbackMessage, tint: FCTheme.amber, symbol: "info.circle")
                        }

                        if hasDraftDocument {
                            Divider().overlay(FCTheme.border.opacity(0.45))

                            VStack(alignment: .leading, spacing: 13) {
                                HStack {
                                    StatusChip(title: "Documento da salvare", tint: FCTheme.green, symbol: "checkmark.circle")
                                    Spacer()
                                    Button {
                                        clearDraftDocument()
                                    } label: {
                                        Label("Annulla", systemImage: "xmark")
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(FCTheme.coral)
                                }

                                InviteTextField(title: "Nome documento", placeholder: "Es. Carta identità fronte", symbol: "doc.text", text: $draftDocumentName)
                                Divider().overlay(FCTheme.border.opacity(0.45))
                                ProfileTextArea(title: "Dettaglio", placeholder: "Numero, scadenza o note utili", symbol: "note.text", text: $draftDocumentDetail)
                                ProfileDocumentTagEditor(selectedTags: $draftTags)

                                Toggle("Ha una scadenza", isOn: $draftHasExpiry)
                                    .font(.system(size: 15, weight: .semibold))
                                    .tint(FCTheme.teal)
                                if draftHasExpiry {
                                    DatePicker("Scade il", selection: $draftExpiryDate, displayedComponents: [.date])
                                        .font(.system(size: 15, weight: .semibold))
                                        .environment(\.locale, Locale(identifier: "it_IT"))
                                    Text("Riceverai un promemoria 30 e 7 giorni prima della scadenza.")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(FCTheme.mutedText)
                                }

                                FiloDocumentPreviewCard(
                                    name: draftDocumentName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? documentKind.rawValue : draftDocumentName,
                                    detail: draftDocumentDetail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Controlla nome e dettaglio prima di salvare." : draftDocumentDetail,
                                    fileURL: draftFileURL,
                                    imageData: draftImageData,
                                    tint: documentKind.tint
                                )

                                Button {
                                    saveDraftDocument()
                                } label: {
                                    Label("Salva documento", systemImage: "checkmark")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(Capsule().fill(FCTheme.teal))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.background))
                        }

                        if !store.personDocuments.isEmpty {
                            Divider().overlay(FCTheme.border.opacity(0.45))
                            VStack(spacing: 9) {
                                ForEach(store.personDocuments) { document in
                                    Button {
                                        selectedPersonDocument = document
                                    } label: {
                                        PersonDocumentRow(document: document)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 28)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Profilo assistito")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        saveProfile()
                        saveDraftDocumentIfNeeded()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear(perform: loadProfile)
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
        .sheet(isPresented: $showScanner) {
            scannerSheet
        }
        .fullScreenCover(isPresented: $showCamera) {
            FiloCameraCaptureView { image in
                let fileName = "\(documentKind.rawValue).jpg"
                let detail = "\(Int(image.size.width)) x \(Int(image.size.height)) px"
                let saved = FiloDocumentStorage.saveImage(image, preferredName: fileName)
                guard let fileURL = saved.fileURL else {
                    documentFeedbackMessage = "Foto troppo grande o non salvata."
                    showCamera = false
                    return
                }
                prepareDraftDocument(name: fileName, detail: detail, sourceKind: .photo, fileURL: fileURL, imageData: saved.imageData)
                showCamera = false
            } onCancel: {
                showCamera = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            guard let fileURL = FiloDocumentStorage.copyImportedFile(url, preferredName: url.lastPathComponent) else {
                documentFeedbackMessage = "PDF troppo grande o non salvato."
                return
            }
            let detail = "PDF importato da File"
            prepareDraftDocument(name: url.lastPathComponent, detail: detail, sourceKind: .pdf, fileURL: fileURL)
        }
        .sheet(item: $selectedPersonDocument) { document in
            PersonDocumentDetailSheet(document: document)
        }
    }

    @ViewBuilder
    private var scannerSheet: some View {
        #if canImport(VisionKit)
        if FiloCameraTools.isDocumentScannerAvailable {
            FiloDocumentScannerView { scan in
                guard let fileURL = scan.fileURL else {
                    documentFeedbackMessage = "Scansione non salvata."
                    showScanner = false
                    return
                }
                let fileName = "\(documentKind.rawValue).pdf"
                let detail = scan.pageCount == 1 ? "1 pagina scansionata" : "\(scan.pageCount) pagine scansionate"
                prepareDraftDocument(name: fileName, detail: detail, sourceKind: .scan, fileURL: fileURL)
                showScanner = false
            } onCancel: {
                showScanner = false
            }
            .ignoresSafeArea()
        } else {
            FiloScannerUnavailableSheet {
                documentFeedbackMessage = "Scanner non disponibile su questo dispositivo."
                showScanner = false
            } onCancel: {
                showScanner = false
            }
        }
        #else
        FiloScannerUnavailableSheet {
            documentFeedbackMessage = "Scanner non disponibile su questo dispositivo."
            showScanner = false
        } onCancel: {
            showScanner = false
        }
        #endif
    }

    private func prepareDraftDocument(name: String, detail: String, sourceKind: DoctorDocumentKind, fileURL: URL? = nil, imageData: Data? = nil) {
        draftDocumentName = name
        draftDocumentDetail = detail
        draftSourceKind = sourceKind
        draftFileURL = fileURL
        draftImageData = imageData
        draftTags = Set(documentTags(name: name, detail: detail, sourceKind: sourceKind))
        hasDraftDocument = true
        documentFeedbackMessage = nil
    }

    private func saveDraftDocument() {
        saveDraftDocumentIfNeeded()
        clearDraftDocument()
    }

    private func saveDraftDocumentIfNeeded() {
        guard hasDraftDocument else { return }
        let tags = draftTags.isEmpty ? documentTags(name: draftDocumentName, detail: draftDocumentDetail, sourceKind: draftSourceKind) : DocumentTag.ordered(from: draftTags)
        store.addPersonDocument(
            name: draftDocumentName,
            detail: draftDocumentDetail,
            kind: documentKind,
            sourceKind: draftSourceKind,
            fileURL: draftFileURL,
            imageData: draftImageData,
            tags: tags,
            expiryDate: draftHasExpiry ? draftExpiryDate : nil
        )
    }

    private func clearDraftDocument() {
        draftDocumentName = ""
        draftDocumentDetail = ""
        draftSourceKind = .photo
        draftFileURL = nil
        draftImageData = nil
        draftTags = []
        draftHasExpiry = false
        draftExpiryDate = Date()
        hasDraftDocument = false
        documentFeedbackMessage = nil
    }

    private func documentTags(name: String, detail: String, sourceKind: DoctorDocumentKind) -> [DocumentTag] {
        DocumentTag.suggested(for: "\(name) \(detail) \(documentKind.rawValue)", kind: sourceKind)
    }

    private func loadProfile() {
        name = store.person.name
        ageText = "\(store.person.age)"
        relationName = store.person.relationName
        city = store.person.city
        summary = store.person.summary
        fiscalCode = store.person.fiscalCode
        identityDocumentNumber = store.person.identityDocumentNumber
        disabilityInfo = store.person.disabilityInfo
        parkingPermitInfo = store.person.parkingPermitInfo
    }

    private func saveProfile() {
        store.updatePerson(
            name: name,
            ageText: ageText,
            relationName: relationName,
            city: city,
            summary: summary,
            fiscalCode: fiscalCode,
            identityDocumentNumber: identityDocumentNumber,
            disabilityInfo: disabilityInfo,
            parkingPermitInfo: parkingPermitInfo
        )
    }
}

private struct ProfileTextArea: View {
    let title: String
    let placeholder: String
    let symbol: String
    @Binding var text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 24, height: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                TextField(placeholder, text: $text, axis: .vertical)
                    .font(.system(size: 16, weight: .semibold))
                    .fcInputText()
                    .lineLimit(3...6)
            }
        }
    }
}

private struct ProfileDocumentAction: View {
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                FCIconBubble(symbol: symbol, tint: tint, softTint: tint.opacity(0.13), size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(detail)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tint)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.background))
        }
        .buttonStyle(.plain)
    }
}

private struct ProfileDocumentTagEditor: View {
    @Binding var selectedTags: Set<DocumentTag>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Tag", systemImage: "tag")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                Spacer()
                if selectedTags.isEmpty {
                    Text("Automatici")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(FCTheme.teal)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(DocumentTag.allCases) { tag in
                        Button {
                            if selectedTags.contains(tag) {
                                selectedTags.remove(tag)
                            } else {
                                selectedTags.insert(tag)
                            }
                        } label: {
                            ProfileDocumentTagChip(tag: tag, isSelected: selectedTags.contains(tag), compact: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct ProfileDocumentTagList: View {
    let tags: [DocumentTag]

    var body: some View {
        if !tags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(tags) { tag in
                        ProfileDocumentTagChip(tag: tag, isSelected: true, compact: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct ProfileDocumentTagChip: View {
    let tag: DocumentTag
    let isSelected: Bool
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 4 : 6) {
            Image(systemName: tag.profileSymbol)
                .font(.system(size: compact ? 11 : 13, weight: .bold))
            Text(tag.rawValue)
                .font(.system(size: compact ? 11 : 13, weight: .bold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(isSelected ? tag.profileTint : FCTheme.mutedText)
        .padding(.horizontal, compact ? 8 : 11)
        .padding(.vertical, compact ? 5 : 8)
        .background(Capsule().fill(isSelected ? tag.profileTint.opacity(0.14) : FCTheme.surface))
        .overlay(Capsule().stroke(isSelected ? tag.profileTint.opacity(0.28) : FCTheme.border.opacity(0.55), lineWidth: 1))
    }
}

private struct PersonDocumentRow: View {
    let document: PersonDocument

    var body: some View {
        HStack(spacing: 11) {
            FCIconBubble(symbol: document.kind.symbol, tint: document.kind.tint, softTint: document.kind.tint.opacity(0.13), size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(document.name)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(document.detail)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .lineLimit(1)
                if let expiryDate = document.expiryDate {
                    Text(expiryBadgeText(for: expiryDate))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(expiryColor(for: expiryDate))
                }
            }
            Spacer()
            Image(systemName: document.sourceKind.symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(document.sourceKind.tint)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.background))
    }

    private func expiryBadgeText(for date: Date) -> String {
        date < Calendar.current.startOfDay(for: Date())
            ? "Scaduto il \(FiloDateText.dateString(from: date))"
            : "Scade: \(FiloDateText.dateString(from: date))"
    }

    private func expiryColor(for date: Date) -> Color {
        let daysLeft = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: date).day ?? 0
        if daysLeft < 0 { return FCTheme.coral }
        return daysLeft <= 30 ? FCTheme.amber : FCTheme.mutedText
    }
}

private struct PersonDocumentDetailSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let document: PersonDocument
    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var currentDocument: PersonDocument {
        store.personDocuments.first { $0.id == document.id } ?? document
    }

    private var resolvedTags: [DocumentTag] {
        currentDocument.tags.isEmpty ? DocumentTag.suggested(for: "\(currentDocument.name) \(currentDocument.detail) \(currentDocument.kind.rawValue)", kind: currentDocument.sourceKind) : currentDocument.tags
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        FCIconBubble(symbol: currentDocument.kind.symbol, tint: currentDocument.kind.tint, softTint: currentDocument.kind.tint.opacity(0.13), size: 58)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(currentDocument.name)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(currentDocument.kind.rawValue)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(currentDocument.kind.tint)
                        }
                    }

                    DetailLine(symbol: currentDocument.sourceKind.symbol, text: currentDocument.detail)
                    ProfileDocumentTagList(tags: resolvedTags)

                    FiloDocumentPreviewCard(
                        name: currentDocument.name,
                        detail: currentDocument.detail,
                        fileURL: currentDocument.fileURL,
                        imageData: currentDocument.imageData,
                        tint: currentDocument.kind.tint
                    )

                    HStack(spacing: 12) {
                        Button {
                            showEdit = true
                        } label: {
                            Label("Modifica", systemImage: "pencil")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Capsule().fill(FCTheme.teal))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Label("Elimina", systemImage: "trash")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.coral)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Capsule().fill(FCTheme.coralSoft.opacity(0.58)))
                                .overlay(Capsule().stroke(FCTheme.coral.opacity(0.24), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Documento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Elimina documento")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            PersonDocumentEditorSheet(document: currentDocument)
                .environmentObject(store)
        }
        .confirmationDialog("Eliminare \(currentDocument.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Elimina documento", role: .destructive) {
                store.deletePersonDocument(currentDocument)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Il documento verra rimosso dal profilo assistito.")
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }
}

private struct PersonDocumentEditorSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let document: PersonDocument
    @State private var name: String
    @State private var detail: String
    @State private var kind: PersonDocumentKind
    @State private var selectedTags: Set<DocumentTag>

    init(document: PersonDocument) {
        self.document = document
        _name = State(initialValue: document.name)
        _detail = State(initialValue: document.detail)
        _kind = State(initialValue: document.kind)
        _selectedTags = State(initialValue: Set(document.tags.isEmpty ? DocumentTag.suggested(for: "\(document.name) \(document.detail) \(document.kind.rawValue)", kind: document.sourceKind) : document.tags))
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    InviteFormSection(title: "Documento") {
                        InviteTextField(title: "Nome", placeholder: "Nome documento", symbol: "doc.text", text: $name)
                        Divider().overlay(FCTheme.border.opacity(0.45))
                        ProfileTextArea(title: "Dettaglio", placeholder: "Numero, scadenza o note", symbol: "note.text", text: $detail)
                    }

                    InviteFormSection(title: "Tipo") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(PersonDocumentKind.allCases) { option in
                                    CategoryChip(title: option.rawValue, symbol: option.symbol, isSelected: kind == option, tint: option.tint) {
                                        kind = option
                                    }
                                }
                            }
                        }
                    }

                    InviteFormSection(title: "Tag") {
                        ProfileDocumentTagEditor(selectedTags: $selectedTags)
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .fcKeyboardDismissal()
            .fcDismissKeyboardOnTap()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Modifica documento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        let tags = selectedTags.isEmpty ? DocumentTag.suggested(for: "\(name) \(detail) \(kind.rawValue)", kind: document.sourceKind) : DocumentTag.ordered(from: selectedTags)
                        store.updatePersonDocument(documentID: document.id, name: name, detail: detail, kind: kind, tags: tags)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(FCTheme.background)
    }
}

private extension PersonDocumentKind {
    var tint: Color {
        switch self {
        case .identity: FCTheme.teal
        case .fiscalCode: FCTheme.blue
        case .disability: FCTheme.coral
        case .parkingPermit: FCTheme.amber
        case .other: FCTheme.green
        }
    }
}

private extension DocumentTag {
    var profileSymbol: String {
        switch self {
        case .ricetta: "pills"
        case .esame: "doc.text.magnifyingglass"
        case .farmacia: "cross.case"
        case .documento: "doc.text"
        case .importante: "exclamationmark.circle"
        case .daRinnovare: "calendar.badge.clock"
        }
    }

    var profileTint: Color {
        switch self {
        case .ricetta: FCTheme.coral
        case .esame: FCTheme.amber
        case .farmacia: FCTheme.green
        case .documento: FCTheme.teal
        case .importante: FCTheme.coral
        case .daRinnovare: FCTheme.blue
        }
    }
}

private struct MemberActionButton: View {
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                FCIconBubble(symbol: symbol, tint: tint, softTint: tint.opacity(0.13), size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text(detail)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(tint)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct PermissionsCard: View {
    private let rows = [
        ("Referente", "Gestisce inviti, fascicolo, spese e impostazioni", "key.fill", FCTheme.teal),
        ("Familiare", "Vede tutto, aggiunge note, compiti e spese", "person.2.fill", FCTheme.blue),
        ("Assistente", "Aggiorna bacheca, farmaci e turni assegnati", "heart.text.square.fill", FCTheme.green)
    ]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows, id: \.0) { row in
                HStack(alignment: .top, spacing: 12) {
                    FCIconBubble(symbol: row.2, tint: row.3, softTint: row.3.opacity(0.13), size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.0)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text(row.1)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
                .padding(.vertical, 13)
                if row.0 != rows.last?.0 {
                    Divider().overlay(FCTheme.border.opacity(0.45))
                }
            }
        }
        .padding(.horizontal, 16)
        .fcCard()
    }
}

private struct DoctorReportCard: View {
    @EnvironmentObject private var store: FiloCuraStore
    @State private var exportItem: FiloExportItem?

    var body: some View {
        Button {
            exportReport()
        } label: {
            HStack(spacing: 12) {
                FCIconBubble(symbol: "doc.text.fill", tint: FCTheme.blue, softTint: FCTheme.blueSoft, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prepara PDF per il medico")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Terapie, aderenza, misure e ultime visite in una pagina.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                }
                Spacer()
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(FCTheme.blue)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fcCard()
        .sheet(item: $exportItem) { item in
            FiloShareSheet(items: [item.url])
        }
    }

    private func exportReport() {
        guard let url = FiloExport.doctorReportPDF(
            person: store.person,
            medications: store.medications,
            adherence: store.doseAdherence(),
            measurements: store.measurements,
            visits: store.visits,
            doctorName: { store.doctorName(for: $0) }
        ) else { return }
        exportItem = FiloExportItem(url: url)
    }
}

private struct AppLockCard: View {
    @EnvironmentObject private var appLock: FiloAppLock
    @State private var isEnabled = false
    @State private var showUnavailableAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: toggleBinding) {
                HStack(spacing: 12) {
                    FCIconBubble(symbol: "faceid", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blocca con Face ID")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text("Richiede Face ID o codice all'apertura dell'app.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }
                }
            }
            .tint(FCTheme.teal)
        }
        .padding(16)
        .fcCard()
        .onAppear {
            isEnabled = appLock.isEnabled
        }
        .alert("Face ID non disponibile", isPresented: $showUnavailableAlert) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text("Configura Face ID o un codice di sblocco nelle impostazioni del dispositivo per attivare il blocco.")
        }
    }

    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { isEnabled },
            set: { newValue in
                appLock.setEnabled(newValue) { success in
                    isEnabled = success ? newValue : appLock.isEnabled
                    if !success && newValue {
                        showUnavailableAlert = !FiloAppLock.isAuthenticationAvailable
                    }
                }
            }
        )
    }
}

private struct InviteMemberSheet: View {
    @EnvironmentObject private var store: FiloCuraStore
    @Environment(\.dismiss) private var dismiss
    let member: FamilyMember?
    @State private var name = ""
    @State private var relation = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var role: MemberRole = .familiare
    @State private var areaAccessRole: CareAreaAccessRole = .canManage

    init(member: FamilyMember? = nil) {
        self.member = member
        _name = State(initialValue: member?.name ?? "")
        _relation = State(initialValue: member?.relation ?? "")
        _phone = State(initialValue: member?.phone ?? "")
        _email = State(initialValue: member?.email ?? "")
        _role = State(initialValue: member?.role ?? .familiare)
    }

    private var canCreateContact: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasContact = !phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasName && hasContact
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    InviteFormSection(title: "Dati membro") {
                        InviteTextField(
                            title: "Nome e cognome",
                            placeholder: "Es. Giulia Rossi",
                            symbol: "person",
                            text: $name
                        )
                        .textContentType(.name)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        InviteTextField(
                            title: "Relazione con \(store.person.name)",
                            placeholder: "Figlia, fratello, assistente...",
                            symbol: "heart.text.square",
                            text: $relation
                        )
                    }

                    InviteFormSection(title: "Contatto") {
                        InviteTextField(
                            title: "Telefono",
                            placeholder: "+39 333 456 7788",
                            symbol: "phone",
                            text: $phone
                        )
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        InviteTextField(
                            title: "Email",
                            placeholder: "nome@example.it",
                            symbol: "envelope",
                            text: $email
                        )
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    }

                    InviteFormSection(title: "Accesso a \(store.currentArea.name)") {
                        Picker("Ruolo nella cerchia", selection: $role) {
                            ForEach(MemberRole.allCases, id: \.self) { role in
                                Text(role.rawValue).tag(role)
                            }
                        }
                        .tint(FCTheme.teal)

                        Divider().overlay(FCTheme.border.opacity(0.45))

                        Picker("Permesso", selection: $areaAccessRole) {
                            ForEach(CareAreaAccessRole.allCases) { accessRole in
                                Text(accessRole.rawValue).tag(accessRole)
                            }
                        }
                        .tint(FCTheme.teal)
                    }

                    InviteFormSection {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "lock.shield")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(FCTheme.teal)
                            Text(member == nil ? "Il contatto viene creato subito nella cerchia. L'accesso resta privato e su invito." : "Aggiorna i dati del contatto senza cambiare lo storico condiviso.")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 28)
            }
            .fcKeyboardDismissal()
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle(member == nil ? "Invita membro" : "Modifica membro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(member == nil ? "Crea" : "Salva") {
                        if let member {
                            store.updateMember(memberID: member.id, name: name, relation: relation, role: role, phone: phone, email: email)
                            store.updateAreaAccess(memberID: member.id, accessRole: areaAccessRole)
                        } else {
                            store.addMember(name: name, relation: relation, role: role, phone: phone, email: email, areaAccessRole: areaAccessRole)
                        }
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!canCreateContact)
                }
            }
        }
        .presentationDetents([.height(620), .large])
        .presentationBackground(FCTheme.background)
        .toolbarBackground(FCTheme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear {
            if let member {
                areaAccessRole = store.areaAccessRole(for: member.id)
            }
        }
    }
}

private struct InviteFormSection<Content: View>: View {
    var title: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.mutedText)
            }
            content
                .font(.system(size: 16, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FCTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FCTheme.border.opacity(0.45), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.035), radius: 12, x: 0, y: 6)
    }
}

private struct InviteTextField: View {
    let title: String
    let placeholder: String
    let symbol: String
    @Binding var text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(FCTheme.teal)
                .frame(width: 24, height: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(FCTheme.mutedText)
                TextField(placeholder, text: $text)
                    .font(.system(size: 17, weight: .semibold))
                    .fcInputText()
                    .lineLimit(1)
            }
        }
    }
}
