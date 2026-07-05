import SwiftUI
import QuickLook

#if canImport(UIKit)
import UIKit
#endif

#if canImport(VisionKit)
import VisionKit
#endif

enum FiloCameraTools {
    static var isCameraAvailable: Bool {
        #if canImport(UIKit)
        UIImagePickerController.isSourceTypeAvailable(.camera)
        #else
        false
        #endif
    }

    static var isDocumentScannerAvailable: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        #if canImport(VisionKit)
        VNDocumentCameraViewController.isSupported
        #else
        false
        #endif
        #endif
    }
}

struct FiloScannedDocument {
    let pageCount: Int
    let fileURL: URL?
}

enum FiloDocumentStorage {
    private static let maxImportedFileBytes = 25 * 1024 * 1024
    private static let maxStoredImageBytes = 8 * 1024 * 1024

    static func storedFileURL(named fileName: String) -> URL? {
        let trimmed = fileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let url = URL(string: trimmed),
           url.isFileURL,
           isManagedUploadURL(url),
           FileManager.default.fileExists(atPath: url.path) {
            return url
        }

        guard let directory = uploadsDirectory() else { return nil }
        let directURL = directory.appendingPathComponent(trimmed).standardizedFileURL
        if isManagedUploadURL(directURL), FileManager.default.fileExists(atPath: directURL.path) {
            return directURL
        }

        let sanitizedURL = directory.appendingPathComponent(sanitizedFileName(trimmed, fallback: "documento.pdf"))
        return FileManager.default.fileExists(atPath: sanitizedURL.path) ? sanitizedURL : nil
    }

    static func storedImageData(named fileName: String) -> Data? {
        guard let fileURL = storedFileURL(named: fileName), isImageFile(fileURL) else { return nil }
        return try? Data(contentsOf: fileURL)
    }

    /// Carica i byte di un'immagine gestita a partire dal suo URL.
    /// Serve alle anteprime: dopo la migrazione i modelli hanno solo il
    /// riferimento al file, non più i byte embedded.
    static func imageData(at fileURL: URL?) -> Data? {
        guard let fileURL,
              isManagedUploadURL(fileURL.standardizedFileURL),
              isImageFile(fileURL) else { return nil }
        return try? Data(contentsOf: fileURL)
    }

    static func copyImportedFile(_ sourceURL: URL, preferredName: String? = nil) -> URL? {
        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        guard let directory = uploadsDirectory() else { return nil }
        if let sourceSize = fileSize(at: sourceURL), sourceSize > maxImportedFileBytes {
            return nil
        }
        let fileName = sanitizedFileName(preferredName?.isEmpty == false ? preferredName! : sourceURL.lastPathComponent, fallback: "documento.pdf")
        let destination = uniqueURL(in: directory, fileName: fileName)

        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            try FileManager.default.applyFiloCompleteProtection(to: destination)
            return destination
        } catch {
            if let data = try? Data(contentsOf: sourceURL),
               data.count <= maxImportedFileBytes,
               (try? data.write(to: destination, options: .filoProtectedWrite)) != nil {
                try? FileManager.default.applyFiloCompleteProtection(to: destination)
                return destination
            }
            return nil
        }
    }

    static func saveImageData(_ data: Data, preferredName: String) -> URL? {
        guard data.count <= maxStoredImageBytes else { return nil }
        guard let directory = uploadsDirectory() else { return nil }
        let destination = uniqueURL(in: directory, fileName: sanitizedFileName(preferredName, fallback: "foto-documento.jpg"))
        do {
            try data.write(to: destination, options: .filoProtectedWrite)
            try FileManager.default.applyFiloCompleteProtection(to: destination)
            return destination
        } catch {
            return nil
        }
    }

    #if canImport(UIKit)
    static func saveImage(_ image: UIImage, preferredName: String) -> (fileURL: URL?, imageData: Data?) {
        guard let data = compressedJPEGData(for: image) else { return (nil, nil) }
        return (saveImageData(data, preferredName: preferredName), data)
    }
    #endif

    #if canImport(UIKit) && canImport(VisionKit)
    static func saveScannedPDF(_ scan: VNDocumentCameraScan, preferredName: String) -> URL? {
        guard scan.pageCount > 0 else { return nil }
        let pageBounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let data = UIGraphicsPDFRenderer(bounds: pageBounds).pdfData { context in
            for index in 0..<scan.pageCount {
                context.beginPage()
                let image = scan.imageOfPage(at: index)
                image.draw(in: fittedRect(for: image.size, in: pageBounds))
            }
        }

        guard data.count <= maxImportedFileBytes else { return nil }
        guard let directory = uploadsDirectory() else { return nil }
        let destination = uniqueURL(in: directory, fileName: sanitizedFileName(preferredName, fallback: "scansione.pdf"))
        do {
            try data.write(to: destination, options: .filoProtectedWrite)
            try FileManager.default.applyFiloCompleteProtection(to: destination)
            return destination
        } catch {
            return nil
        }
    }

    private static func fittedRect(for imageSize: CGSize, in bounds: CGRect) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return bounds }
        let scale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: bounds.midX - size.width / 2,
            y: bounds.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
    }
    #endif

    private static func uploadsDirectory() -> URL? {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let directory = documents.appendingPathComponent("FiloCuraUploads", isDirectory: true)
        do {
            try FileManager.default.createProtectedDirectory(at: directory)
            return directory
        } catch {
            return nil
        }
    }

    static func deleteStoredFile(named fileName: String) {
        guard let fileURL = storedFileURL(named: fileName) else { return }
        deleteStoredFile(at: fileURL)
    }

    static func deleteStoredFile(at fileURL: URL) {
        let url = fileURL.standardizedFileURL
        guard isManagedUploadURL(url), FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private static func uniqueURL(in directory: URL, fileName: String) -> URL {
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        var candidate = directory.appendingPathComponent(fileName)
        var counter = 1

        while FileManager.default.fileExists(atPath: candidate.path) {
            let numberedName = ext.isEmpty ? "\(base)-\(counter)" : "\(base)-\(counter).\(ext)"
            candidate = directory.appendingPathComponent(numberedName)
            counter += 1
        }

        return candidate
    }

    private static func sanitizedFileName(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = trimmed.isEmpty ? fallback : trimmed
        let illegal = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = source
            .components(separatedBy: illegal)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? fallback : cleaned
    }

    private static func isImageFile(_ url: URL) -> Bool {
        ["jpg", "jpeg", "png", "heic", "heif"].contains(url.pathExtension.lowercased())
    }

    private static func isManagedUploadURL(_ url: URL) -> Bool {
        guard let directory = uploadsDirectory()?.standardizedFileURL else { return false }
        return url.standardizedFileURL.path.hasPrefix(directory.path + "/")
    }

    private static func fileSize(at url: URL) -> Int? {
        try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
    }

    #if canImport(UIKit)
    private static func compressedJPEGData(for image: UIImage) -> Data? {
        for quality in stride(from: 0.86, through: 0.42, by: -0.14) {
            guard let data = image.jpegData(compressionQuality: quality) else { continue }
            if data.count <= maxStoredImageBytes {
                return data
            }
        }
        return nil
    }
    #endif
}

struct FiloDocumentPreviewCard: View {
    let name: String
    let detail: String
    let fileURL: URL?
    let imageData: Data?
    let tint: Color
    @State private var showPreview = false
    @State private var loadedImageData: Data?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Anteprima", systemImage: "eye")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(FCTheme.text)
                Spacer()
                StatusChip(title: hasPreview ? "Apribile" : "Solo scheda", tint: hasPreview ? FCTheme.green : FCTheme.mutedText, symbol: hasPreview ? "checkmark.circle" : "info.circle")
            }

            if let image {
                Button {
                    showPreview = true
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(FCTheme.background)
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .padding(6)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(FCTheme.border.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(.plain)
            } else if hasPreview {
                Button {
                    showPreview = true
                } label: {
                    HStack(spacing: 12) {
                        FCIconBubble(symbol: "doc.richtext.fill", tint: tint, softTint: tint.opacity(0.13), size: 48)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(name)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(FCTheme.text)
                                .lineLimit(1)
                            Text(detail)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(FCTheme.mutedText)
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(tint)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FCTheme.surface))
                }
                .buttonStyle(.plain)
            } else {
                Text("Questo elemento e stato creato prima del salvataggio dei file reali, quindi contiene solo nome e note.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FCTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .fcCard()
        .onAppear {
            if imageData == nil, loadedImageData == nil {
                loadedImageData = FiloDocumentStorage.imageData(at: fileURL)
            }
        }
        .sheet(isPresented: $showPreview) {
            FiloDocumentPreviewSheet(name: name, fileURL: fileURL, imageData: imageData ?? loadedImageData)
        }
    }

    private var hasPreview: Bool {
        image != nil || fileURL != nil
    }

    #if canImport(UIKit)
    private var image: UIImage? {
        if let imageData {
            return UIImage(data: imageData)
        }
        // Dopo la migrazione i byte vivono solo su file: caricali una volta.
        if let loadedImageData {
            return UIImage(data: loadedImageData)
        }
        return nil
    }
    #else
    private var image: Never? { nil }
    #endif
}

private struct FiloDocumentPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let name: String
    let fileURL: URL?
    let imageData: Data?

    var body: some View {
        NavigationStack {
            Group {
                #if canImport(UIKit)
                if let imageData, let image = UIImage(data: imageData) {
                    FiloFittedImagePreview(image: image)
                        .background(FCTheme.background.ignoresSafeArea())
                        .ignoresSafeArea(edges: .bottom)
                } else if let fileURL {
                    FiloQuickLookPreview(url: fileURL)
                        .ignoresSafeArea(edges: .bottom)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        FCIconBubble(symbol: "doc.text.magnifyingglass", tint: FCTheme.mutedText, softTint: FCTheme.surface, size: 56)
                        Text("Anteprima non disponibile")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(FCTheme.text)
                        Text("Il file reale non e collegato a questa scheda.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(FCTheme.mutedText)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(20)
                    .background(FCTheme.background.ignoresSafeArea())
                }
                #else
                EmptyView()
                #endif
            }
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}

#if canImport(UIKit)
private struct FiloFittedImagePreview: View {
    let image: UIImage
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let containerSize = proxy.size
            let imageSize = fittedImageSize(in: containerSize)

            ZStack {
                FCTheme.background.ignoresSafeArea()
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageSize.width, height: imageSize.height)
                    .scaleEffect(scale)
                    .offset(offset)
            }
            .frame(width: containerSize.width, height: containerSize.height)
            .clipped()
            .contentShape(Rectangle())
            .gesture(dragGesture(in: containerSize))
            .simultaneousGesture(zoomGesture(in: containerSize))
            .onTapGesture(count: 2) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                    if scale > 1.01 {
                        resetZoom()
                    } else {
                        scale = 2
                        lastScale = 2
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            }
            .onChange(of: containerSize) { _, newSize in
                offset = clamped(offset, in: newSize, scale: scale)
                lastOffset = offset
            }
        }
    }

    private func zoomGesture(in containerSize: CGSize) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let nextScale = min(max(lastScale * value, 1), 5)
                scale = nextScale
                offset = clamped(offset, in: containerSize, scale: nextScale)
            }
            .onEnded { _ in
                scale = min(max(scale, 1), 5)
                if scale <= 1.01 {
                    resetZoom()
                } else {
                    offset = clamped(offset, in: containerSize, scale: scale)
                    lastScale = scale
                    lastOffset = offset
                }
            }
    }

    private func dragGesture(in containerSize: CGSize) -> some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1.01 else { return }
                let proposed = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
                offset = clamped(proposed, in: containerSize, scale: scale)
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }

    private func fittedImageSize(in containerSize: CGSize) -> CGSize {
        guard image.size.width > 0, image.size.height > 0, containerSize.width > 0, containerSize.height > 0 else {
            return containerSize
        }

        let widthScale = containerSize.width / image.size.width
        let heightScale = containerSize.height / image.size.height
        let fitScale = min(widthScale, heightScale)
        return CGSize(width: image.size.width * fitScale, height: image.size.height * fitScale)
    }

    private func clamped(_ proposed: CGSize, in containerSize: CGSize, scale: CGFloat) -> CGSize {
        guard scale > 1 else { return .zero }
        let fitted = fittedImageSize(in: containerSize)
        let maxX = max((fitted.width * scale - containerSize.width) / 2, 0)
        let maxY = max((fitted.height * scale - containerSize.height) / 2, 0)
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
    }

    private func resetZoom() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
    }
}

private struct FiloZoomableImagePreview: UIViewRepresentable {
    let image: UIImage

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = ZoomScrollView()
        scrollView.delegate = context.coordinator
        scrollView.backgroundColor = UIColor(FCTheme.background)
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.bouncesZoom = true
        scrollView.alwaysBounceVertical = false
        scrollView.alwaysBounceHorizontal = false
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 4

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        imageView.frame = CGRect(origin: .zero, size: image.size)
        scrollView.addSubview(imageView)
        context.coordinator.imageView = imageView

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)
        context.coordinator.scrollView = scrollView
        scrollView.onLayout = { [weak scrollView, weak coordinator = context.coordinator] in
            guard let scrollView else { return }
            coordinator?.updateZoom(for: scrollView, forceReset: false)
        }

        return scrollView
    }

    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        context.coordinator.imageView?.image = image
        context.coordinator.updateZoom(for: scrollView, forceReset: true)
    }

    final class ZoomScrollView: UIScrollView {
        var onLayout: (() -> Void)?

        override func layoutSubviews() {
            super.layoutSubviews()
            onLayout?()
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?
        weak var scrollView: UIScrollView?
        private var lastBounds: CGSize = .zero

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            imageView
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            centerImage(in: scrollView)
        }

        func updateZoom(for scrollView: UIScrollView, forceReset: Bool) {
            guard let imageView, let image = imageView.image, scrollView.bounds.width > 0, scrollView.bounds.height > 0 else { return }

            imageView.frame = CGRect(origin: .zero, size: image.size)
            scrollView.contentSize = image.size

            let widthScale = scrollView.bounds.width / image.size.width
            let heightScale = scrollView.bounds.height / image.size.height
            let fitScale = min(widthScale, heightScale)
            let minimumScale = min(max(fitScale, 0.01), 1)

            scrollView.minimumZoomScale = minimumScale
            scrollView.maximumZoomScale = max(minimumScale * 4, 4)

            if forceReset || lastBounds != scrollView.bounds.size {
                scrollView.zoomScale = minimumScale
                lastBounds = scrollView.bounds.size
            } else if scrollView.zoomScale < minimumScale {
                scrollView.zoomScale = minimumScale
            }

            centerImage(in: scrollView)
        }

        @objc func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
            guard let scrollView else { return }
            if scrollView.zoomScale > scrollView.minimumZoomScale * 1.05 {
                scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
            } else {
                let point = recognizer.location(in: imageView)
                let targetScale = min(scrollView.maximumZoomScale, max(scrollView.minimumZoomScale * 2.4, 1.5))
                let size = CGSize(width: scrollView.bounds.width / targetScale, height: scrollView.bounds.height / targetScale)
                let rect = CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height)
                scrollView.zoom(to: rect, animated: true)
            }
        }

        private func centerImage(in scrollView: UIScrollView) {
            guard let imageView else { return }
            let horizontalInset = max((scrollView.bounds.width - scrollView.contentSize.width) / 2, 0)
            let verticalInset = max((scrollView.bounds.height - scrollView.contentSize.height) / 2, 0)
            scrollView.contentInset = UIEdgeInsets(top: verticalInset, left: horizontalInset, bottom: verticalInset, right: horizontalInset)
            imageView.center = CGPoint(
                x: max(scrollView.contentSize.width, scrollView.bounds.width) / 2,
                y: max(scrollView.contentSize.height, scrollView.bounds.height) / 2
            )
        }
    }
}

private struct FiloQuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {
        context.coordinator.url = url
        uiViewController.reloadData()
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
            1
        }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}
#endif

#if canImport(UIKit)
struct FiloCameraCaptureView: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, onCancel: onCancel)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onCapture: (UIImage) -> Void
        let onCancel: () -> Void

        init(onCapture: @escaping (UIImage) -> Void, onCancel: @escaping () -> Void) {
            self.onCapture = onCapture
            self.onCancel = onCancel
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            } else {
                onCancel()
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}
#endif

#if canImport(VisionKit)
struct FiloDocumentScannerView: UIViewControllerRepresentable {
    let onScan: (FiloScannedDocument) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan, onCancel: onCancel)
    }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onScan: (FiloScannedDocument) -> Void
        let onCancel: () -> Void

        init(onScan: @escaping (FiloScannedDocument) -> Void, onCancel: @escaping () -> Void) {
            self.onScan = onScan
            self.onCancel = onCancel
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let fileURL = FiloDocumentStorage.saveScannedPDF(scan, preferredName: "scansione-documento.pdf")
            onScan(FiloScannedDocument(pageCount: scan.pageCount, fileURL: fileURL))
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onCancel()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            onCancel()
        }
    }
}
#endif

struct FiloScannerUnavailableSheet: View {
    let close: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                FCIconBubble(symbol: "doc.viewfinder", tint: FCTheme.teal, softTint: FCTheme.tealSoft, size: 62)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Scanner non disponibile")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(FCTheme.text)
                    Text("Sul simulatore iOS lo scanner documenti non sempre e disponibile. Su iPhone reale si apre la scansione con fotocamera.")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FCTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    close()
                } label: {
                    Label("Ho capito", systemImage: "checkmark")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Capsule().fill(FCTheme.teal))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(FCTheme.background.ignoresSafeArea())
            .navigationTitle("Scansione")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { onCancel() }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(FCTheme.background)
    }
}
