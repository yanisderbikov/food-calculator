import SwiftUI

/// Строка формы «Название ······ 12,5 г» с числовым полем.
struct NumberFieldRow: View {
    let title: String
    @Binding var value: Double?
    let unit: String
    var placeholder = "0"

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 4) {
                TextField(placeholder, value: $value, format: .number)
                    .accessibilityIdentifier(title)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                Text(unit)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 32, alignment: .leading)
            }
        }
    }
}
