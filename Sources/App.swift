import SwiftUI

@main
struct B737WBApp: App {
    init() { Probe.start() }
    var body: some Scene {
        WindowGroup { if Probe.scene.isEmpty { RootView() } else { PlainPage() } }
    }
}

/// iPadOS shows its number keys as a small pad next to the field; the iPhone's keyboard is the usual one.
@MainActor let isPad = UIDevice.current.userInterfaceIdiom == .pad

enum Page: String { case inputs, result }

enum Appearance: String, CaseIterable {
    case auto, light, dark
    var scheme: ColorScheme? { self == .auto ? nil : self == .dark ? .dark : .light }
}

struct Toast: Equatable {
    var text: String
    var undo: Flight?
}

struct RootView: View {
    @State private var flight = Flight.saved()
    @State private var page = Page(rawValue: UserDefaults.standard.string(forKey: "page") ?? "") ?? .inputs
    @State private var toast: Toast?
    @State private var showSettings = false
    @AppStorage("appearance") private var appearance = Appearance.auto
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        let balance = Balance(flight)
        content(balance)
        .tint(Color.brandText)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .preferredColorScheme(appearance.scheme)
        .overlay(alignment: .top) { toastView }
        .sheet(isPresented: $showSettings) {
            SettingsView(balance: balance, appearance: $appearance, copy: { copy(balance) }, reset: reset)
        }
        .sensoryFeedback(trigger: balance.status) { _, new in feedback(for: new) }
        .onChange(of: flight) { flight.save() }
        // iPhone: select the whole number when a field is tapped, so typing replaces it.
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
            guard !isPad || (Probe.old && Probe.off & 2 == 0), let field = note.object as? UITextField else { return }
            DispatchQueue.main.async { Probe.log("selectAll"); field.selectAll(nil) }
        }
        .task(id: toast) {
            guard let shown = toast else { return }
            try? await Task.sleep(for: .seconds(shown.undo == nil ? 2.5 : 7))
            if !Task.isCancelled { withAnimation(.snappy) { toast = nil } }
        }
    }

    @ViewBuilder private func content(_ balance: Balance) -> some View {
        if width == .regular && isPad {
            PadView(flight: $flight, balance: balance, bar: bar)
        } else {
            TabView(selection: $page) {
                InputsPage(flight: $flight, balance: balance, bar: bar) { page = .result }
                    .tabItem { Label("Inputs", systemImage: "slider.horizontal.3") }
                    .tag(Page.inputs)
                ResultPage(balance: balance, bar: bar)
                    .tabItem { Label("Result", systemImage: "scalemass") }
                    .tag(Page.result)
            }
        }
    }

    private func feedback(for status: Balance.Status) -> SensoryFeedback {
        switch status {
        case .ok: .success
        case .caution: .warning
        case .over: .error
        }
    }

    private var bar: TopBar {
        TopBar(type: $flight.aircraftType) { showSettings = true }
    }

    private func copy(_ balance: Balance) {
        UIPasteboard.general.string = balance.summary()
        withAnimation(.bouncy) { toast = Toast(text: "Summary copied") }
    }

    private func reset() {
        let before = flight
        withAnimation(.bouncy) {
            flight = Flight()
            toast = Toast(text: "Reset to defaults", undo: before)
        }
    }

    @ViewBuilder private var toastView: some View {
        if let toast {
            HStack(spacing: 16) {
                Text(toast.text)
                if let before = toast.undo {
                    Button("Undo") {
                        withAnimation(.snappy) { flight = before; self.toast = nil }
                    }
                    .foregroundStyle(Color.brandText)
                }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 20).padding(.vertical, 13)
            .glass(Capsule())
            .padding(.top, 66)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

// MARK: Saving

extension Flight {
    private static let key = "flight"

    static func saved() -> Flight {
        #if DEBUG
        // Used for the build's automatic screenshots: -demo over
        switch UserDefaults.standard.string(forKey: "demo") {
        case "ok": return Flight()
        case "over":
            var f = Flight()
            f.payload = 22_300
            f.tof = 7_000
            f.extraCabinCrew = 1
            return f
        default: break
        }
        #endif
        guard let data = UserDefaults.standard.data(forKey: key), let flight = try? JSONDecoder().decode(Flight.self, from: data) else { return Flight() }
        return flight
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}
