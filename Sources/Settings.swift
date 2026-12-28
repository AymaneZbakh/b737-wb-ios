import SwiftUI
import UniformTypeIdentifiers

struct CSVFile: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { (file: CSVFile) in Data(file.text.utf8) }
            .suggestedFileName("b737_weight_balance_report.csv")
    }
}

struct SettingsView: View {
    let balance: Balance
    @Binding var appearance: Appearance
    let copy: () -> Void
    let reset: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    look
                    report
                    Heading(title: "About")
                    about
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color.base)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Close") { dismiss() } }
            }
        }
        .tint(Color.brandText)
        // An open sheet ignores a change back to nil, so Automatic asks for the phone's own setting by name.
        .preferredColorScheme(appearance.scheme ?? (UIScreen.main.traitCollection.userInterfaceStyle == .dark ? .dark : .light))
    }

    @ViewBuilder private var look: some View {
        Heading(title: "Appearance")
        Card {
            Picker("Appearance", selection: $appearance) {
                Text("Automatic").tag(Appearance.auto)
                Text("Light").tag(Appearance.light)
                Text("Dark").tag(Appearance.dark)
            }
            .pickerStyle(.segmented)
            .row()
        }
    }

    @ViewBuilder private var report: some View {
        Heading(title: "This flight")
        Card {
            ShareLink(item: balance.summary()) { line("Share summary", "square.and.arrow.up") }
            Line()
            Button { dismiss(); copy() } label: { line("Copy summary", "doc.on.doc") }
            Line()
            ShareLink(item: CSVFile(text: balance.csv()), preview: SharePreview("B737 weight and balance report")) { line("Export CSV", "tablecells") }
            Line()
            Button(role: .destructive) { dismiss(); reset() } label: { line("Reset to defaults", "arrow.counterclockwise", Color.brandText) }
        }
        .buttonStyle(.plain)
    }

    private var about: some View {
        Card {
            HStack(spacing: 14) {
                LogoTile(size: 58)
                VStack(alignment: .leading, spacing: 1) {
                    Text("B737 W&B").font(.headline)
                    Text("Royal Air Maroc, 737-800 Ops").font(.subheadline).foregroundStyle(.secondary)
                    Text("Version \(version)").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .accessibilityElement(children: .combine)
            Line()
            HStack(spacing: 6) {
                Text("Created with")
                Image(systemName: "airplane").foregroundStyle(Color.brandText)
                Text("by Aymane ZBAKH")
            }
            .font(.subheadline.weight(.medium))
            .row()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Created with airplane by Aymane ZBAKH")
        }
    }

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    private func line(_ title: String, _ icon: String, _ color: Color = .primary) -> some View {
        HStack {
            Text(title)
            Spacer()
            Image(systemName: icon).foregroundStyle(Color.brandText).accessibilityHidden(true)
        }
        .foregroundStyle(color)
        .row()
    }
}
