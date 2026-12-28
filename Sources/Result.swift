import SwiftUI

struct WeightPoint: Identifiable {
    let id: String
    let weight: Int, limit: Int
    let index: Double
    let ok: Bool, inside: Bool

    var fine: Bool { ok && inside }

    /// How much of the limit is used, from 0 to 1.
    var share: CGFloat { limit > 0 ? min(1, max(0, CGFloat(weight) / CGFloat(limit))) : 1 }
}

extension Balance {
    var points: [WeightPoint] {
        [WeightPoint(id: "ZFW", weight: zfw, limit: flight.mzfw, index: zfwIndex, ok: zfwOk, inside: zfwInside),
         WeightPoint(id: "TOW", weight: tow, limit: flight.mtow, index: towIndex, ok: towOk, inside: towInside),
         WeightPoint(id: "LW", weight: lw, limit: flight.mlw, index: lwIndex, ok: lwOk, inside: lwInside)]
    }
}

/// Solid red for a limit exceeded, red outline for a caution.
struct IssueRow: View {
    let issue: Issue
    var onPanel = false

    var body: some View {
        let over = issue.level == .over, shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Label(issue.text, systemImage: over ? "exclamationmark.octagon.fill" : "exclamationmark.triangle")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { if over { shape.fill(onPanel ? Color.white : Color.brand) } }
            .overlay { if !over { shape.strokeBorder(ink.opacity(onPanel ? 0.8 : 1), lineWidth: 1.5) } }
    }

    private var ink: Color {
        switch issue.level {
        case .over: onPanel ? Color.brand : Color.white
        case .caution: onPanel ? Color.white : Color.brandText
        }
    }
}

struct ResultHero: View {
    let balance: Balance
    let bleed: Bool

    var body: some View {
        let over = balance.status == .over
        Hero(alarm: over, bleed: bleed) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(balance.room < 0 ? "Over the takeoff limit by" : "Room left before the limit").font(.subheadline)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(num(abs(balance.room)))
                            .font(.system(size: 60, weight: .bold)).monospacedDigit()
                            .minimumScaleFactor(0.6).lineLimit(1)
                            .contentTransition(.numericText())
                        Text("kg").font(.title2.weight(.semibold)).opacity(0.8)
                    }
                }
                .accessibilityElement(children: .combine)
                if balance.issues.isEmpty {
                    Label("Within limits", systemImage: "checkmark.circle.fill").font(.headline)
                } else {
                    ForEach(balance.issues) { IssueRow(issue: $0, onPanel: true) }
                }
                Text(balance.limitExplanation).font(.subheadline).opacity(0.85).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
        }
        .animation(.snappy, value: balance.status)
    }
}

// MARK: Envelope

struct EnvelopeCard: View {
    let balance: Balance
    var height: CGFloat = 280
    @State private var picked = "TOW"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { title; Spacer(); readout }
                VStack(alignment: .leading) { title; readout }
            }
            EnvelopeChart(balance: balance, picked: $picked).frame(height: height)
        }
        .padding(4)
        .card()
    }

    private var title: some View { Text("Envelope").font(.headline).accessibilityAddTraits(.isHeader) }

    @ViewBuilder private var readout: some View {
        if let p = balance.points.first(where: { $0.id == picked }) {
            Text("\(p.id) \(kg(p.weight)), index \(fixed2(p.index))").font(.subheadline.weight(.medium).monospacedDigit()).foregroundStyle(.secondary)
        }
    }
}

struct EnvelopeChart: View {
    let balance: Balance
    @Binding var picked: String

    private struct Plot {
        let size: CGSize
        let left: CGFloat = 38, right: CGFloat = 4, top: CGFloat = 10, bottom: CGFloat = 38
        func x(_ index: Double) -> CGFloat { left + CGFloat((min(100, max(20, index)) - 20) / 80) * (size.width - left - right) }
        func y(_ weight: Double) -> CGFloat { top + CGFloat((85_000 - min(85_000, max(35_000, weight))) / 50_000) * (size.height - top - bottom) }
    }

    var body: some View {
        GeometryReader { geo in
            let plot = Plot(size: geo.size)
            ZStack {
                Canvas { context, _ in draw(context, plot) }.accessibilityHidden(true)
                ForEach(balance.points) { p in
                    Button { picked = p.id } label: { Color.clear.frame(width: 34, height: 34).contentShape(Circle()) }
                        .buttonStyle(.plain)
                        .position(x: plot.x(p.index), y: plot.y(Double(p.weight)))
                        .accessibilityLabel("\(p.id) \(kg(p.weight)), index \(fixed2(p.index)), \(p.inside ? "inside" : "outside") the envelope")
                }
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
    }

    private func draw(_ c: GraphicsContext, _ plot: Plot) {
        let w = plot.size.width, h = plot.size.height, end = w - plot.right
        func label(_ s: String, _ at: CGPoint, _ anchor: UnitPoint) {
            c.draw(Text(s).font(.system(size: 12)).foregroundStyle(.secondary), at: at, anchor: anchor)
        }
        // Names of the three weights, placed first so that no line is drawn through them.
        let points = balance.points
        let spots = points.map { CGPoint(x: plot.x($0.index), y: plot.y(Double($0.weight))) }
        let heights = Dictionary(uniqueKeysWithValues: spread(zip(points, spots).map { ($0.id, $1.y) }, gap: 16))
        var lines = c
        var names: [(text: GraphicsContext.ResolvedText, box: CGRect)] = []
        for (p, at) in zip(points, spots) {
            let text = c.resolve(Text(p.id).font(.system(size: 13, weight: .semibold)).foregroundStyle(.primary))
            let size = text.measure(in: plot.size)
            let x = at.x > w - 90 ? at.x - 13 - size.width : at.x + 13
            let box = CGRect(x: x, y: (heights[p.id] ?? at.y) - size.height / 2, width: size.width, height: size.height)
            names.append((text, box))
            lines.clip(to: Path(box.insetBy(dx: -3, dy: 1)), options: .inverse)
        }
        func across(_ y: CGFloat) -> Path { Path { $0.move(to: CGPoint(x: plot.left, y: y)); $0.addLine(to: CGPoint(x: end, y: y)) } }

        for t in stride(from: 40.0, through: 80, by: 10) {
            let y = plot.y(t * 1000)
            lines.stroke(across(y), with: .color(.primary.opacity(0.09)), lineWidth: 1)
            label("\(Int(t)) t", CGPoint(x: plot.left - 8, y: y), .trailing)
        }
        for i in stride(from: 20.0, through: 100, by: 20) {
            label("\(Int(i))", CGPoint(x: plot.x(i), y: h - plot.bottom + 6), i == 100 ? .topTrailing : .top)
        }
        label("CG index", CGPoint(x: (plot.left + end) / 2, y: h), .bottom)

        let env = balance.envelope
        var shape = Path()
        shape.addLines(env.map { CGPoint(x: plot.x($0.minIndex), y: plot.y(Double($0.weight))) }
                       + env.reversed().map { CGPoint(x: plot.x($0.maxIndex), y: plot.y(Double($0.weight))) })
        shape.closeSubpath()
        c.fill(shape, with: .color(.primary.opacity(0.09)))
        c.stroke(shape, with: .color(.primary.opacity(0.6)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))

        let f = balance.flight
        let limits = [("MTOW", f.mtow), ("MLW", f.mlw), ("MZFW", f.mzfw)].map { ($0.0, plot.y(Double($0.1))) }
        for (_, y) in limits { lines.stroke(across(y), with: .color(.primary.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [4, 4])) }
        for (name, y) in spread(limits, gap: 14) { label(name, CGPoint(x: end, y: y - 2), .bottomTrailing) }

        c.stroke(Path { $0.addLines(spots) }, with: .color(.primary.opacity(0.45)), lineWidth: 2)
        for name in names { c.draw(name.text, in: name.box) }
        // Weights with a problem go last, so they are never hidden behind another one.
        let marks = Array(zip(points, spots))
        for (p, at) in marks.filter({ $0.0.fine }) + marks.filter({ !$0.0.fine }) {
            let color = p.fine ? Color.primary : Color.brandText, on = p.id == picked, r: CGFloat = on ? 7 : 5.5
            let dot = Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
            c.fill(dot, with: .color(on ? color : .card))
            c.stroke(dot, with: .color(on ? .card : color), lineWidth: 2.5)
        }
    }

    /// Moves labels apart so they never overlap.
    private func spread(_ items: [(String, CGFloat)], gap: CGFloat) -> [(String, CGFloat)] {
        var out = items.sorted { $0.1 < $1.1 }
        for i in out.indices.dropFirst() { out[i].1 = max(out[i].1, out[i - 1].1 + gap) }
        return out
    }
}

// MARK: Weights and availability

struct WeightsCard: View {
    let balance: Balance

    var body: some View {
        VStack(spacing: 14) {
            ForEach(balance.points) { p in
                let bad = !p.fine
                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(p.id).font(.headline)
                        Text(num(p.weight)).font(.title3.weight(.semibold).monospacedDigit()).foregroundStyle(p.ok ? Color.primary : Color.brandText)
                        Text("of \(num(p.limit))").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        if bad { Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Color.brandText).accessibilityLabel("Limit exceeded") }
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.tile)
                            Capsule().fill(p.ok ? Color.primary : Color.brandText)
                                .frame(width: geo.size.width * p.share)
                        }
                    }
                    .frame(height: 6)
                    HStack {
                        Text(p.weight > p.limit ? "\(kg(p.weight - p.limit)) over" : "\(kg(p.limit - p.weight)) left")
                            .foregroundStyle(p.ok ? Color.secondary : Color.brandText)
                        Spacer()
                        Text("Index \(fixed2(p.index))\(p.inside ? "" : ", outside")").foregroundStyle(p.inside ? Color.secondary : Color.brandText)
                    }
                    .font(.footnote.weight(bad ? .semibold : .regular).monospacedDigit())
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(4)
        .card()
    }
}

struct AvailableCard: View {
    let balance: Balance
    @State private var open = false

    var body: some View {
        let b = balance
        VStack(alignment: .leading, spacing: 12) {
            Text("Available today").font(.headline).accessibilityAddTraits(.isHeader)
            row("Max payload", kg(b.maxPayload))
            Divider()
            DisclosureGroup(isExpanded: $open) {
                VStack(spacing: 8) {
                    part("Tank capacity", b.tankCapacity, b.fuelLimit == .tank)
                    part("MTOW − ZFW", b.maxFuelByMTOW, b.fuelLimit == .mtow)
                    part("MLW + trip − ZFW", b.maxFuelByMLW, b.fuelLimit == .mlw)
                }
                .padding(.top, 10)
            } label: {
                row("Max fuel", kg(b.maxFuel), note: "Limited by " + (b.fuelLimit == .tank ? "tank capacity" : b.fuelLimit.rawValue))
            }
            .tint(Color.secondary)
            Divider()
            row("Corrected DOW", kg(b.dowCorrected))
            Divider()
            row("Corrected DOI", fixed2(b.doiCorrected))
        }
        .padding(4)
        .card()
    }

    private func row(_ title: String, _ value: String, note: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 8)
            Text(value).fontWeight(.semibold).monospacedDigit()
        }
        .foregroundStyle(Color.primary)
        .accessibilityElement(children: .combine)
    }

    private func part(_ title: String, _ value: Int, _ key: Bool) -> some View {
        HStack { Text(title); Spacer(); Text(kg(value)).monospacedDigit() }
            .font(.subheadline.weight(key ? .bold : .regular))
            .foregroundStyle(key ? Color.primary : Color.secondary)
    }
}

// MARK: Pages

struct ResultPage: View {
    let balance: Balance
    let bar: TopBar

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ResultHero(balance: balance, bleed: true)
                VStack(spacing: 14) {
                    EnvelopeCard(balance: balance)
                    WeightsCard(balance: balance)
                    AvailableCard(balance: balance)
                }
                .padding(.horizontal, 16).padding(.bottom, 14)
            }
        }
        .background(Color.base)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
    }
}

/// iPad: inputs and result side by side.
struct PadView: View {
    @Binding var flight: Flight
    let balance: Balance
    let bar: TopBar
    @FocusState private var focus: Field?

    var body: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { geo in
                HStack(alignment: .top, spacing: 16) {
                    ScrollView { InputCards(flight: $flight, balance: balance, focus: $focus).padding(.vertical, 16) }
                        .scrollDismissesKeyboard(.interactively)
                        .frame(width: min(430, max(330, geo.size.width * 0.42)))
                    ScrollView { results(wide: geo.size.width > 1000).padding(.vertical, 16) }
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, 20)
            }
        }
        .background(Color.base)
    }

    private var topBar: TopBar {
        var bar = self.bar
        bar.type = $flight.aircraftType
        return bar
    }

    @ViewBuilder private func results(wide: Bool) -> some View {
        VStack(spacing: 14) {
            ResultHero(balance: balance, bleed: false)
            if wide {
                HStack(alignment: .top, spacing: 14) {
                    EnvelopeCard(balance: balance, height: 380)
                    VStack(spacing: 14) { WeightsCard(balance: balance); AvailableCard(balance: balance) }
                }
            } else {
                EnvelopeCard(balance: balance, height: 320)
                WeightsCard(balance: balance)
                AvailableCard(balance: balance)
            }
        }
    }
}
