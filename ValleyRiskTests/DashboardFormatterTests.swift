//
//  DashboardFormatterTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

/// 대시보드 표시용 문자열 포맷 로직 테스트입니다.
///
/// 기댓값은 Figma Home 디자인(node 174:991)에 표기된 실제 문자열을 그대로 사용합니다.
final class DashboardFormatterTests: XCTestCase {

    // MARK: - 수위 변화량

    func testDeltaTextNegative() {
        XCTAssertEqual(DashboardFormatter.deltaText(-0.01), "-0.01m")
    }

    func testDeltaTextPositiveHasPlusSign() {
        XCTAssertEqual(DashboardFormatter.deltaText(0.5), "+0.50m")
    }

    func testDeltaTextZeroHasNoSign() {
        XCTAssertEqual(DashboardFormatter.deltaText(0), "0.00m")
    }

    // MARK: - 수위 + 변화량 행

    func testLevelWithChange() {
        XCTAssertEqual(
            DashboardFormatter.levelWithChange(level: 2.1, change: -0.01, windowMinutes: 60),
            "2.10m(-0.01m/60분)"
        )
    }

    // MARK: - 단일 측정값

    func testDepthRange() {
        XCTAssertEqual(DashboardFormatter.depthRange(minimum: 1.0, maximum: 2.0), "1.0m~2.0m")
    }

    func testTemperature() {
        XCTAssertEqual(DashboardFormatter.temperature(23.9), "23.9℃")
    }

    func testWindSpeed() {
        XCTAssertEqual(DashboardFormatter.windSpeed(0.5), "0.5m/s")
    }

    // MARK: - 날짜/시각

    func testKoreanDate() {
        let components = DateComponents(year: 2026, month: 8, day: 22)
        let date = Calendar(identifier: .gregorian).date(from: components)!
        XCTAssertEqual(DashboardFormatter.koreanDate(date), "8월 22일 토요일")
    }

    func testClockTime() {
        let components = DateComponents(year: 2026, month: 8, day: 22, hour: 18, minute: 0)
        let date = Calendar(identifier: .gregorian).date(from: components)!
        XCTAssertEqual(DashboardFormatter.clockTime(date), "18:00")
    }

    // MARK: - 예측 문장

    func testPredictionSentence() {
        XCTAssertEqual(
            DashboardFormatter.predictionSentence(hours: 6, delta: 0.5),
            "6시간 이내 수위 변화가 +0.50m로 예측돼요"
        )
    }
}
