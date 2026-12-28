import SwiftUI

enum Field: Hashable, CaseIterable { case dow, doi, payload, tof, trip, alternate, mtow, mlw, mzfw, capacity }

// MARK: Rows

/// A number the user types: name on the left, value on the right.
struct FieldRow: View {
    let title: String
    var caption = ""
    var unit = "kg"
    var decimal = false
    var alert = false
    let field: Field
    @FocusState.Binding var focus: Field?
    @Binding var value: Double
    @State private var text = ""
    @ScaledMetric(relativeTo: .title3) private var pill = 146

    @Environment(NumberPad.self) private var pad

    private var on: Bool { NumberPad.needed ? pad.field == field : focus == field }

    var body: some View {
        if NumberPad.needed {
            line { padNumber }
                .onTapGesture { withAnimation(.snappy(duration: 0.25)) { if on { pad.close() } else { openPad() } } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityValue(on ? pad.text : shown(editing: false))
                .accessibilityHint(caption)
                .accessibilityAddTraits(.isButton)
                .id(field)
        } else {
            line { typedNumber }
                .onTapGesture { focus = field }
                .onAppear { text = shown(editing: on) }
                .onChange(of: text) { if on { value = parseNumber(text, decimal: decimal) } }
                .onChange(of: on) { text = shown(editing: on) }
                .onChange(of: value) { if !on { text = shown(editing: false) } }
                .id(field)
        }
    }

    private func line<Number: View>(@ViewBuilder _ number: () -> Number) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if !caption.isEmpty {
                    Text(caption).font(.footnote.weight(alert ? .semibold : .regular)).foregroundStyle(alert ? Color.white : Color.secondary)
                }
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                number().font(.title3.weight(.semibold).monospacedDigit()).foregroundStyle(Color.primary)
                // An empty unit still takes its space, so all numbers line up.
                Text("kg").font(.subheadline).foregroundStyle(Color.secondary).opacity(unit.isEmpty ? 0 : 1).accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .frame(width: pill)
            .frame(minHeight: 40)
            .background(Color.tile, in: Capsule())
            .overlay { if on { Capsule().strokeBorder(alert ? Color.white : Color.brandText, lineWidth: 2) } }
        }
        .foregroundStyle(alert ? Color.white : Color.primary)
        .tint(Color.brandText)
        .row(alert: alert)
    }

    /// iPhone: the system's number keyboard.
    private var typedNumber: some View {
        TextField("0", text: $text)
            .multilineTextAlignment(.trailing)
            .keyboardType(decimal ? .decimalPad : .numberPad)
            .focused($focus, equals: field)
            .accessibilityLabel(title)
            .accessibilityHint(caption)
    }

    /// iPad: plain text, written by the app's own pad.
    private var padNumber: some View {
        let number = on ? pad.text : shown(editing: false)
        return Text(number.isEmpty ? "0" : number)
            .opacity(number.isEmpty ? 0.35 : 1)
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 3)
            .background { if on && pad.selected { RoundedRectangle(cornerRadius: 5).fill(Color.brandText.opacity(0.3)) } }
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func openPad() {
        pad.open(field, title: title, decimal: decimal, text: shown(editing: true)) { value = $0 }
    }

    private func shown(editing: Bool) -> String {
        if value == 0 { return "" }
        if decimal { return value.formatted(.number.precision(.fractionLength(0...2)).grouping(editing ? .never : .automatic)) }
        return editing ? String(Int(value)) : num(Int(value))
    }
}

/// A calculated value: no pill, so it doesn't look editable.
struct ValueRow: View {
    let title: String
    let value: Int
    let caption: String
    var problem = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(caption).font(.footnote.weight(problem ? .semibold : .regular)).foregroundStyle(problem ? Color.brandText : Color.secondary)
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(num(value)).font(.title3.monospacedDigit())
                Text("kg").font(.subheadline)
            }
            .foregroundStyle(problem ? Color.brandText : Color.secondary)
            .padding(.trailing, 14)
        }
        .row()
        .accessibilityElement(children: .combine)
    }
}

struct StepRow: View {
    let title: String
    let caption: String
    let limit: Int
    @Binding var value: Int

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(caption).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                button("minus", enabled: value > 0) { value -= 1 }
                Text("\(value)").font(.title3.weight(.semibold).monospacedDigit()).frame(minWidth: 26).contentTransition(.numericText())
                button("plus", enabled: value < limit) { value += 1 }
            }
            .background(Color.tile, in: Capsule())
        }
        .row()
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            if direction == .increment, value < limit { value += 1 }
            if direction == .decrement, value > 0 { value -= 1 }
        }
    }

    private func button(_ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy, action) } label: {
            Image(systemName: icon).font(.body.weight(.semibold)).frame(width: 46, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
    }
}

// MARK: Load and limits

struct InputList: View {
    @Binding var flight: Flight
    let balance: Balance
    @FocusState.Binding var focus: Field?

    private func whole(_ path: WritableKeyPath<Flight, Int>) -> Binding<Double> {
        Binding { Double(flight[keyPath: path]) } set: { flight[keyPath: path] = Int($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            weight
            crew
            load
            limits
        }
    }

    @ViewBuilder private var weight: some View {
        Heading(title: "Weight")
        Card {
            FieldRow(title: "DOW", caption: "Dry operating weight", field: .dow, focus: $focus, value: whole(\.dow))
            Line()
            FieldRow(title: "DOI", caption: "Dry operating index", unit: "", decimal: true, field: .doi, focus: $focus, value: $flight.doi)
        }
    }

    @ViewBuilder private var crew: some View {
        let arms = CrewArms.of(flight.aircraftType)
        Heading(title: "Extra crew")
        Card {
            StepRow(title: "Pilots", caption: "\(Balance.pilotKg) kg each, index \(signed(arms.observer1)), \(signed(arms.observer2))", limit: 2, value: $flight.extraPilots)
            Line()
            StepRow(title: "Cabin crew", caption: "\(Balance.cabinKg) kg each, index \(signed(arms.cabin(flight.cabinPosition)))", limit: 9, value: $flight.extraCabinCrew)
            Line()
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Cabin crew seat")
                    Text("Standard crew is 2 and 4").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Picker("Cabin crew seat", selection: $flight.cabinPosition) {
                    Text("Fwd").tag(CabinSeat.fwd)
                    Text("Aft").tag(CabinSeat.aft)
                }
                .pickerStyle(.segmented)
                .frame(width: 124)
            }
            .row()
        }
    }

    @ViewBuilder private var load: some View {
        let b = balance
        Heading(title: "Payload and fuel")
        Card {
            FieldRow(title: "Payload", caption: "Max \(kg(b.maxPayload))", alert: !b.payloadOk, field: .payload, focus: $focus, value: whole(\.payload))
            Line()
            FieldRow(title: "Takeoff fuel", caption: b.fuelOk ? "Max \(kg(b.maxFuel))" : "Tank holds \(kg(b.tankCapacity))",
                     alert: !b.fuelOk || flight.tof > b.maxFuel, field: .tof, focus: $focus, value: whole(\.tof))
            Line()
            FieldRow(title: "Trip fuel", caption: b.tripFuelOk ? "Burned in flight" : "More than takeoff fuel", alert: !b.tripFuelOk, field: .trip, focus: $focus, value: whole(\.tripFuel))
            Line()
            FieldRow(title: "Alternate fuel", caption: "To the alternate", field: .alternate, focus: $focus, value: whole(\.alternateFuel))
            Line()
            ValueRow(title: "Contingency", value: b.contingency, caption: "5% of trip fuel")
            Line()
            ValueRow(title: "Minimum fuel", value: b.minFuel, caption: b.minFuelOk ? "Trip, alternate, contingency" : "Takeoff fuel is \(kg(b.minFuel - flight.tof)) short", problem: !b.minFuelOk)
        }
    }

    @ViewBuilder private var limits: some View {
        Heading(title: "Limits", note: "Use OPT")
        Card {
            FieldRow(title: "MTOW", caption: "Max takeoff weight", field: .mtow, focus: $focus, value: whole(\.mtow))
            Line()
            FieldRow(title: "MLW", caption: "Max landing weight", field: .mlw, focus: $focus, value: whole(\.mlw))
            Line()
            FieldRow(title: "MZFW", caption: "Max zero fuel weight", field: .mzfw, focus: $focus, value: whole(\.mzfw))
            Line()
            FieldRow(title: "Fuel capacity", caption: "Tanks full", field: .capacity, focus: $focus, value: whole(\.fuelCapacityKg))
        }
    }

    private func signed(_ v: Double) -> String { (v > 0 ? "+" : "−") + fixed2(abs(v)) }
}

// MARK: iPhone page

struct InputsPage: View {
    @Binding var flight: Flight
    let balance: Balance
    let bar: TopBar
    let showResult: () -> Void
    @FocusState private var focus: Field?
    @Environment(NumberPad.self) private var pad

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                InputList(flight: $flight, balance: balance, focus: $focus).padding(.horizontal, 16).padding(.bottom, 24)
            }
            // Once the keyboard is up, bring the whole row into the clear, not just the number.
            .task(id: focus ?? pad.field) {
                guard let field = focus ?? pad.field else { return }
                try? await Task.sleep(for: .milliseconds(350))
                if !Task.isCancelled { withAnimation(.snappy) { page.scrollTo(field, anchor: .center) } }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.base)
        .pinnedBar { bar }
        .floatingFooter { footer }
    }

    /// Live result while typing, just above the tab bar or the keyboard.
    private var footer: some View {
        VStack(spacing: 10) {
            // An iPad window as narrow as a phone.
            if pad.field != nil { NumberPadView(pad: pad).transition(.scale(scale: 0.9).combined(with: .opacity)) }
            status
        }
        .padding(.horizontal, 20).padding(.bottom, 8)
    }

    private var status: some View {
        HStack(spacing: 10) {
            Button { focus = nil; pad.close(); showResult() } label: { StatusLabel(balance: balance) }.buttonStyle(.plain)
            if focus != nil {
                Button { focus = nil } label: {
                    Image(systemName: "checkmark").font(.body.weight(.bold)).frame(width: 50, height: 50).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glass(Circle(), interactive: true)
                .accessibilityLabel("Done")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.bouncy(duration: 0.35), value: focus != nil)
    }
}

struct StatusLabel: View {
    let balance: Balance

    private var iconColor: Color {
        switch balance.status {
        case .ok: Color.primary
        case .caution: Color.brandText
        case .over: Color.white
        }
    }

    var body: some View {
        let issues = balance.issues, over = balance.status == .over
        HStack(spacing: 10) {
            Image(systemName: issues.isEmpty ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.title2)
                .foregroundStyle(iconColor)
            if let first = issues.first {
                Text(first.text).fontWeight(.semibold).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if issues.count > 1 { Text("+\(issues.count - 1) more").font(.subheadline).fixedSize() }
            } else {
                Text("Within limits").fontWeight(.semibold)
                Spacer(minLength: 0)
                Text("\(kg(balance.room)) left").font(.subheadline.monospacedDigit())
            }
        }
        .foregroundStyle(over ? Color.white : Color.primary)
        .padding(.leading, 14).padding(.trailing, 18)
        .frame(minHeight: 50)
        .contentShape(Capsule())
        .glass(Capsule(), tint: over ? .brand : nil, interactive: true)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the result")
    }
}
