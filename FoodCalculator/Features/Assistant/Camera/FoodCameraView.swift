import PhotosUI
import SwiftUI
import VisionKit

/// Камера «в моменте»: VisionKit `DataScannerViewController` прямо в видеопотоке находит
/// штрихкод и сразу отдаёт его; кнопка «Снять» делает фото для распознавания блюда или этикетки.
/// Всё на iPhone. На старых устройствах без DataScanner — системная камера.
struct FoodCameraView: View {
    var onBarcode: (String) -> Void
    var onPhoto: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var captureRequest = 0
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        if LiveScannerView.isAvailable {
            ZStack(alignment: .bottom) {
                LiveScannerView(captureRequest: captureRequest) { barcode in
                    onBarcode(barcode)
                    dismiss()
                } onPhoto: { image in
                    onPhoto(image)
                    dismiss()
                }
                .ignoresSafeArea()

                VStack(spacing: 16) {
                    Text("Наведи на штрихкод — узнаю сразу. Или сними тарелку, состав либо таблицу на упаковке.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .padding(10)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))

                    HStack {
                        Button("Закрыть") { dismiss() }
                            .buttonStyle(.bordered)
                        Spacer()
                        Button {
                            captureRequest += 1
                        } label: {
                            Image(systemName: "camera.circle.fill")
                                .font(.system(size: 72))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.black, .white)
                        }
                        .accessibilityLabel("Снять фото")
                        Spacer()
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Галерея", systemImage: "photo.on.rectangle")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding()
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        onPhoto(image)
                        dismiss()
                    }
                    photoItem = nil
                }
            }
        } else {
            SystemCameraView { image in
                if let image { onPhoto(image) }
                dismiss()
            }
            .ignoresSafeArea()
        }
    }
}

/// Обёртка над `DataScannerViewController`: штрихкоды в реальном времени + съёмка кадра.
private struct LiveScannerView: UIViewControllerRepresentable {
    static var isAvailable: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var captureRequest: Int
    var onBarcode: (String) -> Void
    var onPhoto: (UIImage) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.parent = self
        if !scanner.isScanning { try? scanner.startScanning() }
        guard captureRequest != context.coordinator.lastCapture else { return }
        context.coordinator.lastCapture = captureRequest
        Task { @MainActor in
            if let image = try? await scanner.capturePhoto() {
                context.coordinator.finish { onPhoto(image) }
            }
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: LiveScannerView
        var lastCapture = 0
        private var finished = false

        init(parent: LiveScannerView) {
            self.parent = parent
        }

        func finish(_ action: () -> Void) {
            guard !finished else { return }
            finished = true
            action()
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case let .barcode(barcode) = item, let payload = barcode.payloadStringValue, !payload.isEmpty {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    finish { parent.onBarcode(payload) }
                    return
                }
            }
        }
    }
}

/// Запасной вариант — системная камера (`UIImagePickerController`).
private struct SystemCameraView: UIViewControllerRepresentable {
    var onFinish: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void

        init(onFinish: @escaping (UIImage?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
