import SwiftUI

extension Color {
    private static func pair(_ light: UIColor, _ dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    static let brand = Color(red: 200 / 255, green: 16 / 255, blue: 46 / 255)
    /// Red that stays readable as text on both white and black.
    static let brandText = pair(UIColor(red: 200 / 255, green: 16 / 255, blue: 46 / 255, alpha: 1), UIColor(red: 1, green: 0.42, blue: 0.47, alpha: 1))
    static let base = pair(.white, .black)
    static let tile = pair(UIColor(white: 0.945, alpha: 1), UIColor(white: 0.16, alpha: 1))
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
                    shape.stroke(.white.opacity(0.3), lineWidth: 1)
                }
            }
        }
    }

    /// One line of a list: solid red when something is wrong, grey while it is being edited.
    func row(alert: Bool = false, editing: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background { if alert { shape.fill(Color.brand) } else if editing { shape.fill(Color.tile) } }
            .overlay { if alert && editing { shape.strokeBorder(Color.primary, lineWidth: 2) } }
    }
}

/// Hairline between two lines of a list.
struct Line: View {
    var body: some View { Divider().padding(.horizontal, 12) }
}

struct Heading: View {
    let title: String

    var body: some View {
        Text(title).font(.title3.weight(.bold)).padding(.horizontal, 12).padding(.top, 20).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
    }
}

/// A balance, cut into bands like the Ma paie tail fin. Same mark as the app icon.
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
        .accessibilityHidden(true)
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

/// Solid red band under the top bar, edge to edge.
struct Band<Content: View>: View {
    /// Keeps the red going when the page is pulled down.
    var pulls = true
    @ViewBuilder var content: Content

    var body: some View {
        content
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 18)
            .background(Color.brand, ignoresSafeAreaEdges: .horizontal)
            .background(alignment: .top) {
                if pulls { Color.brand.ignoresSafeArea(edges: .horizontal).frame(height: 900).offset(y: -899) }
            }
            .environment(\.colorScheme, .dark)
    }
}

/// A two-way switch: a white lens sliding inside a glass capsule.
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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? Color.brand : Color.white)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background {
                    if on { Capsule().fill(.white).matchedGeometryEffect(id: "lens", in: space) }
                }
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .glass(Capsule(), interactive: true)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
