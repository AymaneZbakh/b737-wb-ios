import Foundation

// Same constants and formulas as "B737 W&B V2". Tests compare every result with V2's own output.

enum AircraftType: String, Codable, CaseIterable { case ng = "NG", max = "MAX" }
enum CabinSeat: String, Codable, CaseIterable { case fwd = "FWD", aft = "AFT" }

struct Flight: Codable, Equatable {
    var dow = 41_500
    var doi = 50.5
    var mtow = 79_010
    var mlw = 66_349
    var mzfw = 62_731
    var payload = 15_000
    var tof = 10_000
    var tripFuel = 6_000
    var alternateFuel = 1_500
    var extraPilots = 0
    var extraCabinCrew = 0
    var fuelCapacityKg = 20_816
    var aircraftType = AircraftType.ng
    var cabinPosition = CabinSeat.aft
}

/// Index change for each extra crew member.
struct CrewArms {
    let observer1: Double, observer2: Double, cabinFwd: Double, cabinAft: Double

    static func of(_ type: AircraftType) -> CrewArms {
        switch type {
        case .ng: CrewArms(observer1: -1.44, observer2: -1.45, cabinFwd: -1.18, cabinAft: 1.08)
        case .max: CrewArms(observer1: -1.44, observer2: -1.45, cabinFwd: -1.16, cabinAft: 1.1)
        }
    }

    func cabin(_ seat: CabinSeat) -> Double { seat == .fwd ? cabinFwd : cabinAft }
}

struct EnvelopePoint: Equatable { let weight: Int, minIndex: Double, maxIndex: Double }

struct Issue: Equatable, Identifiable {
    enum Level { case caution, over }
    let level: Level
    let text: String
    var id: String { text }
}

struct Balance {
    static let pilotKg = 85, cabinKg = 75
    static let payloadIndex = 0.05, fuelIndex = -0.02 // per 1,000 kg

    enum Limit: String { case mtow = "MTOW", mlw = "MLW", mzfw = "MZFW" }
    enum FuelLimit: String { case tank = "Tank Capacity", mtow = "MTOW", mlw = "MLW" }
    enum Status { case ok, caution, over }

    let flight: Flight
    let dowCorrected, zfw, tow, lw: Int
    let doiCorrected, zfwIndex, towIndex, lwIndex: Double
    let limit: Int
    let limitingFactor: Limit
    let maxPayload: Int
    let tankCapacity, maxFuelByMTOW, maxFuelByMLW, maxFuel: Int
    let fuelLimit: FuelLimit
    let contingency, minFuel: Int
    let envelope: [EnvelopePoint]
    let zfwOk, towOk, lwOk, payloadOk, fuelOk, tripFuelOk, minFuelOk: Bool
    let zfwInside, towInside, lwInside: Bool

    init(_ f: Flight) {
        flight = f
        let arms = CrewArms.of(f.aircraftType)

        dowCorrected = f.dow + f.extraPilots * Self.pilotKg + f.extraCabinCrew * Self.cabinKg
        let pilots = (f.extraPilots >= 1 ? arms.observer1 : 0) + (f.extraPilots >= 2 ? arms.observer2 : 0)
        doiCorrected = f.doi + pilots + Double(f.extraCabinCrew) * arms.cabin(f.cabinPosition)

        zfw = dowCorrected + f.payload
        tow = zfw + f.tof
        lw = tow - f.tripFuel
        zfwIndex = doiCorrected + Double(f.payload) / 1000 * Self.payloadIndex
        towIndex = zfwIndex + Double(f.tof) / 1000 * Self.fuelIndex
        lwIndex = towIndex - Double(f.tripFuel) / 1000 * Self.fuelIndex

        let byMLW = f.mlw + f.tripFuel, byMZFW = f.mzfw + f.tof
        limit = min(f.mtow, byMLW, byMZFW)
        limitingFactor = limit == byMLW ? .mlw : limit == byMZFW ? .mzfw : .mtow
        let payloadRoom = limit - dowCorrected - f.tof
        maxPayload = max(0, payloadRoom)

        tankCapacity = f.fuelCapacityKg
        maxFuelByMTOW = f.mtow - zfw
        maxFuelByMLW = f.mlw + f.tripFuel - zfw
        let least = min(tankCapacity, maxFuelByMTOW, maxFuelByMLW)
        maxFuel = max(0, least)
        fuelLimit = least == tankCapacity ? .tank : least == maxFuelByMTOW ? .mtow : .mlw

        zfwOk = zfw <= f.mzfw && zfw > 0
        towOk = tow <= f.mtow && tow > 0
        lwOk = lw <= f.mlw && lw > 0
        payloadOk = f.payload <= payloadRoom && f.payload >= 0
        fuelOk = f.tof <= f.fuelCapacityKg && f.tof >= 0
        tripFuelOk = f.tripFuel <= f.tof && f.tripFuel >= 0

        // Not in V2: it drew the envelope and the minimum fuel but never checked them.
        contingency = Int((Double(f.tripFuel) * 0.05 + 0.5).rounded(.down))
        minFuel = f.tripFuel + contingency + f.alternateFuel
        minFuelOk = f.tof >= minFuel

        let points = [EnvelopePoint(weight: 40_000, minIndex: 30, maxIndex: 70),
                      EnvelopePoint(weight: 50_000, minIndex: 32, maxIndex: 72),
                      EnvelopePoint(weight: 60_000, minIndex: 35, maxIndex: 75),
                      EnvelopePoint(weight: f.mzfw, minIndex: 38, maxIndex: 78),
                      EnvelopePoint(weight: f.mlw, minIndex: 40, maxIndex: 80),
                      EnvelopePoint(weight: f.mtow, minIndex: 45, maxIndex: 85)]
        let sorted = points.enumerated()
            .sorted { ($0.element.weight, $0.offset) < ($1.element.weight, $1.offset) }
            .map(\.element)
        envelope = sorted
        zfwInside = Self.range(sorted, at: zfw).contains(zfwIndex)
        towInside = Self.range(sorted, at: tow).contains(towIndex)
        lwInside = Self.range(sorted, at: lw).contains(lwIndex)
    }

    var room: Int { limit - tow }

    var status: Status {
        guard zfwOk, towOk, lwOk, payloadOk, fuelOk, tripFuelOk, zfwInside, towInside, lwInside else { return .over }
        return minFuelOk ? .ok : .caution
    }

    static func range(_ env: [EnvelopePoint], at weight: Int) -> ClosedRange<Double> {
        guard let first = env.first, let last = env.last else { return 0...0 }
        if weight <= first.weight { return first.minIndex...first.maxIndex }
        for (a, b) in zip(env, env.dropFirst()) where weight <= b.weight {
            let t = b.weight == a.weight ? 1 : Double(weight - a.weight) / Double(b.weight - a.weight)
            return (a.minIndex + (b.minIndex - a.minIndex) * t)...(a.maxIndex + (b.maxIndex - a.maxIndex) * t)
        }
        return last.minIndex...last.maxIndex
    }

    // MARK: Messages

    var issues: [Issue] {
        var out: [Issue] = []
        func over(_ text: String) { out.append(Issue(level: .over, text: text)) }

        let weights: [(String, Int, Bool, Int, String)] = [
            ("Takeoff", tow, towOk, flight.mtow, "MTOW"),
            ("Landing", lw, lwOk, flight.mlw, "MLW"),
            ("Zero fuel", zfw, zfwOk, flight.mzfw, "MZFW")]
        for (name, weight, ok, max, label) in weights where !ok {
            over(weight > max ? "\(name) \(kg(weight - max)) over \(label)" : "\(name) weight is zero or less")
        }
        if !fuelOk { over("Fuel \(kg(flight.tof - tankCapacity)) over tank capacity") }
        if !tripFuelOk { over("Trip fuel is more than takeoff fuel") }
        let outside = [("ZFW", zfwInside), ("TOW", towInside), ("LW", lwInside)].filter { !$0.1 }.map(\.0)
        if !outside.isEmpty { over("Index outside envelope: " + outside.joined(separator: ", ")) }
        if out.isEmpty && status == .over { over("Payload is over the limit") }
        if !minFuelOk { out.append(Issue(level: .caution, text: "Fuel \(kg(minFuel - flight.tof)) below minimum")) }
        return out
    }

    /// Where today's maximum takeoff weight comes from.
    var limitReason: String {
        switch limitingFactor {
        case .mtow: "Limited by MTOW"
        case .mlw: "Limited by landing: MLW \(num(flight.mlw)) + trip fuel \(num(flight.tripFuel))"
        case .mzfw: "Limited by zero fuel: MZFW \(num(flight.mzfw)) + takeoff fuel \(num(flight.tof))"
        }
    }

    /// The index range allowed at a weight, to one decimal. Rounded inwards, so it never promises more than the envelope.
    func allowedIndex(at weight: Int) -> (low: Double, high: Double) {
        let r = Self.range(envelope, at: weight), hair = 1e-6
        return (((r.lowerBound * 10 - hair).rounded(.up)) / 10, ((r.upperBound * 10 + hair).rounded(.down)) / 10)
    }

    // MARK: Exports

    func summary(locale: Locale = .current) -> String {
        func f(_ v: Int) -> String { num(v, locale: locale) }
        func kg(_ v: Int) -> String { f(v) + " kg" }
        let rule = String(repeating: "-", count: 50)
        let how: String
        switch fuelLimit {
        case .tank: how = "Fuel Capacity = \(f(tankCapacity))"
        case .mtow: how = "MTOW - ZFW = \(f(flight.mtow)) - \(f(zfw))"
        case .mlw: how = "MLW + Trip Fuel - ZFW = \(f(flight.mlw)) + \(f(flight.tripFuel)) - \(f(zfw))"
        }
        let ow = dowCorrected + flight.tof
        return [
            "", "AT", "Aircraft Type:  \(flight.aircraftType.rawValue)", "",
            "CONFIGURATION (\(2 + flight.extraPilots)/\(4 + flight.extraCabinCrew))        DOW = \(kg(dowCorrected))   DOI = \(fixed2(doiCorrected))",
            rule,
            "PL  = \(kg(flight.payload))", "OW  = \(kg(ow))", "ZFW = \(kg(zfw))",
            rule,
            "MTOW = \(kg(flight.mtow))",
            "MLW  = \(kg(flight.mlw))   + Trip fuel = \(kg(flight.tripFuel))",
            "MZFW = \(kg(flight.mzfw))   + T/O fuel = \(kg(flight.tof))",
            rule,
            "LU = \(kg(limit))   (\(limitingFactor.rawValue))",
            rule,
            "Maximum Payload = \(kg(maxPayload))   (LU - OW = \(f(limit)) - \(f(ow)))",
            "Maxi fuel       = \(kg(maxFuel))   (\(fuelLimit.rawValue) limiting: \(how))",
            String(repeating: "=", count: 50)
        ].joined(separator: "\n")
    }

    func csv(date: Date = Date()) -> String {
        func k(_ v: Int) -> String { "\(v) kg" }
        func pass(_ v: Bool) -> String { v ? "PASS" : "FAIL" }
        func yes(_ v: Bool) -> String { v ? "YES" : "NO" }
        let f = flight
        let rows: [[String]] = [
            ["Weight And Balance B737 Report"],
            ["Date", date.formatted(date: .numeric, time: .standard)], ["Aircraft Type", f.aircraftType.rawValue],
            ["Limitation of the Day (Bottleneck)", limitingFactor.rawValue], [""],
            ["INPUTS"], ["DOW (2/4 Config)", k(f.dow)], ["DOI", "\(f.doi)"], ["Extra Pilots", "\(f.extraPilots)"],
            ["Extra Cabin Crew", "\(f.extraCabinCrew)"], ["Cabin Crew Position", f.cabinPosition.rawValue], ["Payload", k(f.payload)],
            ["Take Off Fuel (TOF)", k(f.tof)], ["Trip Fuel", k(f.tripFuel)], ["Contingency Fuel", k(contingency)],
            ["Alternate Fuel", k(f.alternateFuel)], ["Fuel Capacity", k(f.fuelCapacityKg)], ["MTOW", k(f.mtow)], ["MLW", k(f.mlw)], ["MZFW", k(f.mzfw)], [""],
            ["OUTPUTS"], ["DOW Corrected", k(dowCorrected)], ["DOI Corrected", fixed2(doiCorrected)],
            ["Zero Fuel Weight (ZFW)", k(zfw)], ["ZFW Index", fixed2(zfwIndex)], ["Take Off Weight (TOW)", k(tow)], ["TOW Index", fixed2(towIndex)],
            ["Landing Weight (LW)", k(lw)], ["LW Index", fixed2(lwIndex)], ["Max Payload Available", k(maxPayload)],
            ["Structural Max Fuel", k(tankCapacity)], ["Flight Max Fuel (Limited)", k(maxFuel)], ["Minimum Fuel (Trip + Cont + Alt)", k(minFuel)], [""],
            ["LIMITATIONS"], ["ZFW Limit Check", pass(zfwOk)], ["TOW Limit Check", pass(towOk)], ["LW Limit Check", pass(lwOk)],
            ["Index Within Envelope", pass(zfwInside && towInside && lwInside)], ["Payload Valid", yes(payloadOk)], ["Fuel Valid", yes(fuelOk)],
            ["Trip Fuel Valid", yes(tripFuelOk)], ["Minimum Fuel Met", yes(minFuelOk)]]
        return rows.map { row in
            row.map { $0.contains(where: { ",\"\n".contains($0) }) ? "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : $0 }.joined(separator: ",")
        }.joined(separator: "\n")
    }
}

// MARK: Numbers

func num(_ value: Int, locale: Locale = .current) -> String { value.formatted(.number.locale(locale)) }
func kg(_ value: Int) -> String { num(value) + " kg" }

/// Two decimals, as V2 shows them. The system formatter rounds exact halves to the even digit where V2 rounds
/// away from zero. An exact half can only be an odd number of eighths (.125, .375, .625, .875), so only those are nudged.
func fixed2(_ value: Double) -> String {
    let eighths = value * 8
    let exactHalf = eighths == eighths.rounded() && eighths.truncatingRemainder(dividingBy: 2) != 0
    return String(format: "%.2f", exactHalf ? (value > 0 ? value.nextUp : value.nextDown) : value)
}

/// The first key pressed in a number that was just opened: a digit takes the old number's place, delete clears it.
func typedOver(_ old: String, _ new: String) -> String {
    let start = zip(old, new).prefix { $0 == $1 }.count
    let end = zip(old.dropFirst(start).reversed(), new.dropFirst(start).reversed()).prefix { $0 == $1 }.count
    return String(new.dropFirst(start).dropLast(end))
}

/// "66 500", "66,500" and "66.500" are all 66500; "50,5" and "50.5" are both 50.5. Blank is 0, as in V2.
func parseNumber(_ text: String, decimal: Bool = false) -> Double {
    var t = ""
    for c in text {
        if let digit = c.wholeNumberValue, (0...9).contains(digit) { t += String(digit) } else if c == "." || c == "," { t.append(c) }
    }
    if !decimal { t = t.replacingOccurrences(of: "[.,](?=[0-9]{3}(?![0-9]))", with: "", options: .regularExpression) }
    let parts = t.replacingOccurrences(of: ",", with: ".").split(separator: ".", omittingEmptySubsequences: false)
    let clean = parts.count > 1 ? "\(parts[0]).\(parts[1])" : t
    let value = min(Double(clean.hasSuffix(".") ? String(clean.dropLast()) : clean) ?? 0, 9_999_999)
    return decimal ? value : value.rounded()
}
