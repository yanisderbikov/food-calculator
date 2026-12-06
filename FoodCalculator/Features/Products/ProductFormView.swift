import PhotosUI
import SwiftData
import SwiftUI

/// Создание/редактирование продукта: название и БЖУ + ккал.
/// Значения можно ввести на 100 г, 100 мл или на порцию — сохраняются всегда на 100 г.
/// БЖУ можно заполнить по фото этикетки (распознавание на устройстве).
struct ProductFormView: View {
    let product: Product?
    var onSave: (Product) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var protein: Double?
    @State private var fat: Double?
    @State private var carbs: Double?
    @State private var kcal: Double?
    @State private var basis = NutritionBasis.per100g
    @State private var portionWeight: Double?

    @State private var scanState = ScanState.idle
    @State private var isShowingCamera = false
    @State private var photoItem: PhotosPickerItem?
    @State private var scanError: String?

    private enum ScanState: Equatable {
        case idle
        case scanning
        case done(usedAppleIntelligence: Bool)
    }

    init(product: Product?, initialName: String = "", onSave: @escaping (Product) -> Void = { _ in }) {
        self.product = product
        self.onSave = onSave
        _name = State(initialValue: product?.name ?? initialName)
        _protein = State(initialValue: product?.proteinPer100g)
        _fat = State(initialValue: product?.fatPer100g)
        _carbs = State(initialValue: product?.carbsPer100g)
        _kcal = State(initialValue: product?.kcalPer100g)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название", text: $name)
                }

                labelScanSection

                Section {
                    Picker("Значения на", selection: $basis) {
                        ForEach(NutritionBasis.allCases) { basis in
                            Text(basis.title).tag(basis)
                        }
                    }
                    .pickerStyle(.segmented)

                    if basis == .portion {
                        NumberFieldRow(title: "Порция", value: $portionWeight, unit: "г/мл")
                    }
                    NumberFieldRow(title: "Белки", value: $protein, unit: "г")
                    NumberFieldRow(title: "Жиры", value: $fat, unit: "г")
                    NumberFieldRow(title: "Углеводы", value: $carbs, unit: "г")
                    NumberFieldRow(title: "Калории", value: $kcal, unit: "ккал", placeholder: estimatedKcal.formattedKcal)
                } header: {
                    Text("Пищевая ценность")
                } footer: {
                    Text(nutritionFooter)
                }
            }
            .navigationTitle(product == nil ? "Новый продукт" : "Продукт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save)
                        .disabled(!canSave)
                }
            }
            .fullScreenCover(isPresented: $isShowingCamera) {
                DocumentScannerView { images in
                    isShowingCamera = false
                    scan(images)
                } onCancel: {
                    isShowingCamera = false
                }
                .ignoresSafeArea()
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                photoItem = nil
                Task { await scanPhoto(item) }
            }
            .alert(
                "Не получилось распознать",
                isPresented: Binding(get: { scanError != nil }, set: { if !$0 { scanError = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(scanError ?? "")
            }
        }
    }

    // MARK: - Фото этикетки

    private var labelScanSection: some View {
        Section {
            if DocumentScannerView.isSupported {
                Button {
                    isShowingCamera = true
                } label: {
                    Label("Сфотографировать этикетку", systemImage: "camera.viewfinder")
                }
                .disabled(scanState == .scanning)
            }
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label("Выбрать фото этикетки", systemImage: "photo.on.rectangle")
            }
            .disabled(scanState == .scanning)

            switch scanState {
            case .idle:
                EmptyView()
            case .scanning:
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Распознаём этикетку…")
                        .foregroundStyle(.secondary)
                }
            case .done(let usedAppleIntelligence):
                Label(
                    usedAppleIntelligence
                        ? "Заполнили по фото с помощью Apple Intelligence — проверь цифры"
                        : "Заполнили по фото — проверь цифры",
                    systemImage: "checkmark.circle"
                )
                .foregroundStyle(.secondary)
            }
        } footer: {
            Text(
                LabelAIExtractor.isAvailable
                    ? "Текст распознаётся прямо на iPhone, сложные этикетки помогает разобрать Apple Intelligence. Фото никуда не отправляются."
                    : "Текст распознаётся прямо на iPhone. Фото никуда не отправляются."
            )
        }
    }

    private func scanPhoto(_ item: PhotosPickerItem) async {
        scanState = .scanning
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            scanState = .idle
            scanError = "Не удалось открыть фото."
            return
        }
        await runScan([image])
    }

    private func scan(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        scanState = .scanning
        Task { await runScan(images) }
    }

    private func runScan(_ images: [UIImage]) async {
        do {
            let result = try await NutritionLabelScanner.scan(images)
            apply(result.nutrition)
            scanState = .done(usedAppleIntelligence: result.usedAppleIntelligence)
        } catch {
            scanState = .idle
            scanError = error.localizedDescription
        }
    }

    private func apply(_ nutrition: LabelNutrition) {
        if let value = nutrition.basis { basis = value }
        if let value = nutrition.portionWeight { portionWeight = value }
        if let value = nutrition.protein { protein = value }
        if let value = nutrition.fat { fat = value }
        if let value = nutrition.carbs { carbs = value }
        if let value = nutrition.kcal { kcal = value }
    }

    // MARK: - Сохранение

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var estimatedKcal: Double {
        Nutrition.estimatedKcal(protein: protein ?? 0, fat: fat ?? 0, carbs: carbs ?? 0)
    }

    private var factorPer100g: Double? {
        basis.factorPer100g(portionWeight: portionWeight)
    }

    /// Значения на 100 г — то, что попадёт в базу.
    private var per100g: Nutrition? {
        guard let factor = factorPer100g else { return nil }
        return Nutrition(protein: protein ?? 0, fat: fat ?? 0, carbs: carbs ?? 0, kcal: kcal ?? estimatedKcal)
            .scaled(by: factor)
    }

    private var nutritionFooter: String {
        let kcalHint = "Если калории не указаны, посчитаем по БЖУ: 4 × Б + 9 × Ж + 4 × У."
        switch basis {
        case .per100g:
            return kcalHint
        case .per100ml:
            return "Для напитков считаем 1 мл = 1 г. " + kcalHint
        case .portion:
            guard let per100g else { return "Укажи вес порции — пересчитаем значения на 100 г." }
            return "На 100 г: \(per100g.macrosLine) · \(per100g.kcal.formattedKcal) ккал."
        }
    }

    private var canSave: Bool {
        let values = [protein, fat, carbs, kcal].compactMap { $0 }
        return !trimmedName.isEmpty
            && values.allSatisfy { $0 >= 0 }
            && [protein, fat, carbs].allSatisfy { $0 != nil }
            && factorPer100g != nil
    }

    private func save() {
        guard let values = per100g else { return }
        let target = product ?? Product(name: trimmedName, proteinPer100g: 0, fatPer100g: 0, carbsPer100g: 0, kcalPer100g: 0)
        if product == nil { context.insert(target) }
        target.name = trimmedName
        target.proteinPer100g = values.protein
        target.fatPer100g = values.fat
        target.carbsPer100g = values.carbs
        target.kcalPer100g = values.kcal
        onSave(target)
        dismiss()
    }
}

#if DEBUG
#Preview {
    ProductFormView(product: nil, initialName: "Гречка")
        .modelContainer(SampleData.previewContainer)
}
#endif
