import SwiftUI

enum Field: Hashable, CaseIterable { case dow, doi, payload, tof, trip, alternate, mtow, mlw, mzfw, capacity }

// MARK: Tiles

struct FieldTile: View {
    let title: String
    var caption = ""
    var unit = "kg"
    var decimal = false
    var alert = false
    let field: Field
    @FocusState.Binding var focus: Field?
    @Binding var value: Double
    @State private var text = ""
    @Environment(\.dynamicTypeSize) private var size

    private var on: Bool { focus == field }
    private var quiet: AnyShapeStyle { alert ? AnyShapeStyle(Color.white) : AnyShapeStyle(HierarchicalShapeStyle.secondary) }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.subheadline).foregroundStyle(quiet)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField("0", text: $text)
                    .font(.title2.weight(.semibold).monospacedDigit())
                    .keyboardType(decimal ? .decimalPad : .numberPad)
                    .focused($focus, equals: field)
                    .accessibilityLabel(title)
                    .accessibilityHint(caption)
                if !unit.isEmpty { Text(unit).font(.subheadline).foregroundStyle(quiet) }
            }
            if !caption.isEmpty {
                Text(caption).font(.footnote.weight(alert ? .semibold : .regular)).foregroundStyle(quiet)
                    .lineLimit(size > .xLarge ? nil : 1).minimumScaleFactor(0.85)
            }
        }
        .foregroundStyle(alert ? Color.white : Color.primary)
        .tint(alert ? Color.white : Color.brandText)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alert ? Color.brand : Color.tile, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            if on { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary, lineWidth: 2) }
        }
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

/// A calculated value, drawn without a box so it doesn't look editable.
struct ValueTile: View {
    let title: String
    let value: String
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title2.weight(.semibold).monospacedDigit())
                Text("kg").font(.subheadline).foregroundStyle(.secondary)
            }
            Text(caption).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

struct StepTile: View {
    let title: String
    let caption: String
    let limit: Int
    @Binding var value: Int

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.body)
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

struct Pair<A: View, B: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @ViewBuilder var a: A
    @ViewBuilder var b: B

    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout { a; b }.fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: Load and limits

struct InputCards: View {
    @Binding var flight: Flight
    let balance: Balance
    @FocusState.Binding var focus: Field?

    private func whole(_ path: WritableKeyPath<Flight, Int>) -> Binding<Double> {
        Binding { Double(flight[keyPath: path]) } set: { flight[keyPath: path] = Int($0) }
    }

    var body: some View {
        let b = balance, arms = CrewArms.of(flight.aircraftType)
        VStack(spacing: 14) {
            section("Weight") {
                Pair {
                    FieldTile(title: "DOW", caption: "Dry operating weight", field: .dow, focus: $focus, value: whole(\.dow))
                } b: {
                    FieldTile(title: "DOI", caption: "Dry operating index", unit: "", decimal: true, field: .doi, focus: $focus, value: $flight.doi)
                }
                FieldTile(title: "Payload", caption: "Max \(kg(b.maxPayload))", alert: !b.payloadOk, field: .payload, focus: $focus, value: whole(\.payload))
            }
            section("Fuel") {
                Pair {
                    FieldTile(title: "Takeoff", caption: b.fuelOk ? "Max \(kg(b.maxFuel))" : "Tank holds \(kg(b.tankCapacity))",
                              alert: !b.fuelOk || flight.tof > b.maxFuel, field: .tof, focus: $focus, value: whole(\.tof))
                } b: {
                    FieldTile(title: "Trip", caption: b.tripFuelOk ? "Burned in flight" : "More than takeoff fuel", alert: !b.tripFuelOk, field: .trip, focus: $focus, value: whole(\.tripFuel))
                }
                Pair {
                    FieldTile(title: "Alternate", caption: "To the alternate", field: .alternate, focus: $focus, value: whole(\.alternateFuel))
                } b: {
                    ValueTile(title: "Contingency", value: num(b.contingency), caption: "5% of trip fuel")
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("Minimum fuel")
                    Spacer()
                    Text(kg(b.minFuel)).fontWeight(.semibold).monospacedDigit()
                }
                .padding(.horizontal, 14).padding(.top, 2)
                if !b.minFuelOk {
                    IssueRow(issue: Issue(level: .caution, text: "Takeoff fuel is \(kg(b.minFuel - flight.tof)) short"))
                }
            }
            section("Extra crew") {
                VStack(spacing: 10) {
                    StepTile(title: "Pilots", caption: "\(Balance.pilotKg) kg each", limit: 2, value: $flight.extraPilots)
                    StepTile(title: "Cabin crew", caption: "\(Balance.cabinKg) kg each", limit: 9, value: $flight.extraCabinCrew)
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
                    Text("Added to the standard 2 pilots and 4 cabin crew. Pilot index \(signed(arms.observer1)), then \(signed(arms.observer2)).")
                        .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 14)
            }
            section("Limits") {
                Pair {
                    FieldTile(title: "MTOW", caption: "Max takeoff", field: .mtow, focus: $focus, value: whole(\.mtow))
                } b: {
                    FieldTile(title: "MLW", caption: "Max landing", field: .mlw, focus: $focus, value: whole(\.mlw))
                }
                Pair {
                    FieldTile(title: "MZFW", caption: "Max zero fuel", field: .mzfw, focus: $focus, value: whole(\.mzfw))
                } b: {
                    FieldTile(title: "Fuel capacity", caption: "Tanks full", field: .capacity, focus: $focus, value: whole(\.fuelCapacityKg))
                }
            }
            Text("B737-800 Ops. Developed by Aymane ZBAKH").font(.footnote).foregroundStyle(.secondary).padding(.vertical, 6)
        }
    }

    private func signed(_ v: Double) -> String { (v > 0 ? "+" : "−") + fixed2(abs(v)) }

    private func section<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).padding(.leading, 14).padding(.vertical, 4).accessibilityAddTraits(.isHeader)
            content()
        }
        .card()
    }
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
            VStack(spacing: 14) {
                Hero(bleed: true) {
                    GlassSwitch(options: AircraftType.allCases, selection: $flight.aircraftType) { "737 " + $0.rawValue }
                        .accessibilityLabel("Aircraft type")
                }
                InputCards(flight: $flight, balance: balance, focus: $focus).padding(.horizontal, 16)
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
