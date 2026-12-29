import SwiftUI

/// Experiment only: the row as it was when the big keyboard flashed.
struct OldFieldRow: View {
    let title: String
    var caption = ""
    var unit = "kg"
    var decimal = false
    var alert = false
    let field: Field
    @FocusState.Binding var focus: Field?
    @Binding var value: Double
    @State private var text = ""
    @ScaledMetric(relativeTo: .title3) private var pill = 146

    private var on: Bool { Probe.off & 4 == 0 && focus == field }
    private var quiet: Color { alert ? Color.white : Color.secondary }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if !caption.isEmpty { Text(caption).font(.footnote.weight(alert ? .semibold : .regular)).foregroundStyle(quiet) }
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                TextField("0", text: $text)
                    .foregroundStyle(Color.primary)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .multilineTextAlignment(.trailing)
                    .keyboardType(decimal ? .decimalPad : .numberPad)
                    .focused($focus, equals: field)
                    .accessibilityLabel(title)
                    .accessibilityHint(caption)
                // An empty unit still takes its space, so all numbers line up.
                Text("kg").font(.subheadline).foregroundStyle(Color.secondary).opacity(unit.isEmpty ? 0 : 1).accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .frame(width: pill)
            .frame(minHeight: 40)
            .background(Color.tile, in: Capsule())
            .overlay { if on { Capsule().strokeBorder(alert ? Color.white : Color.brandText, lineWidth: 2) } }
        }
        .foregroundStyle(alert ? Color.white : Color.primary)
        .tint(Color.brandText)
        .row(alert: alert)
        .id(field)
        .modifier(RowTap { focus = field })
        .onAppear { text = shown }
        .onChange(of: text) { if focus == field { value = parseNumber(text, decimal: decimal) } }
        .onChange(of: on) { text = shown }
        .onChange(of: value) { if !on { text = shown } }
    }

    private var shown: String {
        if value == 0 { return "" }
        if decimal { return value.formatted(.number.precision(.fractionLength(0...2)).grouping(on ? .never : .automatic)) }
        return on ? String(Int(value)) : num(Int(value))
    }
}

