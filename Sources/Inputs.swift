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

    private var on: Bool { focus == field }
    private var quiet: Color { alert ? Color.white : Color.secondary }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if !caption.isEmpty { Text(caption).font(.footnote.weight(alert ? .semibold : .regular)).foregroundStyle(quiet) }
            }
            .layoutPriority(1)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                TextField("0", text: $text)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .multilineTextAlignment(.trailing)
                    .keyboardType(decimal ? .decimalPad : .numberPad)
                    .focused($focus, equals: field)
                    .frame(minWidth: 96)
                    .accessibilityLabel(title)
                    .accessibilityHint(caption)
                // An empty unit still takes its space, so all numbers line up.
                Text("kg").font(.subheadline).foregroundStyle(quiet).opacity(unit.isEmpty ? 0 : 1).accessibilityHidden(true)
            }
        }
        .foregroundStyle(alert ? Color.white : Color.primary)
        .tint(alert ? Color.white : Color.brandText)
        .row(alert: alert, editing: on)
        .contentShape(Rectangle())
        .onTapGesture { focus = field }
        .onAppear { text = shown }
        .onChange(of: text) { if on { value = parseNumber(text, decimal: decimal) } }
        .onChange(of: on) { text = shown }
        .onChange(of: value) { if !on { text = shown } }
    }

    private var shown: String {
        if value == 0 { return "" }
        if decimal { return value.formatted(.number.precision(.fractionLength(0...2)).grouping(on ? .never : .automatic)) }
        return on ? String(Int(value)) : num(Int(value))
    }
}

/// A calculated value, in grey so it doesn't look editable.
struct ValueRow: View {
    let title: String
    let value: Int
    let caption: String

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(caption).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(num(value)).font(.title3.monospacedDigit())
                Text("kg").font(.subheadline)
            }
            .foregroundStyle(.secondary)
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
            fuel
            crew
            limits
            Text("B737-800 Ops. Developed by Aymane ZBAKH").font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.vertical, 24)
        }
    }

    @ViewBuilder private var weight: some View {
        Heading(title: "Weight")
        FieldRow(title: "DOW", caption: "Dry operating weight", field: .dow, focus: $focus, value: whole(\.dow))
        Line()
        FieldRow(title: "DOI", caption: "Dry operating index", unit: "", decimal: true, field: .doi, focus: $focus, value: $flight.doi)
        Line()
        FieldRow(title: "Payload", caption: "Max \(kg(balance.maxPayload))", alert: !balance.payloadOk, field: .payload, focus: $focus, value: whole(\.payload))
    }

    @ViewBuilder private var fuel: some View {
        let b = balance
        Heading(title: "Fuel")
        FieldRow(title: "Takeoff fuel", caption: b.fuelOk ? "Max \(kg(b.maxFuel))" : "Tank holds \(kg(b.tankCapacity))",
                 alert: !b.fuelOk || flight.tof > b.maxFuel, field: .tof, focus: $focus, value: whole(\.tof))
        Line()
        FieldRow(title: "Trip fuel", caption: b.tripFuelOk ? "Burned in flight" : "More than takeoff fuel", alert: !b.tripFuelOk, field: .trip, focus: $focus, value: whole(\.tripFuel))
        Line()
        FieldRow(title: "Alternate fuel", caption: "To the alternate", field: .alternate, focus: $focus, value: whole(\.alternateFuel))
        Line()
        ValueRow(title: "Contingency", value: b.contingency, caption: "5% of trip fuel")
        Line()
        ValueRow(title: "Minimum fuel", value: b.minFuel, caption: "Trip, alternate and contingency")
        if !b.minFuelOk {
            IssueRow(issue: Issue(level: .caution, text: "Takeoff fuel is \(kg(b.minFuel - flight.tof)) short")).padding(.top, 4)
        }
    }

    @ViewBuilder private var crew: some View {
        let arms = CrewArms.of(flight.aircraftType)
        Heading(title: "Extra crew")
        StepRow(title: "Pilots", caption: "\(Balance.pilotKg) kg each", limit: 2, value: $flight.extraPilots)
        Line()
        StepRow(title: "Cabin crew", caption: "\(Balance.cabinKg) kg each", limit: 9, value: $flight.extraCabinCrew)
        Line()
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("Cabin crew seat")
                Text("Index \(signed(arms.cabin(flight.cabinPosition))) each").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Picker("Cabin crew seat", selection: $flight.cabinPosition) {
                Text("Fwd").tag(CabinSeat.fwd)
                Text("Aft").tag(CabinSeat.aft)
            }
            .pickerStyle(.segmented)
            .frame(width: 130)
        }
        .row()
        Text("Added to the standard 2 pilots and 4 cabin crew. Pilot index \(signed(arms.observer1)), then \(signed(arms.observer2)).")
            .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.top, 4)
    }

    @ViewBuilder private var limits: some View {
        Heading(title: "Limits")
        FieldRow(title: "MTOW", caption: "Max takeoff weight", field: .mtow, focus: $focus, value: whole(\.mtow))
        Line()
        FieldRow(title: "MLW", caption: "Max landing weight", field: .mlw, focus: $focus, value: whole(\.mlw))
        Line()
        FieldRow(title: "MZFW", caption: "Max zero fuel weight", field: .mzfw, focus: $focus, value: whole(\.mzfw))
        Line()
        FieldRow(title: "Fuel capacity", caption: "Tanks full", field: .capacity, focus: $focus, value: whole(\.fuelCapacityKg))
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

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Band {
                    GlassSwitch(options: AircraftType.allCases, selection: $flight.aircraftType) { "737 " + $0.rawValue }
                        .accessibilityLabel("Aircraft type")
                }
                InputList(flight: $flight, balance: balance, focus: $focus).padding(.horizontal, 8)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.base)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
        .safeAreaInset(edge: .bottom) { footer }
    }

    /// Live result while typing, just above the tab bar or the keyboard.
    private var footer: some View {
        HStack(spacing: 10) {
            Button { focus = nil; showResult() } label: { StatusLabel(balance: balance) }.buttonStyle(.plain)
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
        .padding(.horizontal, 20).padding(.bottom, 8)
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
