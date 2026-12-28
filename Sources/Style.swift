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

/// An aircraft balanced on a point, cut into bands like the Ma paie tail fin. Same mark as the app icon.
struct Logo: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 174
            let mark = Path { p in
                p.addLines([CGPoint(x: 167, y: 54), CGPoint(x: 200, y: 54), CGPoint(x: 195, y: 102), CGPoint(x: 132, y: 102)])
                p.closeSubpath()
                p.move(to: CGPoint(x: 72, y: 121))
                p.addLine(to: CGPoint(x: 211, y: 121))
                p.addCurve(to: CGPoint(x: 166, y: 149), control1: CGPoint(x: 200, y: 138), control2: CGPoint(x: 186, y: 149))
                p.addLine(to: CGPoint(x: 72, y: 149))
                p.addCurve(to: CGPoint(x: 43, y: 138), control1: CGPoint(x: 54, y: 149), control2: CGPoint(x: 43, y: 144))
                p.addCurve(to: CGPoint(x: 72, y: 121), control1: CGPoint(x: 43, y: 130), control2: CGPoint(x: 56, y: 121))
                p.closeSubpath()
                p.addLines([CGPoint(x: 119, y: 168), CGPoint(x: 156, y: 205), CGPoint(x: 82, y: 205)])
                p.closeSubpath()
            }
            .applying(CGAffineTransform(scaleX: s, y: s).translatedBy(x: -40, y: -51))
            ZStack {
                mark.fill(.white)
                mark.stroke(.white, style: StrokeStyle(lineWidth: 6 * s, lineJoin: .round))
            }
        }
        .aspectRatio(174 / 157, contentMode: .fit)
        .accessibilityHidden(true)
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
