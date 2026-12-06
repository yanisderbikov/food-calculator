import Foundation

extension Double {
    /// «12», «12,5» — без лишних нулей, с учётом локали.
    var formattedAmount: String {
        formatted(.number.precision(.fractionLength(0...1)))
    }

    /// Калории — целым числом с разделителем разрядов.
    var formattedKcal: String {
        formatted(.number.precision(.fractionLength(0)))
    }
}

extension Nutrition {
    /// «Б 30 · Ж 12 · У 80»
    var macrosLine: String {
        "Б \(protein.formattedAmount) · Ж \(fat.formattedAmount) · У \(carbs.formattedAmount)"
    }
}
