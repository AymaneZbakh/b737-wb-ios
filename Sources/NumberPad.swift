import SwiftUI

/// The iPad has no numbers-only keyboard, so the app brings its own. The system keyboard never opens there.
@MainActor @Observable final class NumberPad {
    static let needed = UIDevice.current.userInterfaceIdiom == .pad
    static var separator: String { Locale.current.decimalSeparator ?? "." }

    private(set) var field: Field?
    private(set) var title = ""
    private(set) var decimal = false
    private(set) var text = ""
    /// The number is selected when the pad opens: the first key replaces it.
    private(set) var selected = false
    @ObservationIgnored private var write: (Double) -> Void = { _ in }

    func open(_ field: Field, title: String, decimal: Bool, text: String, write: @escaping (Double) -> Void) {
        self.field = field
        self.title = title
        self.decimal = decimal
        self.text = text
        self.write = write
        selected = !text.isEmpty
    }

    func close() { field = nil }

    func type(_ key: String) {
        var next = selected ? "" : text
        if key == Self.separator {
            guard decimal, !next.contains(key) else { return }
            next = next.isEmpty ? "0" + key : next + key
        } else {
            next = next == "0" ? key : next + key
        }
        guard next.count <= 7 else { return }
        change(to: next)
    }

    func delete() { change(to: selected ? "" : String(text.dropLast())) }

    private func change(to next: String) {
        selected = false
        text = next
        write(parseNumber(next, decimal: decimal))
    }
}

struct NumberPadView: View {
    let pad: NumberPad

    var body: some View {
        VStack(spacing: 8) {
            Text(pad.title).font(.headline).frame(height: 30)
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]], id: \.self) { keys in
                HStack(spacing: 8) { ForEach(keys, id: \.self) { digit($0) } }
            }
            HStack(spacing: 8) {
                if pad.decimal { digit(NumberPad.separator) } else { Color.clear.frame(height: 54) }
                digit("0")
                key { pad.delete() } label: { Image(systemName: "delete.left") }.accessibilityLabel("Delete")
            }
            Button(action: close) {
                Text("Done").font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 50)
                    .background(Color.brand, in: Capsule()).contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(16)
        .frame(width: 280)
        .background { HardwareKeys(pad: pad, done: close) }
        .glass(RoundedRectangle(cornerRadius: 32, style: .continuous), tint: .card.opacity(0.75))
        .shadow(color: .black.opacity(0.18), radius: 24, y: 8)
    }

    private func close() { withAnimation(.snappy(duration: 0.25)) { pad.close() } }

    private func digit(_ number: String) -> some View { key { pad.type(number) } label: { Text(number) } }

    private func key<Label: View>(action: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label().font(.title2.weight(.medium)).frame(maxWidth: .infinity, minHeight: 54)
                .background(Color.tile, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Lets a keyboard attached to the iPad type into the pad.
private struct HardwareKeys: View {
    let pad: NumberPad
    let done: () -> Void
    @FocusState private var listening: Bool

    var body: some View {
        Color.clear
            .focusable()
            .focusEffectDisabled()
            .focused($listening)
            .onAppear { listening = true }
            .onKeyPress(characters: .decimalDigits) { press in pad.type(press.characters); return .handled }
            .onKeyPress(characters: CharacterSet(charactersIn: ".,")) { _ in pad.type(NumberPad.separator); return .handled }
            .onKeyPress(.delete) { pad.delete(); return .handled }
            .onKeyPress(.return) { done(); return .handled }
            .accessibilityHidden(true)
    }
}
