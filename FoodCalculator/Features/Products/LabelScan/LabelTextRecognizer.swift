import CoreGraphics
import UIKit
import Vision

/// Кусок распознанного текста и его рамка (координаты Vision: 0…1, начало снизу слева).
struct RecognizedTextBox: Equatable {
    var text: String
    var box: CGRect
}

/// Распознаёт текст на фото этикетки встроенным в iOS Vision — на устройстве, без сети.
enum LabelTextRecognizer {
    static func recognizeLines(in image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        let boxes = try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["ru-RU", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
            try handler.perform([request])
            return (request.results ?? []).compactMap { observation in
                observation.topCandidates(1).first.map {
                    RecognizedTextBox(text: $0.string, box: observation.boundingBox)
                }
            }
        }.value

        return rows(from: boxes)
    }

    /// Собирает куски в строки по вертикали: в таблице «Белки | 3,0 г | 0,9 г»
    /// Vision отдаёт ячейки отдельно, а парсеру нужно название рядом с числом.
    static func rows(from boxes: [RecognizedTextBox]) -> [String] {
        let sorted = boxes.sorted { $0.box.midY > $1.box.midY }
        var rows: [[RecognizedTextBox]] = []

        for box in sorted {
            if let last = rows.last?.last,
               abs(last.box.midY - box.box.midY) < min(last.box.height, box.box.height) * 0.5 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }

        return rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "  ")
        }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
