import SwiftUI
import UniformTypeIdentifiers

struct CSVFile: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { (file: CSVFile) in Data(file.text.utf8) }
            .suggestedFileName("b737_weight_balance_report.csv")
    }
}

/// Logo, name and menu. Always black, so the white status bar stays readable.
struct TopBar: View {
    let balance: Balance
    @Binding var appearance: Appearance
    let copy: () -> Void
    let reset: () -> Void
    var type: Binding<AircraftType>?

    var body: some View {
        HStack(spacing: 11) {
            Logo().frame(height: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text("B737 W&B").font(.title3.weight(.bold))
                Text("Royal Air Maroc").font(.caption).foregroundStyle(.white.opacity(0.75))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let type {
                GlassSwitch(options: AircraftType.allCases, selection: type) { $0.rawValue }
                    .frame(width: 170)
                    .accessibilityLabel("Aircraft type")
            }
            menu
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background { Color.black.ignoresSafeArea(edges: [.top, .horizontal]) }
        .environment(\.colorScheme, .dark)
    }

    private var menu: some View {
        Menu {
            ShareLink(item: balance.summary()) { Label("Share summary", systemImage: "square.and.arrow.up") }
            Button(action: copy) { Label("Copy summary", systemImage: "doc.on.doc") }
            ShareLink(item: CSVFile(text: balance.csv()), preview: SharePreview("B737 weight and balance report")) {
                Label("Export CSV", systemImage: "tablecells")
            }
            Picker("Appearance", selection: $appearance) {
                Label("Automatic", systemImage: "circle.lefthalf.filled").tag(Appearance.auto)
                Label("Light", systemImage: "sun.max").tag(Appearance.light)
                Label("Dark", systemImage: "moon").tag(Appearance.dark)
            }
            .pickerStyle(.menu)
            Divider()
            Button(role: .destructive, action: reset) { Label("Reset to defaults", systemImage: "arrow.counterclockwise") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .glass(Circle(), interactive: true)
        }
        .foregroundStyle(.white)
        .accessibilityLabel("Share and settings")
    }
}
