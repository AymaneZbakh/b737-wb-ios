import SwiftUI

extension Color {
    private static func pair(_ light: Int, _ dark: Int) -> Color {
        func color(_ hex: Int) -> UIColor {
            UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { color($0.userInterfaceStyle == .dark ? dark : light) })
    }

    static let brand = pair(0xC8102E, 0xC8102E)
    /// Red that stays readable as text on both light and dark cards.
    static let brandText = pair(0xC8102E, 0xFF6B78)
    static let base = pair(0xF2F2F7, 0x000000)
    static let card = pair(0xFFFFFF, 0x1C1C1E)
    static let tile = pair(0xECECF0, 0x363638)
    // What the takeoff weight is made of. Checked to stay distinct for colour-blind readers.
    static let aircraft = pair(0x6E6E73, 0x8E8E93)
    static let payload = pair(0x1F6FCB, 0x3B87E0)
    static let fuel = pair(0xB87700, 0xC98A0C)
}

extension View {
    /// Apple's Liquid Glass on iOS 26 and later, a frosted material before that.
    @ViewBuilder func glass<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint { shape.fill(tint) }
                    shape.stroke(Color.primary.opacity(0.12), lineWidth: 1)
                }
            }
        }
    }

    /// Keeps a bar above scrolling content, which fades out under it.
    func pinnedBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        calmEdges().modifier(FloatingBar(edge: .top, bar: bar()))
    }

    /// Keeps the live result above the tab bar or the keyboard.
    func floatingFooter<Footer: View>(@ViewBuilder _ footer: () -> Footer) -> some View {
        modifier(FloatingBar(edge: .bottom, bar: footer()))
    }

    /// iOS turns its own edge effect dark when something red scrolls under it, even in light mode. The app draws the top fade itself.
    @ViewBuilder private func calmEdges() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectHidden(true, for: .top).scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            self
        }
    }

    /// One line of a card, solid red when something is wrong.
    func row(alert: Bool = false) -> some View {
        padding(.horizontal, 16).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background { if alert { Color.brand } }
            .contentShape(Rectangle())
    }
}

private struct FloatingBar<Bar: View>: ViewModifier {
    let edge: VerticalEdge
    let bar: Bar
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: edge, spacing: 0) {
            // Always in the page's own light or dark look, whatever scrolls underneath.
            bar.background { EdgeFade(edge: edge) }.environment(\.colorScheme, scheme)
        }
    }
}

/// Lets content melt into the page as it slides under a bar, with Ma Paie's measured fade: solid from the edge of the
/// screen to just inside the bar, then clearing slowly at first and faster towards the page, until 15 points past the bar.
struct EdgeFade: View {
    let edge: VerticalEdge

    private static let stops: [Gradient.Stop] = (0...8).map { step in
        let t = Double(step) / 8
        return Gradient.Stop(color: Color.base.opacity(1 - pow(t, 1.5)), location: t)
    }

    var body: some View {
        let top = edge == .top
        VStack(spacing: 0) {
            if top { Color.base }
            LinearGradient(stops: Self.stops, startPoint: top ? .top : .bottom, endPoint: top ? .bottom : .top).frame(height: 61)
            if !top { Color.base }
        }
        .padding(top ? .bottom : .top, -15)
        .ignoresSafeArea(edges: top ? [.top, .horizontal] : [.bottom, .horizontal])
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// Hairline between two lines of a card.
struct Line: View {
    var body: some View { Divider().padding(.horizontal, 16) }
}

/// Big title above a card, with an optional note in red on the right.
struct Heading: View {
    let title: String
    var note = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if !note.isEmpty { Text(note).font(.subheadline.weight(.semibold)).foregroundStyle(Color.brandText) }
        }
        .padding(.horizontal, 4).padding(.top, 26).padding(.bottom, 10)
    }
}

struct BigNumber: View {
    let value: Int
    var size: CGFloat = 46

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(num(value)).font(.system(size: size, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
            Text("kg").font(size > 36 ? .headline : .subheadline.weight(.semibold))
        }
    }
}

/// The app icon as a tile: a balance, cut into bands like the Ma Paie tail fin.
struct LogoTile: View {
    var size: CGFloat = 42

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(Color.brand)
            .overlay { Logo().frame(width: size * 0.7) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct Logo: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 180
            let mark = Self.mark.applying(CGAffineTransform(scaleX: s, y: s).translatedBy(x: -38, y: -52))
            ZStack {
                mark.fill(.white)
                mark.stroke(.white, style: StrokeStyle(lineWidth: 6 * s, lineJoin: .round))
            }
        }
        .aspectRatio(180 / 159, contentMode: .fit)
    }

    private static let mark = Path { p in
        func shape(_ xy: [CGFloat]) {
            p.addLines(stride(from: 0, to: xy.count, by: 2).map { CGPoint(x: xy[$0], y: xy[$0 + 1]) })
            p.closeSubpath()
        }
        shape([43, 72, 115, 72, 122, 55, 134, 55, 141, 72, 213, 72, 213, 85, 43, 85])
        shape([123, 106, 133, 106, 136, 181, 120, 181])
        shape([92, 200, 164, 200, 170, 208, 86, 208])
        for x in [72, 184] as [CGFloat] {
            shape([x, 106, x + 23, 144, x - 23, 144])
            p.move(to: CGPoint(x: x + 31, y: 162))
            p.addCurve(to: CGPoint(x: x, y: 187), control1: CGPoint(x: x + 31, y: 175.8), control2: CGPoint(x: x + 17.1, y: 187))
            p.addCurve(to: CGPoint(x: x - 31, y: 162), control1: CGPoint(x: x - 17.1, y: 187), control2: CGPoint(x: x - 31, y: 175.8))
            p.closeSubpath()
        }
    }
}

/// A two-way switch: a lens sliding inside a glass capsule, like the tab bar.
struct GlassSwitch<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: (Value) -> String
    @Namespace private var space

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let on = option == selection
                Button {
                    withAnimation(.bouncy(duration: 0.4)) { selection = option }
                } label: {
                    Text(title(option))
                        .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(on ? Color.brandText : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background {
                    if on { Capsule().fill(Color.primary.opacity(0.1)).matchedGeometryEffect(id: "lens", in: space) }
                }
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .glass(Capsule(), interactive: true)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
