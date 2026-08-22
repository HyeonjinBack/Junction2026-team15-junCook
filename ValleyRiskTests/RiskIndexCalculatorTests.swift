//
//  RiskIndexCalculatorTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// DHRI 위험도 수식 테스트입니다.
///
/// 수식과 등급 구간은 valleyRisk_DHRI_위험도수식.pdf(2026-08-22)를 따릅니다.
/// DHRI = 0.40·min(1, R/20) + 0.40·min(1, W/ALMWL) + 0.20·min(1, S/0.05)
final class RiskIndexCalculatorTests: XCTestCase {

    // MARK: - GDT(영점표고) 파싱

    func testWaterLevelStationDecodesGroundDatum() throws {
        let json = """
        {"wlobscd":"2001655","obsnm":"봉화군(송정교)","addr":"경상북도 봉화군",\
        "lon":"128-54-25","lat":"36-57-30 ","gdt":"312.45",\
        "attwl":"1.5","wrnwl":"2.0","almwl":"2.5","srswl":"3.0","pfh":"4.0"}
        """
        let station = try JSONDecoder().decode(
            WaterLevelStationDTO.self,
            from: Data(json.utf8)
        )
        XCTAssertEqual(station.groundDatum, 312.45)
    }

    func testGroundDatumBlankIsNil() throws {
        let json = """
        {"wlobscd":"2001655","obsnm":"관측소","addr":"경상북도",\
        "lon":"128-54-25","lat":"36-57-30","gdt":" "}
        """
        let station = try JSONDecoder().decode(
            WaterLevelStationDTO.self,
            from: Data(json.utf8)
        )
        XCTAssertNil(station.groundDatum)
    }

    // MARK: - 간소화 버전

    func testSimplifiedMidRange() {
        // 0.40·(10/20) + 0.40·(1.0/2.0) + 0.20·0.8 = 0.20 + 0.20 + 0.16 = 0.56
        let dhri = RiskIndexCalculator.simplified(
            rainfall60m: 10, waterLevel: 1.0, alertLevel: 2.0
        )
        XCTAssertEqual(dhri, 0.56, accuracy: 0.0001)
    }

    func testSimplifiedClampsSaturatedTerms() {
        // 강우 40mm→포화 0.40, 수위 3.0/2.0→포화 0.40, 경사 상수 0.16 = 0.96
        let dhri = RiskIndexCalculator.simplified(
            rainfall60m: 40, waterLevel: 3.0, alertLevel: 2.0
        )
        XCTAssertEqual(dhri, 0.96, accuracy: 0.0001)
    }

    func testSimplifiedMissingValuesFallToZeroTerms() {
        // 강우·수위 결측 → 경사 상수항만 = 0.16
        let dhri = RiskIndexCalculator.simplified(
            rainfall60m: nil, waterLevel: nil, alertLevel: nil
        )
        XCTAssertEqual(dhri, 0.16, accuracy: 0.0001)
    }

    // MARK: - 풀버전

    func testFullUsesMeasuredSlope() {
        // 0.40·(10/20) + 0.40·(1.0/2.0) + 0.20·(0.03/0.05) = 0.2+0.2+0.12 = 0.52
        let dhri = RiskIndexCalculator.full(
            rainfall60mUpstream: 10, waterLevel: 1.0, alertLevel: 2.0, slope: 0.03
        )
        XCTAssertEqual(dhri, 0.52, accuracy: 0.0001)
    }

    func testFullWithoutSlopeFallsBackToConstant() {
        let full = RiskIndexCalculator.full(
            rainfall60mUpstream: 10, waterLevel: 1.0, alertLevel: 2.0, slope: nil
        )
        let simplified = RiskIndexCalculator.simplified(
            rainfall60m: 10, waterLevel: 1.0, alertLevel: 2.0
        )
        XCTAssertEqual(full, simplified, accuracy: 0.0001)
    }

    // MARK: - 상류 관측소 선정

    func testUpstreamSlopePicksNearestHigherStation() {
        let downstream = GeoCoordinate(latitude: 36.0, longitude: 128.5)
        // 후보1: 더 높고 가까움(위도 +0.09° ≈ 10km), 후보2: 더 높지만 멂, 후보3: 더 낮음
        let candidates: [RiskIndexCalculator.SlopeCandidate] = [
            .init(coordinate: GeoCoordinate(latitude: 36.09, longitude: 128.5), groundDatum: 250),
            .init(coordinate: GeoCoordinate(latitude: 36.5, longitude: 128.5), groundDatum: 400),
            .init(coordinate: GeoCoordinate(latitude: 36.01, longitude: 128.5), groundDatum: 100)
        ]
        let slope = RiskIndexCalculator.upstreamSlope(
            downstreamCoordinate: downstream,
            downstreamGroundDatum: 200,
            candidates: candidates
        )
        // ΔGDT 50m / 약 10km = 0.005 근방
        let distanceMeters = NearestStationFinder.distanceInKilometers(
            from: downstream,
            to: candidates[0].coordinate
        ) * 1000
        XCTAssertEqual(slope!, 50 / distanceMeters, accuracy: 0.0001)
    }

    func testUpstreamSlopeIsNilWhenNoHigherStation() {
        let downstream = GeoCoordinate(latitude: 36.0, longitude: 128.5)
        let candidates: [RiskIndexCalculator.SlopeCandidate] = [
            .init(coordinate: GeoCoordinate(latitude: 36.1, longitude: 128.5), groundDatum: 150)
        ]
        let slope = RiskIndexCalculator.upstreamSlope(
            downstreamCoordinate: downstream,
            downstreamGroundDatum: 200,
            candidates: candidates
        )
        XCTAssertNil(slope)
    }

    // MARK: - 등급

    func testGradeBoundaries() {
        XCTAssertEqual(RiskGrade(dhri: 0.0), .safe)
        XCTAssertEqual(RiskGrade(dhri: 0.24), .safe)
        XCTAssertEqual(RiskGrade(dhri: 0.25), .caution)
        XCTAssertEqual(RiskGrade(dhri: 0.49), .caution)
        XCTAssertEqual(RiskGrade(dhri: 0.50), .danger)
        XCTAssertEqual(RiskGrade(dhri: 0.74), .danger)
        XCTAssertEqual(RiskGrade(dhri: 0.75), .severe)
        XCTAssertEqual(RiskGrade(dhri: 1.0), .severe)
    }

    func testGradeLabels() {
        XCTAssertEqual(RiskGrade.safe.label, "안전")
        XCTAssertEqual(RiskGrade.caution.label, "주의")
        XCTAssertEqual(RiskGrade.danger.label, "위험")
        XCTAssertEqual(RiskGrade.severe.label, "매우 위험")
    }

    func testSafetyLabelsAreThreeLevels() {
        XCTAssertEqual(RiskGrade.safe.safetyLabel, "양호")
        XCTAssertEqual(RiskGrade.caution.safetyLabel, "보통")
        XCTAssertEqual(RiskGrade.danger.safetyLabel, "위험")
        XCTAssertEqual(RiskGrade.severe.safetyLabel, "위험")
    }

    func testActiveFloodForecastOverridesToSevere() {
        XCTAssertEqual(RiskGrade(dhri: 0.1, floodForecastActive: true), .severe)
        XCTAssertEqual(RiskGrade(dhri: 0.1, floodForecastActive: false), .safe)
    }

    // MARK: - 간소화 vs 풀버전 비교 (사용자 보고용)

    /// 실측 스타일 픽스처 5곳으로 두 버전의 DHRI·등급 차이를 표로 출력합니다.
    func testCompareSimplifiedAndFullVersions() {
        // (계곡, 60분 강우 mm, 수위 m, 경보수위 m, 하류 GDT, 상류 GDT, 상류까지 km)
        let fixtures: [(name: String, rain: Double?, level: Double?, alert: Double?,
                        downGDT: Double?, upGDT: Double?, upDistanceKm: Double?)] = [
            ("고선계곡", 0, 0.62, 2.5, 312, 458, 6.2),
            ("대가천계곡", 2.5, 1.10, 2.0, 145, 210, 4.8),
            ("불영계곡", 12.0, 1.85, 2.6, 208, 240, 9.5),
            ("용추계곡", 24.0, 2.40, 2.4, 95, 90, 3.1),   // 상류 후보가 더 낮음 → 폴백
            ("치산계곡", nil, nil, nil, nil, nil, nil)      // 전부 결측
        ]

        print("\n===== DHRI 간소화 vs 풀버전 비교 =====")
        print("계곡          | 간소화 DHRI(등급)     | 풀버전 DHRI(등급)     | 차이")

        for fixture in fixtures {
            let simplified = RiskIndexCalculator.simplified(
                rainfall60m: fixture.rain,
                waterLevel: fixture.level,
                alertLevel: fixture.alert
            )

            var slope: Double?
            if let down = fixture.downGDT, let up = fixture.upGDT,
               let km = fixture.upDistanceKm, up > down {
                slope = (up - down) / (km * 1000)
            }
            let full = RiskIndexCalculator.full(
                rainfall60mUpstream: fixture.rain,
                waterLevel: fixture.level,
                alertLevel: fixture.alert,
                slope: slope
            )

            let difference = full - simplified
            print(
                "\(fixture.name) | " +
                String(format: "%.3f", simplified) + "(\(RiskGrade(dhri: simplified).label)) | " +
                String(format: "%.3f", full) + "(\(RiskGrade(dhri: full).label)) | " +
                String(format: "%+.3f", difference)
            )

            XCTAssertTrue((0...1).contains(simplified))
            XCTAssertTrue((0...1).contains(full))
        }
        print("=====================================\n")
    }
}
