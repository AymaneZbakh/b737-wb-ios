import SwiftUI

struct WeightPoint: Identifiable {
    let id: String, name: String
    let weight: Int, limit: Int
    let index: Double
    let ok: Bool, inside: Bool
    var today = false

    var fine: Bool { ok && inside }
}

extension Balance {
    /// Takeoff is measured against today's limit, not MTOW.
    var points: [WeightPoint] {
        [WeightPoint(id: "ZFW", name: "Zero fuel", weight: zfw, limit: flight.mzfw, index: zfwIndex, ok: zfwOk, inside: zfwInside),
         WeightPoint(id: "TOW", name: "Takeoff", weight: tow, limit: limit, index: towIndex, ok: towOk && room >= 0, inside: towInside, today: true),
         WeightPoint(id: "LW", name: "Landing", weight: lw, limit: flight.mlw, index: lwIndex, ok: lwOk, inside: lwInside)]
    }
}

/// The chart with its three weights below. Tapping a weight shows the index range allowed at that weight.
struct EnvelopeCard: View {
    let balance: Balance
    var height: CGFloat = 300
    @State private var picked = "TOW"

    var body: some View {
        let points = balance.points
        let point = points.first { $0.id == picked } ?? points[1]
        Card {
            header(point)
            EnvelopeChart(balance: balance, picked: $picked).frame(height: height).padding(.horizontal, 12).padding(.vertical, 10)
            ForEach(points) { p in
                Line()
                Button { picked = p.id } label: { WeightRow(point: p, on: p.id == picked) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(p.id == picked ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
    }

    private func header(_ p: WeightPoint) -> some View {
        let allowed = balance.allowedIndex(at: p.weight)
        let range = String(format: "%.1f to %.1f at %@", allowed.low, allowed.high, kg(p.weight))
        return VStack(alignment: .leading, spacing: 1) {
            Text("\(p.name) index").foregroundStyle(.secondary)
            Text(fixed2(p.index)).font(.system(size: 36, weight: .bold)).contentTransition(.numericText())
                .foregroundStyle(p.inside ? Color.primary : Color.brandText)
            Text((p.inside ? "Allowed: " : "Outside the envelope. Allowed: ") + range)
                .font(.footnote.weight(p.inside ? .regular : .semibold))
                .foregroundStyle(p.inside ? Color.secondary : Color.brandText)
        }
        .padding(.horizontal, 18).padding(.top, 18)
        .accessibilityElement(children: .combine)
    }
}

struct WeightRow: View {
    let point: WeightPoint
    let on: Bool

    var body: some View {
        let p = point
        HStack(spacing: 12) {
            Image(systemName: on ? "circle.inset.filled" : "circle").foregroundStyle(p.fine ? (on ? Color.primary : Color.secondary) : Color.white).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(p.name)
                Text((p.weight > p.limit ? "\(kg(p.weight - p.limit)) over " : "\(kg(p.limit - p.weight)) left of ") + num(p.limit) + (p.today ? " today" : "")).font(note).foregroundStyle(quiet)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(kg(p.weight)).font(.headline.monospacedDigit())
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

struct EnvelopeChart: View {
    let balance: Balance
    @Binding var picked: String

    /// Turns index and weight into places on screen. Zooms to the envelope, and further out only if a weight lies outside it.
    private struct Plot {
        let size: CGSize
        let left: CGFloat = 34, right: CGFloat = 2, top: CGFloat = 8, bottom: CGFloat = 22
        let x0: Double, x1: Double, y0: Double, y1: Double

        init(size: CGSize, balance: Balance) {
            self.size = size
            let env = balance.envelope, points = balance.points
            let low = env.map(\.minIndex).min() ?? 30, high = env.map(\.maxIndex).max() ?? 85
            let light = Double(env.first?.weight ?? 40_000), heavy = Double(env.last?.weight ?? 80_000)
            let indexes = points.map(\.index), weights = points.map { Double($0.weight) }
            x0 = max(low - 60, min(low, indexes.min() ?? low) - 10)
            x1 = min(high + 60, max(high + 14, (indexes.max() ?? high) + 8))
            y0 = max(0, min(light, weights.min() ?? light) - 2_000)
            y1 = min(heavy * 1.5, max(heavy, weights.max() ?? heavy) + 2_500)
        }

        func x(_ index: Double) -> CGFloat {
            let part = (min(x1, max(x0, index)) - x0) / (x1 - x0)
            return left + CGFloat(part) * (size.width - left - right)
        }

        func y(_ weight: Double) -> CGFloat {
            let part = (y1 - min(y1, max(y0, weight))) / (y1 - y0)
            return top + CGFloat(part) * (size.height - top - bottom)
        }

        /// A round step that gives at most `count` lines.
        static func step(_ span: Double, count: Double) -> Double {
            [5, 10, 20, 50, 100, 200, 500, 1_000, 2_000, 5_000].first { span / $0 <= count } ?? 10_000
        }
    }

    var body: some View {
        GeometryReader { geo in
            let plot = Plot(size: geo.size, balance: balance)
            ZStack {
                Canvas { context, _ in draw(context, plot) }
                ForEach(balance.points) { p in
                    Color.clear.frame(width: 40, height: 28).contentShape(Rectangle())
                        .onTapGesture { picked = p.id }
                        .position(x: plot.x(p.index), y: plot.y(Double(p.weight)))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func draw(_ c: GraphicsContext, _ plot: Plot) {
        let w = plot.size.width, h = plot.size.height, b = balance
        let points = b.points
        let spots = points.map { CGPoint(x: plot.x($0.index), y: plot.y(Double($0.weight))) }

        // Words are placed first, so that no line is drawn through them.
        var lines = c
        var words: [(text: GraphicsContext.ResolvedText, box: CGRect)] = []
        func word(_ s: String, _ at: CGPoint, _ side: UnitPoint, size: CGFloat = 11, weight: Font.Weight = .regular, color: Color = .secondary) {
            let text = c.resolve(Text(s).font(.system(size: size, weight: weight)).foregroundStyle(color))
            let m = text.measure(in: plot.size)
            let box = CGRect(x: at.x - m.width * side.x, y: at.y - m.height * side.y, width: m.width, height: m.height)
            words.append((text, box))
            lines.clip(to: Path(box.insetBy(dx: -3, dy: 0)), options: .inverse)
        }
        func across(_ y: CGFloat) -> Path { Path { $0.move(to: CGPoint(x: plot.left, y: y)); $0.addLine(to: CGPoint(x: w, y: y)) } }
        func edges(_ weight: Int) -> (CGFloat, CGFloat) {
            let r = Balance.range(b.envelope, at: weight)
            return (plot.x(r.lowerBound), plot.x(r.upperBound))
        }

        let heights = Dictionary(uniqueKeysWithValues: spread(zip(points, spots).map { ($0.id, $1.y) }, gap: 15))
        for (p, at) in zip(points, spots) {
            word(p.id, CGPoint(x: at.x + 13, y: heights[p.id] ?? at.y), .leading, size: 12, weight: .semibold, color: .primary)
        }

        // Outside the envelope: the limits, and the index range allowed at the weight that is picked.
        let chosen = points.first { $0.id == picked } ?? points[1]
        let level = plot.y(Double(chosen.weight)), ends = edges(chosen.weight), allowed = b.allowedIndex(at: chosen.weight)
        let today = plot.y(Double(b.limit))
        let left = Dictionary(uniqueKeysWithValues: spread([("low", level), ("today", today)], gap: 14))
        word(String(format: "%.1f", allowed.low), CGPoint(x: ends.0 - 8, y: left["low"] ?? level), .trailing, weight: .semibold, color: .primary)
        word("Today", CGPoint(x: edges(b.limit).0 - 8, y: left["today"] ?? today), .trailing, weight: .semibold, color: .brandText)
        let limits = [("MTOW", b.flight.mtow), ("MLW", b.flight.mlw), ("MZFW", b.flight.mzfw)]
        let right = Dictionary(uniqueKeysWithValues: spread(limits.map { ($0.0, plot.y(Double($0.1))) } + [("high", level)], gap: 13))
        for (name, weight) in limits { word(name, CGPoint(x: edges(weight).1 + 8, y: right[name] ?? 0), .leading) }
        word(String(format: "%.1f", allowed.high), CGPoint(x: ends.1 + 8, y: right["high"] ?? level), .leading, weight: .semibold, color: .primary)

        // Scale
        let tons = Plot.step((plot.y1 - plot.y0) / 1_000, count: 6)
        for t in stride(from: (plot.y0 / 1_000 / tons).rounded(.up) * tons, through: plot.y1 / 1_000, by: tons) {
            let y = plot.y(t * 1_000)
            word("\(Int(t)) t", CGPoint(x: plot.left - 7, y: y), .trailing)
            lines.stroke(across(y), with: .color(.primary.opacity(0.07)), lineWidth: 1)
        }
        let units = Plot.step(plot.x1 - plot.x0, count: 8)
        for i in stride(from: (plot.x0 / units).rounded(.up) * units, through: plot.x1 - 3, by: units) where plot.x(i) > plot.left + 14 {
            word("\(Int(i))", CGPoint(x: plot.x(i), y: h), .bottom)
        }
        word("Index", CGPoint(x: 0, y: h), .bottomLeading)

        // Envelope: the part usable today is stronger than the part above today's limit.
        var shape = Path()
        shape.addLines(b.envelope.map { CGPoint(x: plot.x($0.minIndex), y: plot.y(Double($0.weight))) }
                       + b.envelope.reversed().map { CGPoint(x: plot.x($0.maxIndex), y: plot.y(Double($0.weight))) })
        shape.closeSubpath()
        c.fill(shape, with: .color(.primary.opacity(0.05)))
        var usable = c
        usable.clip(to: Path(CGRect(x: 0, y: today, width: w, height: max(0, h - today))))
        usable.fill(shape, with: .color(.primary.opacity(0.1)))
        var inside = lines
        inside.clip(to: shape)
        for (_, weight) in limits { inside.stroke(across(plot.y(Double(weight))), with: .color(.primary.opacity(0.28)), lineWidth: 1) }
        inside.stroke(across(today), with: .color(.brandText), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        c.stroke(shape, with: .color(.primary.opacity(0.8)), style: StrokeStyle(lineWidth: 2, lineJoin: .round))

        inside.stroke(across(level), with: .color(.primary.opacity(0.75)), lineWidth: 1.5)
        for x in [ends.0, ends.1] { c.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: level - 3.5, width: 7, height: 7)), with: .color(.primary)) }

        // Fuel line and weights. Weights with a problem go last, so they are never hidden behind another one.
        let marks = Array(zip(points, spots))
        c.stroke(Path { $0.addLines(marks.sorted { $0.0.weight < $1.0.weight }.map(\.1)) }, with: .color(.primary), lineWidth: 2.5)
        for (p, at) in marks.filter({ $0.0.fine }) + marks.filter({ !$0.0.fine }) {
            let r: CGFloat = p.id == picked ? 7 : 4.5
            let dot = Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
            c.stroke(dot, with: .color(.card), lineWidth: 5)
            c.fill(dot, with: .color(p.fine ? .primary : .brandText))
        }
        for item in words { c.draw(item.text, in: item.box) }
    }

    /// Moves labels apart so they never overlap.
    private func spread(_ items: [(String, CGFloat)], gap: CGFloat) -> [(String, CGFloat)] {
        var out = items.sorted { $0.1 < $1.1 }
        for i in out.indices.dropFirst() { out[i].1 = max(out[i].1, out[i - 1].1 + gap) }
        return out
    }
}
