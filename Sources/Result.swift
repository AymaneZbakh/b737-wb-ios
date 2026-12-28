import SwiftUI

struct WeightPoint: Identifiable {
    let id: String, name: String
    let weight: Int, limit: Int
    let index: Double
    let ok: Bool, inside: Bool

    var fine: Bool { ok && inside }
}

extension Balance {
    var points: [WeightPoint] {
        [WeightPoint(id: "ZFW", name: "Zero fuel", weight: zfw, limit: flight.mzfw, index: zfwIndex, ok: zfwOk, inside: zfwInside),
         WeightPoint(id: "TOW", name: "Takeoff", weight: tow, limit: flight.mtow, index: towIndex, ok: towOk, inside: towInside),
         WeightPoint(id: "LW", name: "Landing", weight: lw, limit: flight.mlw, index: lwIndex, ok: lwOk, inside: lwInside)]
    }
}

/// Solid red for a limit exceeded, an outline for a caution.
struct IssueRow: View {
    let issue: Issue
    /// On the red band, where a caution has to be white.
    var onRed = false

    var body: some View {
        let over = issue.level == .over, shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Label(issue.text, systemImage: over ? "exclamationmark.octagon.fill" : "exclamationmark.triangle")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { if over { shape.fill(Color.brand) } }
            .overlay { if !over { shape.strokeBorder(ink, lineWidth: 1.5) } }
    }

    private var ink: Color { issue.level == .over || onRed ? Color.white : Color.brandText }
}

/// The answer, on the red band. Turns into a white box with red figures when a limit is exceeded.
struct ResultHero: View {
    let balance: Balance
    var wide = false

    private var over: Bool { balance.status == .over }

    var body: some View {
        Band(pulls: !wide) {
            arranged
                .foregroundStyle(over ? Color.brand : Color.white)
                .padding(over ? 16 : 0)
                .background { if over { RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white) } }
                .environment(\.colorScheme, over ? .light : .dark)
        }
        .animation(.snappy, value: balance.status)
    }

    @ViewBuilder private var arranged: some View {
        if wide {
            HStack(alignment: .center, spacing: 32) { figure.fixedSize(); details }
        } else {
            VStack(alignment: .leading, spacing: 10) { figure; details }
        }
    }

    private var figure: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(balance.room < 0 ? "Over the takeoff limit by" : "Room left before the limit").font(.subheadline.weight(.medium))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(num(abs(balance.room)))
                    .font(.system(size: 58, weight: .bold)).monospacedDigit()
                    .minimumScaleFactor(0.6).lineLimit(1)
                    .contentTransition(.numericText())
                Text("kg").font(.title2.weight(.semibold))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            if balance.issues.isEmpty {
                Label("Within limits", systemImage: "checkmark.circle.fill").font(.headline)
            } else {
                ForEach(balance.issues) { IssueRow(issue: $0, onRed: !over) }
            }
            Text(balance.limitExplanation).font(.subheadline).foregroundStyle(over ? Color.black : Color.white)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Envelope

struct EnvelopeSection: View {
    let balance: Balance
    var height: CGFloat = 280
    @State private var picked = "TOW"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 0) { Heading(title: "Envelope"); Spacer(minLength: 0); readout }
                VStack(alignment: .leading, spacing: 0) { Heading(title: "Envelope"); readout }
            }
            EnvelopeChart(balance: balance, picked: $picked).frame(height: height).padding(.horizontal, 12)
        }
    }

    @ViewBuilder private var readout: some View {
        if let p = balance.points.first(where: { $0.id == picked }) {
            Text("\(p.id) \(kg(p.weight)), index \(fixed2(p.index))").font(.subheadline.weight(.medium).monospacedDigit()).foregroundStyle(.secondary).padding(.horizontal, 12)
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
            c.fill(dot, with: .color(on ? color : .base))
            c.stroke(dot, with: .color(on ? .base : color), lineWidth: 2.5)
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

struct WeightList: View {
    let balance: Balance

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "Weights")
            ForEach(balance.points) { p in
                if p.id != "ZFW" { Line() }
                WeightRow(point: p)
            }
        }
    }
}

struct WeightRow: View {
    let point: WeightPoint

    var body: some View {
        let p = point
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(p.name)
                Text(p.weight > p.limit ? "\(kg(p.weight - p.limit)) over \(num(p.limit))" : "\(kg(p.limit - p.weight)) left of \(num(p.limit))").font(note).foregroundStyle(quiet)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(kg(p.weight)).font(.title3.weight(.semibold).monospacedDigit())
                Text("Index \(fixed2(p.index))\(p.inside ? "" : ", outside")").font(note).foregroundStyle(quiet)
            }
        }
        .foregroundStyle(p.fine ? Color.primary : Color.white)
        .row(alert: !p.fine)
        .accessibilityElement(children: .combine)
    }

    private var note: Font { .footnote.weight(point.fine ? .regular : .semibold).monospacedDigit() }
    private var quiet: Color { point.fine ? Color.secondary : Color.white }
}

struct AvailableList: View {
    let balance: Balance
    @State private var open = false

    var body: some View {
        let b = balance
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "Available today")
            line("Max payload", kg(b.maxPayload)).row()
            Line()
            DisclosureGroup(isExpanded: $open) {
                VStack(spacing: 8) {
                    part("Tank capacity", b.tankCapacity, b.fuelLimit == .tank)
                    part("MTOW − ZFW", b.maxFuelByMTOW, b.fuelLimit == .mtow)
                    part("MLW + trip − ZFW", b.maxFuelByMLW, b.fuelLimit == .mlw)
                }
                .padding(.top, 10)
            } label: {
                line("Max fuel", kg(b.maxFuel), note: "Limited by " + (b.fuelLimit == .tank ? "tank capacity" : b.fuelLimit.rawValue))
            }
            .tint(Color.secondary)
            .row()
            Line()
            line("Corrected DOW", kg(b.dowCorrected)).row()
            Line()
            line("Corrected DOI", fixed2(b.doiCorrected)).row()
        }
    }

    private func line(_ title: String, _ value: String, note: String? = nil) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 8)
            Text(value).font(.title3.weight(.semibold).monospacedDigit())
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
            VStack(spacing: 0) {
                ResultHero(balance: balance)
                VStack(spacing: 0) {
                    EnvelopeSection(balance: balance)
                    WeightList(balance: balance)
                    AvailableList(balance: balance)
                }
                .padding(.horizontal, 8).padding(.bottom, 20)
            }
        }
        .background(Color.base)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
    }
}

/// iPad: the answer always in view on top, inputs and result side by side below.
struct PadView: View {
    @Binding var flight: Flight
    let balance: Balance
    let bar: TopBar
    @FocusState private var focus: Field?

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ResultHero(balance: balance, wide: true)
            GeometryReader { geo in
                HStack(alignment: .top, spacing: 0) {
                    ScrollView { InputList(flight: $flight, balance: balance, focus: $focus).padding(.horizontal, 8) }
                        .scrollDismissesKeyboard(.interactively)
                        .frame(width: min(440, max(330, geo.size.width * 0.44)))
                    Divider().ignoresSafeArea(edges: .bottom)
                    ScrollView { results(wide: geo.size.width > 1000).padding(.horizontal, 8).padding(.bottom, 20) }
                }
                .scrollIndicators(.hidden)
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
        if wide {
            HStack(alignment: .top, spacing: 12) {
                EnvelopeSection(balance: balance, height: 380)
                VStack(spacing: 0) { WeightList(balance: balance); AvailableList(balance: balance) }
            }
        } else {
            VStack(spacing: 0) {
                EnvelopeSection(balance: balance, height: 320)
                WeightList(balance: balance)
                AvailableList(balance: balance)
            }
        }
    }
}
