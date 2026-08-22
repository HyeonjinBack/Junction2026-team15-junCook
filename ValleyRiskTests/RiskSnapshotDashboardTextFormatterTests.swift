//
//  RiskSnapshotDashboardTextFormatterTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

final class RiskSnapshotDashboardTextFormatterTests: XCTestCase {
    func testWangpicheonSnapshotRendersSameBlockAsValleyDetailLog() {
        let snapshot = makeWangpicheonSnapshot()

        let text = RiskSnapshotDashboardTextFormatter.text(
            for: snapshot,
            index: 12
        )

        XCTAssertEqual(
            text,
            """
            [12] 왕피천 (경북 동해안 국가지질공원) (격자 100,113)
            기온 21.0℃ | 풍속 1.9m/s | 강수형태 없음
            수위 2.34m (변화 없음/60분) | 주의수위 대비 67% | 울진군(금매2교) 7.7km | 04:10 관측
              유량 0.00㎥/s | 관측 7건 | 기준수위 주의 3.50m · 경계 4.10m · 경보 4.70m · 심각 5.42m
            강수 10분 0.0mm / 60분 누적 0.0mm (7건) | 봉화군(분천리) 16.6km | 04:10 관측
            수심 얕은 곳 1.0m / 깊은 곳 2.0m | 얕아 보이나 깊은 구간 | 굴구지2 4.5km
            """
        )
    }

    func testGeminiInputIncludesSelectedValleyDetailBlockAndStructuredSnapshot() throws {
        let snapshot = makeWangpicheonSnapshot()

        let input = try GeminiChatPrompt.makeInput(
            question: "왕피천 수심이 어느 정도야?",
            snapshot: snapshot,
            previousIntents: [.actualDepth]
        )
        let root = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(input.utf8)) as? [String: Any]
        )
        let encodedSnapshot = try XCTUnwrap(
            root["selected_risk_snapshot"] as? [String: Any]
        )
        let context = try XCTUnwrap(root["dashboard_context_text"] as? String)

        XCTAssertEqual(
            context,
            RiskSnapshotDashboardTextFormatter.text(for: snapshot)
        )
        XCTAssertTrue(context.hasPrefix("왕피천 (경북 동해안 국가지질공원) (격자 100,113)"))
        XCTAssertTrue(context.contains("수심 얕은 곳 1.0m / 깊은 곳 2.0m"))
        XCTAssertTrue(context.contains("얕아 보이나 깊은 구간 | 굴구지2 4.5km"))
        XCTAssertEqual(
            (encodedSnapshot["valley"] as? [String: Any])?["name"] as? String,
            "왕피천 (경북 동해안 국가지질공원)"
        )

        let water = try XCTUnwrap(encodedSnapshot["water"] as? [String: Any])
        let reference = try XCTUnwrap(
            water["water_play_reference"] as? [String: Any]
        )
        XCTAssertEqual(reference["average_depth_meters"] as? Double, 1.0)
        XCTAssertEqual(reference["maximum_depth_meters"] as? Double, 2.0)
        XCTAssertEqual(reference["area_name"] as? String, "굴구지2")
    }
}

private extension RiskSnapshotDashboardTextFormatterTests {
    func makeWangpicheonSnapshot() -> RiskSnapshot {
        RiskSnapshot(
            snapshotID: "risk-wangpicheon-202608230410",
            generatedAt: "2026-08-23T04:11:00+09:00",
            valley: .init(
                id: "wangpicheon",
                name: "왕피천 (경북 동해안 국가지질공원)",
                latitude: 36.96,
                longitude: 129.26
            ),
            weatherObservation: .init(
                availability: .available,
                source: "기상청 APIHub 10분 실황",
                observedAt: "2026-08-23T04:10:00+09:00",
                precipitationType: "없음",
                oneHourRainfallMillimeters: nil,
                temperatureCelsius: 21.0,
                windSpeedMetersPerSecond: 1.9,
                gridX: 100,
                gridY: 113
            ),
            water: .init(
                stationObservation: .init(
                    availability: .available,
                    source: "한강홍수통제소 표준수문DB 수위",
                    stationCode: "2001670",
                    stationName: "울진군(금매2교)",
                    observedAt: "2026-08-23T04:10:00+09:00",
                    waterLevelMeters: 2.34,
                    matchDistanceKilometers: 7.7,
                    changeSixtyMinuteMeters: 0,
                    changeSinceStartOfDayMeters: 0,
                    changeSampleCount: 7,
                    dailyChangeSampleCount: 25,
                    flowRateCubicMetersPerSecond: 0,
                    attentionLevelMeters: 3.5,
                    warningLevelMeters: 4.1,
                    alertLevelMeters: 4.7,
                    seriousLevelMeters: 5.42,
                    attentionRatio: 2.34 / 3.5
                ),
                valleyEstimate: .init(
                    availability: .unavailable,
                    calculatedAt: nil,
                    referenceObservationAt: nil,
                    waterLevelMeters: nil,
                    methodVersion: nil
                ),
                actualDepth: .init(
                    availability: .unavailable,
                    source: nil,
                    measuredAt: nil,
                    depthMeters: nil
                ),
                predictions: .init(
                    availability: .unavailable,
                    calculatedAt: nil,
                    methodVersion: nil,
                    values: []
                ),
                waterPlayReference: .init(
                    availability: .available,
                    source: "생활안전지도 물놀이관리지역",
                    retrievedAt: "2026-08-23T04:11:00+09:00",
                    areaName: "굴구지2",
                    placeType: "계곡",
                    matchDistanceKilometers: 4.5,
                    averageDepthMeters: 1.0,
                    maximumDepthMeters: 2.0,
                    isDangerZone: false,
                    isDeceptive: true
                )
            ),
            riskAssessment: .init(
                availability: .available,
                assessedAt: "2026-08-23T04:11:00+09:00",
                grade: "보통",
                reasons: [],
                recommendedActions: []
            ),
            rainfallObservation: .init(
                availability: .available,
                source: "한강홍수통제소 표준수문DB 우량",
                observedAt: "2026-08-23T04:10:00+09:00",
                retrievedAt: "2026-08-23T04:11:00+09:00",
                stationCode: "1001670",
                stationName: "봉화군(분천리)",
                matchDistanceKilometers: 16.6,
                latestTenMinuteMillimeters: 0,
                accumulatedSixtyMinuteMillimeters: 0,
                sampleCount: 7
            ),
            floodForecast: .init(
                availability: .available,
                source: "한강홍수통제소 홍수예보",
                retrievedAt: "2026-08-23T04:11:00+09:00",
                stationCode: "2001670",
                stationName: "울진군(금매2교)",
                riverName: nil,
                kind: nil,
                isActive: false,
                announcedAt: nil,
                forecastAt: nil
            )
        )
    }
}
