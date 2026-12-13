import Foundation

/// Open Food Facts — бесплатная открытая база упакованных продуктов (openfoodfacts.org,
/// github.com/openfoodfacts). Ключ не нужен. По штрихкоду отдаёт состав, БЖУ,
/// группу NOVA и Nutri-Score. Нужна сеть; без неё приложение разбирает этикетку с фото.
struct OpenFoodFactsClient {
    var session: URLSession = .shared

    enum LookupError: LocalizedError {
        case notFound
        case network

        var errorDescription: String? {
            switch self {
            case .notFound: "Продукта с таким штрихкодом нет в Open Food Facts. Сфотографируй состав и таблицу на упаковке."
            case .network: "Нет связи с Open Food Facts. Сфотографируй состав и таблицу на упаковке — разберём на телефоне."
            }
        }
    }

    private static let fields = [
        "product_name", "product_name_ru", "generic_name_ru", "brands", "nutriments", "nova_group",
        "nutriscore_grade", "ingredients_text", "ingredients_text_ru", "additives_tags", "serving_quantity",
    ].joined(separator: ",")

    func product(barcode: String) async throws -> FoodCandidate {
        let digits = barcode.filter(\.isNumber)
        guard !digits.isEmpty,
              let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(digits).json?fields=\(Self.fields)&lc=ru")
        else { throw LookupError.notFound }

        var request = URLRequest(url: url, timeoutInterval: 10)
        // OFF просит представляться понятным User-Agent.
        request.setValue("FoodCalc-iOS/1.0", forHTTPHeaderField: "User-Agent")

        let data: Data
        do {
            (data, _) = try await session.data(for: request)
        } catch {
            throw LookupError.network
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        guard response.status == 1, let product = response.product,
              let candidate = product.candidate(barcode: digits)
        else { throw LookupError.notFound }
        return candidate
    }

    /// Поиск по названию — для еды, которой нет ни в своём справочнике, ни во встроенном.
    /// Возвращает самый «простой» найденный продукт с заполненной калорийностью.
    func search(name: String) async throws -> FoodCandidate {
        var components = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl")!
        components.queryItems = [
            URLQueryItem(name: "search_terms", value: name),
            URLQueryItem(name: "search_simple", value: "1"),
            URLQueryItem(name: "action", value: "process"),
            URLQueryItem(name: "json", value: "1"),
            URLQueryItem(name: "page_size", value: "10"),
            URLQueryItem(name: "lc", value: "ru"),
            URLQueryItem(name: "fields", value: Self.fields + ",code"),
        ]
        guard let url = components.url else { throw LookupError.notFound }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("FoodCalc-iOS/1.0", forHTTPHeaderField: "User-Agent")

        let data: Data
        do {
            (data, _) = try await session.data(for: request)
        } catch {
            throw LookupError.network
        }
        let response = try JSONDecoder().decode(SearchResponse.self, from: data)
        let candidates = (response.products ?? []).compactMap { $0.candidate(barcode: $0.code ?? "") }
            .filter { $0.per100g.kcal > 0 }
        // Короткое название — обычно сам продукт, а не «батончик со вкусом …».
        guard var best = candidates.min(by: { $0.name.count < $1.name.count }) else { throw LookupError.notFound }
        best.barcode = nil
        best.grams = 100
        return best
    }

    // MARK: - JSON

    struct SearchResponse: Decodable {
        var products: [Product]?
    }

    struct Response: Decodable {
        var status: Int?
        var product: Product?
    }

    struct Product: Decodable {
        var code: String?
        var product_name: String?
        var product_name_ru: String?
        var generic_name_ru: String?
        var brands: String?
        var nutriments: Nutriments?
        var nova_group: FlexibleInt?
        var nutriscore_grade: String?
        var ingredients_text: String?
        var ingredients_text_ru: String?
        var additives_tags: [String]?
        var serving_quantity: FlexibleDouble?

        func candidate(barcode: String) -> FoodCandidate? {
            let name = [product_name_ru, product_name, generic_name_ru]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty } ?? "Продукт \(barcode)"
            let n = nutriments ?? Nutriments()
            let protein = n.proteins_100g?.value ?? 0
            let fat = n.fat_100g?.value ?? 0
            let carbs = n.carbohydrates_100g?.value ?? 0
            let kcal = n.energy_kcal_100g?.value
                ?? n.energy_100g?.value.map { $0 / 4.184 }
                ?? Nutrition.estimatedKcal(protein: protein, fat: fat, carbs: carbs)

            let ingredients = [ingredients_text_ru, ingredients_text]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty }
            let additives = (additives_tags ?? []).map {
                $0.replacingOccurrences(of: "en:", with: "").uppercased()
            }
            // Если OFF ещё не посчитал NOVA, считаем сами по составу.
            let local = ingredients.flatMap(NovaClassifier.classify)
            let nova = nova_group?.value.flatMap(NovaGroup.init(rawValue:)) ?? local?.group
            let grade = nutriscore_grade.flatMap { ["a", "b", "c", "d", "e"].contains($0) ? $0 : nil }

            return FoodCandidate(
                name: name,
                brand: brands?.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) },
                barcode: barcode,
                per100g: Nutrition(protein: protein, fat: fat, carbs: carbs, kcal: kcal),
                grams: serving_quantity?.value.flatMap { $0 > 0 ? $0 : nil } ?? 100,
                nova: nova,
                nutriScore: grade,
                ingredientsText: ingredients,
                additives: additives.isEmpty ? (local?.additives ?? []) : additives,
                novaMarkers: local?.markers ?? [],
                source: .openFoodFacts
            )
        }
    }

    struct Nutriments: Decodable {
        var proteins_100g: FlexibleDouble?
        var fat_100g: FlexibleDouble?
        var carbohydrates_100g: FlexibleDouble?
        var energy_kcal_100g: FlexibleDouble?
        var energy_100g: FlexibleDouble?

        enum CodingKeys: String, CodingKey {
            case proteins_100g, fat_100g, carbohydrates_100g, energy_100g
            case energy_kcal_100g = "energy-kcal_100g"
        }

        init() {}
    }

    /// В OFF числа иногда приходят строкой.
    struct FlexibleDouble: Decodable {
        var value: Double?

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Double.self) {
                value = number
            } else if let string = try? container.decode(String.self) {
                value = Double(string.replacingOccurrences(of: ",", with: "."))
            } else {
                value = nil
            }
        }
    }

    struct FlexibleInt: Decodable {
        var value: Int?

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Int.self) {
                value = number
            } else if let string = try? container.decode(String.self) {
                value = Int(string)
            } else {
                value = nil
            }
        }
    }
}
