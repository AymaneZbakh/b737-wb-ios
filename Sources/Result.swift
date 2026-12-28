import SwiftUI

struct DetailsCard: View {
    let balance: Balance

    var body: some View {
        let b = balance
        Card {
            line("Corrected DOW", kg(b.dowCorrected))
            Line()
            line("Corrected DOI", fixed2(b.doiCorrected))
            Line()
            line("Fuel by tanks", kg(b.tankCapacity), b.fuelLimit == .tank)
            Line()
            line("Fuel by MTOW − ZFW", kg(b.maxFuelByMTOW), b.fuelLimit == .mtow)
            Line()
            line("Fuel by MLW + trip − ZFW", kg(b.maxFuelByMLW), b.fuelLimit == .mlw)
        }
    }

    private func line(_ title: String, _ value: String, _ limiting: Bool = false) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if limiting { Text("Limits the fuel today").font(.footnote.weight(.semibold)).foregroundStyle(Color.brandText) }
            }
            Spacer(minLength: 8)
            Text(value).font(.headline.monospacedDigit())
        }
        .row()
        .accessibilityElement(children: .combine)
    }
}

struct ResultPage: View {
    let balance: Balance
    let bar: TopBar

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TodayView(balance: balance).padding(.top, 4)
                Heading(title: "Envelope")
                EnvelopeCard(balance: balance)
                Heading(title: "Details")
                DetailsCard(balance: balance)
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .background(Color.base)
        .pinnedBar { bar }
    }
}

/// iPad: inputs and result side by side.
struct PadView: View {
    @Binding var flight: Flight
    let balance: Balance
    let bar: TopBar
    @FocusState private var focus: Field?
    @Environment(NumberPad.self) private var pad

    var body: some View {
        GeometryReader { geo in
            let inputs = min(420, max(320, geo.size.width * 0.42))
            HStack(alignment: .top, spacing: 20) {
                ScrollView { InputList(flight: $flight, balance: balance, focus: $focus).padding(.bottom, 24) }
                    .scrollDismissesKeyboard(.interactively)
                    .frame(width: inputs)
                ScrollView { results(wide: geo.size.width > 1000).padding(.bottom, 24) }
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, 20)
            // Beside the inputs, always in the same place: it never covers a value and never moves the page.
            .overlay(alignment: .bottomLeading) {
                if pad.field != nil {
                    NumberPadView(pad: pad).padding(.leading, inputs + 32).padding(.bottom, 16)
                        .transition(.scale(scale: 0.9, anchor: .bottomLeading).combined(with: .opacity))
                }
            }
        }
        .pinnedBar { bar.padding(.horizontal, 4) }
        .background(Color.base)
    }

    @ViewBuilder private func results(wide: Bool) -> some View {
        if wide {
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 0) {
                    Heading(title: "Today")
                    TodayView(balance: balance)
                    Heading(title: "Details")
                    DetailsCard(balance: balance)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Heading(title: "Envelope")
                    EnvelopeCard(balance: balance, height: 340)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Heading(title: "Today")
                TodayView(balance: balance)
                Heading(title: "Envelope")
                EnvelopeCard(balance: balance, height: 330)
                Heading(title: "Details")
                DetailsCard(balance: balance)
            }
        }
    }
}
