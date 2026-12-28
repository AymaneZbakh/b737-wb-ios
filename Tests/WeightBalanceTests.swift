import XCTest
@testable import B737WB

/// vectors.json holds results produced by the shipped code of "B737 W&B V2".
final class WeightBalanceTests: XCTestCase {
    struct Vector: Decodable {
        let flight: Flight
        let weights: [Int]
        let index: [Double]
        let shown: [String]
        let factor: String
        let contingency: Int
        let ok: [Bool]
        let envelope: [[Double]]
        let summary: String?
    }

    static let vectors: [Vector] = {
        let url = Bundle(for: WeightBalanceTests.self).url(forResource: "vectors", withExtension: "json")!
        return try! JSONDecoder().decode([Vector].self, from: Data(contentsOf: url))
    }()

    func testDefaultsMatchV2() {
        XCTAssertEqual(Flight(), Self.vectors[0].flight)
    }

    func testEveryFlightMatchesV2() {
        XCTAssertEqual(Self.vectors.count, 1500)
        for (n, v) in Self.vectors.enumerated() {
            let b = Balance(v.flight)
            XCTAssertEqual([b.dowCorrected, b.zfw, b.tow, b.lw, b.maxPayload, b.tankCapacity, b.maxFuel, b.maxFuelByMTOW, b.maxFuelByMLW], v.weights, "flight \(n)")
            let index = [b.doiCorrected, b.zfwIndex, b.towIndex, b.lwIndex]
            for (mine, theirs) in zip(index, v.index) { XCTAssertEqual(mine, theirs, accuracy: 1e-9, "flight \(n)") }
            XCTAssertEqual(index.map(fixed2), v.shown, "flight \(n)")
            XCTAssertEqual(b.limitingFactor.rawValue, v.factor, "flight \(n)")
            XCTAssertEqual(b.contingency, v.contingency, "flight \(n)")
            XCTAssertEqual([b.zfwOk, b.towOk, b.lwOk, b.payloadOk, b.fuelOk, b.tripFuelOk], v.ok, "flight \(n)")
            XCTAssertEqual(b.envelope.map { [Double($0.weight), $0.minIndex, $0.maxIndex] }, v.envelope, "flight \(n)")
        }
    }

    func testSummaryTextIsIdenticalToV2() {
        let locale = Locale(identifier: "en_US")
        let withText = Self.vectors.filter { $0.summary != nil }
        XCTAssertEqual(withText.count, 60)
        for v in withText { XCTAssertEqual(Balance(v.flight).summary(locale: locale), v.summary) }
    }

    func testIndexFollowsAircraftTypeAndCabinSeat() {
        var f = Flight()
        f.extraPilots = 1
        f.extraCabinCrew = 2
        XCTAssertEqual(fixed2(Balance(f).doiCorrected), "51.22")
        f.cabinPosition = .fwd
        XCTAssertEqual(fixed2(Balance(f).doiCorrected), "46.70")
        f.aircraftType = .max
        XCTAssertEqual(fixed2(Balance(f).doiCorrected), "46.74")
    }

    func testIndexOutsideEnvelopeIsReportedWhenWeightsAreFine() {
        XCTAssertEqual(Balance(Flight()).status, .ok)
        for doi in [95.0, 30.0] {
            var f = Flight()
            f.doi = doi
            let b = Balance(f)
            XCTAssertTrue(b.zfwOk && b.towOk && b.lwOk && b.payloadOk && b.fuelOk && b.tripFuelOk)
            XCTAssertFalse(b.towInside)
            XCTAssertEqual(b.status, .over)
            XCTAssertEqual(b.issues.map(\.text), ["Index outside envelope: ZFW, TOW, LW"])
        }
    }

    func testEnvelopeIsInterpolatedBetweenPoints() {
        // ZFW 55,000 is halfway between 50 t (32...72) and 60 t (35...75), so 33.5...73.5.
        func inside(_ zfwIndex: Double) -> Bool {
            var f = Flight()
            f.payload = 13_500
            f.doi = zfwIndex - 13.5 * 0.05
            return Balance(f).zfwInside
        }
        XCTAssertTrue(inside(33.6)); XCTAssertFalse(inside(33.4))
        XCTAssertTrue(inside(73.4)); XCTAssertFalse(inside(73.6))
    }

    func testFuelBelowMinimumIsACaution() {
        var f = Flight()
        f.tof = 7_799
        XCTAssertEqual(Balance(f).minFuel, 7_800)
        XCTAssertEqual(Balance(f).status, .caution)
        f.tof = 7_800
        XCTAssertEqual(Balance(f).status, .ok)
        f.tof = 7_799
        f.payload = 30_000
        XCTAssertEqual(Balance(f).status, .over)
    }

    func testNumberEntry() {
        XCTAssertEqual(parseNumber("50,5", decimal: true), 50.5)
        XCTAssertEqual(parseNumber("50.5", decimal: true), 50.5)
        for text in ["66 500", "66\u{202F}500", "66,500", "66.500", "66500", "٦٦٥٠٠"] { XCTAssertEqual(parseNumber(text), 66_500, text) }
        XCTAssertEqual(parseNumber("1000.5"), 1_001)
        XCTAssertEqual(parseNumber("15000.25"), 15_000)
        XCTAssertEqual(parseNumber("1000,"), 1_000)
        XCTAssertEqual(parseNumber(""), 0)
        XCTAssertEqual(parseNumber("abc"), 0)
        XCTAssertLessThanOrEqual(parseNumber("99999999999999999999999"), 9_999_999)
    }

    func testFlightSurvivesSaving() throws {
        var f = Flight()
        f.payload = 18_200
        f.aircraftType = .max
        XCTAssertEqual(try JSONDecoder().decode(Flight.self, from: JSONEncoder().encode(f)), f)
    }

    func testTodaysLimitSaysWhereItComesFrom() {
        var f = Flight()
        XCTAssertEqual(Balance(f).limit, 72_349)
        XCTAssertEqual(Balance(f).limitReason, "Limited by landing: MLW \(num(66_349)) + trip fuel \(num(6_000))")
        f.tof = 7_000
        XCTAssertEqual(Balance(f).limit, 69_731)
        XCTAssertEqual(Balance(f).limitReason, "Limited by zero fuel: MZFW \(num(62_731)) + takeoff fuel \(num(7_000))")
        f.tof = 18_000
        f.tripFuel = 15_000
        XCTAssertEqual(Balance(f).limit, 79_010)
        XCTAssertEqual(Balance(f).limitReason, "Limited by MTOW")
    }

    func testAllowedIndexIsNeverWiderThanTheEnvelope() {
        let b = Balance(Flight())
        XCTAssertEqual(b.allowedIndex(at: 50_000).low, 32)
        XCTAssertEqual(b.allowedIndex(at: 50_000).high, 72)
        for weight in stride(from: 38_000, through: 82_000, by: 137) {
            let shown = b.allowedIndex(at: weight), real = Balance.range(b.envelope, at: weight)
            XCTAssertGreaterThanOrEqual(shown.low, real.lowerBound - 1e-6)
            XCTAssertLessThanOrEqual(shown.high, real.upperBound + 1e-6)
            XCTAssertEqual(shown.low, real.lowerBound, accuracy: 0.1001)
            XCTAssertEqual(shown.high, real.upperBound, accuracy: 0.1001)
        }
    }

    func testTakeoffIsMeasuredAgainstTodaysLimitNotMTOW() {
        var f = Flight()
        f.payload = 22_300
        let b = Balance(f), takeoff = b.points[1]
        XCTAssertTrue(b.tow < f.mtow)
        XCTAssertEqual(takeoff.limit, 72_349)
        XCTAssertEqual(takeoff.weight - takeoff.limit, 1_451)
        XCTAssertFalse(takeoff.fine)
        XCTAssertTrue(Balance(Flight()).points.allSatisfy(\.fine))
    }

    @MainActor func testNumberPad() {
        let pad = NumberPad(), dot = NumberPad.separator
        var value = 15_000.0
        func press(_ keys: String...) { keys.forEach(pad.type) }

        // The first key replaces the old number. A decimal point does nothing in a weight.
        pad.open(.payload, title: "Payload", decimal: false, text: "15000") { value = $0 }
        press("2", dot, "2", "3")
        XCTAssertEqual(pad.text, "223")
        XCTAssertEqual(value, 223)
        press("0", "0")
        XCTAssertEqual(value, 22_300)
        pad.delete()
        XCTAssertEqual(value, 2_230)
        press("1", "2", "3", "4", "5")
        XCTAssertEqual(pad.text, "2230123", "at most seven digits")

        // Deleting right after opening clears the number, and a leading zero goes away.
        pad.open(.tof, title: "Takeoff fuel", decimal: false, text: "10000") { value = $0 }
        pad.delete()
        XCTAssertEqual(value, 0)
        press("0", "7")
        XCTAssertEqual(pad.text, "7")

        pad.open(.doi, title: "DOI", decimal: true, text: "50.5") { value = $0 }
        press("4", "8", dot, "2", dot, "5")
        XCTAssertEqual(pad.text, "48" + dot + "25")
        XCTAssertEqual(value, 48.25)
        pad.close()
        XCTAssertNil(pad.field)
    }
}
