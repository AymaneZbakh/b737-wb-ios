import SwiftUI

extension Color {
    private static func pair(_ light: UIColor, _ dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    static let brand = Color(red: 0.8, green: 0, blue: 0.098)
    /// Red that stays readable as text on both white and black.
    static let brandText = pair(UIColor(red: 0.76, green: 0, blue: 0.094, alpha: 1), UIColor(red: 1, green: 0.35, blue: 0.39, alpha: 1))
    static let base = pair(UIColor(white: 0.945, alpha: 1), .black)
    static let card = pair(.white, UIColor(white: 0.11, alpha: 1))
    static let tile = pair(UIColor(white: 0.945, alpha: 1), UIColor(white: 0.18, alpha: 1))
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

    func card() -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// The weight and balance envelope with a centre of gravity point. Same mark as the app icon.
struct Logo: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, line = w * 0.075
            let envelope = Path { p in
                p.move(to: CGPoint(x: line, y: h - line))
                p.addLine(to: CGPoint(x: w * 0.19, y: line))
                p.addLine(to: CGPoint(x: w - line, y: line))
                p.addLine(to: CGPoint(x: w * 0.74, y: h - line))
                p.closeSubpath()
            }
            ZStack {
                envelope.fill(.white.opacity(0.2))
                envelope.stroke(.white, style: StrokeStyle(lineWidth: line, lineJoin: .round))
                Circle().fill(.white).frame(width: w * 0.4).position(x: w * 0.49, y: h * 0.5)
                Circle().fill(Color.brand).frame(width: w * 0.26).position(x: w * 0.49, y: h * 0.5)
            }
        }
        .aspectRatio(1.05, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Black panel with a red glow. Turns red when a limit is exceeded, blending into the black top bar on iPhone.
struct Panel: View {
    var alarm = false
    var bleed = false

    private let bright = Color(red: 0.84, green: 0, blue: 0.11), deep = Color(red: 0.6, green: 0, blue: 0.07)

    var body: some View {
        ZStack {
            Color.black
            if alarm {
                LinearGradient(colors: bleed ? [.black, bright, bright, deep] : [bright, deep], startPoint: .top, endPoint: .bottom)
            } else {
                EllipticalGradient(colors: [Color.brand, Color.brand.opacity(0.4), .clear], center: .bottomTrailing, startRadiusFraction: 0, endRadiusFraction: 0.95)
            }
        }
    }
}

/// Holds the headline content: edge to edge on iPhone, a rounded card on iPad.
struct Hero<Content: View>: View {
    var alarm = false
    var bleed: Bool
    @ViewBuilder var content: Content

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: bleed ? 0 : 28, bottomLeadingRadius: 32, bottomTrailingRadius: 32, topTrailingRadius: bleed ? 0 : 28, style: .continuous)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, bleed ? 8 : 20)
            .padding(.bottom, 20)
            .background { Panel(alarm: alarm, bleed: bleed).clipShape(shape) }
            .background(alignment: .top) {
                // Keeps the black going when the page is pulled down.
                if bleed { Color.black.frame(height: 900).offset(y: -899) }
            }
            .environment(\.colorScheme, .dark)
    }
}

/// A two-way switch: a red lens sliding inside a glass capsule.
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
                        .foregroundStyle(on ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background {
                    if on { Capsule().fill(Color.brand).matchedGeometryEffect(id: "lens", in: space) }
                }
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .glass(Capsule(), interactive: true)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
