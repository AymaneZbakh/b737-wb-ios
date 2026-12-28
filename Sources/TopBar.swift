import SwiftUI

/// Logo, aircraft type and settings, floating over the page.
struct TopBar: View {
    @Binding var type: AircraftType
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            LogoTile()
            GlassSwitch(options: AircraftType.allCases, selection: $type) { "737 " + $0.rawValue }
                .frame(maxWidth: 360)
                .accessibilityLabel("Aircraft type")
            Spacer(minLength: 0)
            Button(action: openSettings) {
                Image(systemName: "gearshape").font(.title3).frame(width: 46, height: 46).contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glass(Circle(), interactive: true)
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 10)
    }
}
