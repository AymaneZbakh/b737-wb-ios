import SwiftUI

/// The three maximums of the day: takeoff weight, payload and fuel.
struct TodayView: View {
    let balance: Balance

    var body: some View {
        let b = balance
        VStack(spacing: 12) {
            if !b.issues.isEmpty { AlertCard(balance: b) }
            TakeoffCard(balance: b)
            HStack(alignment: .top, spacing: 12) {
                MaxTile(title: "Max payload today", value: b.maxPayload, note: payloadNote, color: .payload, bad: !b.payloadOk)
                MaxTile(title: "Max fuel today", value: b.maxFuel, note: fuelNote, color: .fuel, bad: b.flight.tof > b.maxFuel)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .animation(.snappy, value: b.status)
    }

    private var payloadNote: String {
        let left = balance.maxPayload - balance.flight.payload
        if left < 0 { return "\(kg(-left)) too much" }
        return balance.payloadOk ? "\(kg(left)) more possible" : "No room left"
    }

    private var fuelNote: String {
        let over = balance.flight.tof - balance.maxFuel
        if over > 0 { return "\(kg(over)) too much" }
        return "Limited by " + (balance.fuelLimit == .tank ? "tanks" : balance.fuelLimit.rawValue)
    }
}

struct AlertCard: View {
    let balance: Balance

    var body: some View {
        let over = balance.status == .over, shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            if balance.room < 0 {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Over today's limit by")
                    BigNumber(value: -balance.room)
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(balance.issues) { issue in
                Label(issue.text, systemImage: issue.level == .over ? "exclamationmark.octagon.fill" : "exclamationmark.triangle").fontWeight(.semibold)
            }
        }
        .foregroundStyle(over ? Color.white : Color.brandText)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(over ? Color.brand : Color.card, in: shape)
        .overlay { if !over { shape.strokeBorder(Color.brandText, lineWidth: 1.5) } }
    }
}

struct TakeoffCard: View {
    let balance: Balance

    var body: some View {
        let b = balance
        Card {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Max takeoff weight today").foregroundStyle(.secondary)
                    BigNumber(value: b.limit)
                    Text(b.limitReason).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                LoadBar(balance: b)
                VStack(spacing: 10) {
                    part("Corrected DOW", b.dowCorrected, .aircraft)
                    part("Payload", b.flight.payload, .payload)
                    part("Takeoff fuel", b.flight.tof, .fuel)
                    Divider()
                    line("Takeoff weight", kg(b.tow)).fontWeight(.semibold)
                    line(verdict, b.room < 0 ? "\(kg(-b.room)) over" : "\(kg(b.room)) left")
                        .fontWeight(.semibold)
                        .foregroundStyle(b.status == .ok ? Color.primary : Color.brandText)
                }
            }
            .padding(18)
        }
    }

    private var verdict: String {
        switch balance.status {
        case .ok: "Within limits"
        case .caution: "Check the fuel"
        case .over: "Not within limits"
        }
    }

    private func line(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(minLength: 8); Text(value).monospacedDigit() }.accessibilityElement(children: .combine)
    }

    private func part(_ title: String, _ value: Int, _ color: Color) -> some View {
        HStack(spacing: 10) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(kg(value)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// How the takeoff weight fills today's limit. A mark shows the limit once it is passed.
struct LoadBar: View {
    let balance: Balance

    var body: some View {
        let b = balance, full = CGFloat(max(b.limit, b.tow, 1))
        GeometryReader { geo in
            let unit = geo.size.width / full
            HStack(spacing: 2) {
                segment(b.dowCorrected, unit, .aircraft)
                segment(b.flight.payload, unit, .payload)
                segment(b.flight.tof, unit, .fuel)
                Spacer(minLength: 0)
            }
            .background(Color.tile)
            .clipShape(Capsule())
            .overlay(alignment: .leading) {
                if b.room < 0 { Rectangle().fill(Color.primary).frame(width: 3, height: 24).offset(x: unit * CGFloat(max(0, b.limit)) - 1.5) }
            }
        }
        .frame(height: 13)
        .accessibilityHidden(true)
    }

    private func segment(_ value: Int, _ unit: CGFloat, _ color: Color) -> some View {
        Rectangle().fill(color).frame(width: max(0, CGFloat(value) * unit - 2))
    }
}

struct MaxTile: View {
    let title: String
    let value: Int
    let note: String
    let color: Color
    let bad: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 9, height: 9)
                Text(title).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            BigNumber(value: value, size: 30)
            Text(note).font(.footnote.weight(bad ? .semibold : .regular)).foregroundStyle(bad ? Color.brandText : Color.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
