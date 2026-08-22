//
//  DashboardSummaryMapperTests.swift
//  ValleyRiskTests
//

import XCTest
import SwiftUI
@testable import ValleyRisk

/// 요약 파이프라인 결과를 대시보드 표시 모델로 바꾸는 매퍼 테스트입니다.
final class DashboardSummaryMapperTests: XCTestCase {

    // MARK: - 픽스처

    private func makeWaterSummary(
        levelAverage: Double? = 1.2,
        ratioAverage: Double? = 0.4,
        changeAverage: Double? = -0.01,
        rising: Int = 0,
        falling: Int = 11,
        steady: Int = 7,
        matches: [ValleyWaterLevel] = []
    ) -> RegionWaterLevelSummary {
        RegionWaterLevelSummary(
            level: MeasurementSummary(values: [levelAverage]),
            attentionRatio: MeasurementSummary(values: [ratioAverage]),
            change: MeasurementSummary(values: [changeAverage]),
            stationCount: 100,
            matches: matches,
            unmatchedValleyNames: [],
            risingCount: rising,
            fallingCount: falling,
            steadyCount: steady
        )
    }

    private func makeValleyWaterLevel(
        valleyName: String,
        stationCode: String = "2001655",
        waterLevel: Double? = 1.0,
        change: Double? = -0.01,
        attentionLevel: Double? = 2.0,
        alertLevel: Double? = 2.5
    ) -> ValleyWaterLevel {
        ValleyWaterLevel(
            valleyName: valleyName,
            stationCode: stationCode,
            stationName: "관측소",
            distance: 3.2,
            waterLevel: waterLevel,
            observedAt: "202608221800",
            change: change,
            changeSampleCount: 6,
            flowRate: nil,
            attentionLevel: attentionLevel,
            warningLevel: nil,
            alertLevel: alertLevel,
            seriousLevel: nil
        )
    }

    private var noon: Date {
        Calendar(identifier: .gregorian)
            .date(from: DateComponents(year: 2026, month: 8, day: 22, hour: 18, minute: 0))!
    }

    // MARK: - 지역 요약

    func testSummaryUsesDailyTrendForHighlightAndChips() {
        let display = DashboardSummaryMapper.summary(
            now: noon,
            water: makeWaterSummary(changeAverage: 0.3, rising: 9, falling: 1, steady: 2),
            dailyWater: makeWaterSummary(changeAverage: -0.05, rising: 0, falling: 11, steady: 7)
        )
        // 하이라이트·칩·변화량은 하루 기준(dailyWater)을 씁니다.
        XCTAssertEqual(display.headlineHighlight, "낮아지고")
        XCTAssertEqual(display.trend, .falling)
        XCTAssertEqual(display.levelDeltaText, "-0.05m")
        XCTAssertEqual(
            display.trendChips,
            [
                TrendChipDisplay(label: "상승", count: 0),
                TrendChipDisplay(label: "하강", count: 11),
                TrendChipDisplay(label: "유지", count: 7)
            ]
        )
        XCTAssertEqual(display.dateText, "8월 22일 토요일")
        XCTAssertEqual(display.updatedTimeText, "18:00")
    }

    func testSummaryRisingHighlight() {
        let display = DashboardSummaryMapper.summary(
            now: noon,
            water: makeWaterSummary(),
            dailyWater: makeWaterSummary(changeAverage: 0.12)
        )
        XCTAssertEqual(display.headlineHighlight, "높아지고")
        XCTAssertEqual(display.trend, .rising)
    }

    func testSummarySteadyHighlightWithinDeadband() {
        let display = DashboardSummaryMapper.summary(
            now: noon,
            water: makeWaterSummary(),
            dailyWater: makeWaterSummary(changeAverage: 0.002)
        )
        XCTAssertEqual(display.headlineHighlight, "유지되고")
        XCTAssertEqual(display.trend, .steady)
    }

    func testGaugeRatioFollowsTrend() {
        // 낮아짐 → 바닥 24pt, 유지 → 절반, 높아짐 → 위 24pt만 남김
        let falling = DashboardSummaryMapper.summary(
            now: noon, water: nil, dailyWater: makeWaterSummary(changeAverage: -0.05)
        )
        XCTAssertEqual(falling.gaugeFillRatio, 24 / 117, accuracy: 0.001)

        let steady = DashboardSummaryMapper.summary(
            now: noon, water: nil, dailyWater: makeWaterSummary(changeAverage: 0.0)
        )
        XCTAssertEqual(steady.gaugeFillRatio, 0.5, accuracy: 0.001)

        let rising = DashboardSummaryMapper.summary(
            now: noon, water: nil, dailyWater: makeWaterSummary(changeAverage: 0.3)
        )
        XCTAssertEqual(rising.gaugeFillRatio, (117 - 24) / 117, accuracy: 0.001)
    }

    func testSummaryWithNoDataFallsBackToNeutral() {
        let display = DashboardSummaryMapper.summary(now: noon, water: nil, dailyWater: nil)
        XCTAssertEqual(display.headlineHighlight, "유지되고")
        XCTAssertEqual(display.gaugeFillRatio, 0.5, accuracy: 0.001)
        XCTAssertEqual(display.levelDeltaText, "0.00m")
    }

    // MARK: - 계곡 카드

    func testRiskCardsJoinSortAndFormat() {
        let valleys = [
            ValleyPoint(name: "고선계곡", coordinate: GeoCoordinate(latitude: 36.98, longitude: 128.96)),
            ValleyPoint(name: "대가천계곡", coordinate: GeoCoordinate(latitude: 35.83, longitude: 128.20))
        ]
        let samples = [
            WeatherGridSample(valleyName: "고선계곡", gridX: 94, gridY: 115,
                              temperature: 23.9, windSpeed: 0.5, precipitationCode: 0),
            WeatherGridSample(valleyName: "대가천계곡", gridX: 82, gridY: 89,
                              temperature: 25.0, windSpeed: 1.0, precipitationCode: 0)
        ]
        // 대가천이 수위/경보수위 비율이 높아 DHRI가 더 큼 → 첫 카드
        let water = makeWaterSummary(matches: [
            makeValleyWaterLevel(valleyName: "고선계곡", stationCode: "A", waterLevel: 0.5, alertLevel: 2.5),
            makeValleyWaterLevel(valleyName: "대가천계곡", stationCode: "B", waterLevel: 2.4, alertLevel: 2.5)
        ])
        let details: [String: DashboardValleyDetail] = [
            "고선계곡": DashboardValleyDetail(
                address: "경상북도 봉화군 소천면 고선리",
                imageURL: URL(string: "https://example.com/goseon.jpg")
            ),
            "대가천계곡": DashboardValleyDetail(address: "경상북도 성주군", imageURL: nil)
        ]

        let cards = DashboardSummaryMapper.riskCards(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: nil,
            depth: nil,
            floodStatuses: nil,
            details: details,
            facilityTags: { _ in ["인명 구조함"] }
        )

        XCTAssertEqual(cards.count, 2)
        XCTAssertEqual(cards[0].name, "대가천계곡")
        XCTAssertEqual(cards[1].name, "고선계곡")

        let goseon = cards[1]
        XCTAssertEqual(goseon.address, "경상북도 봉화군 소천면 고선리")
        XCTAssertEqual(goseon.imageURL, URL(string: "https://example.com/goseon.jpg"))
        XCTAssertEqual(goseon.facilityTags, ["인명 구조함"])
        XCTAssertEqual(goseon.metrics.first { $0.label == "수위" }?.value, "0.50m")
        XCTAssertEqual(goseon.metrics.first { $0.label == "수위" }?.detail, "(-0.01m/60분)")
        XCTAssertEqual(goseon.metrics.first { $0.label == "기온" }?.value, "23.9℃")
        XCTAssertEqual(goseon.metrics.first { $0.label == "풍속" }?.value, "0.5m/s")
        // 수심 자료 없음 → "—"
        XCTAssertEqual(goseon.metrics.first { $0.label == "수심" }?.value, "—")
    }

    func testRiskCardsExcludeValleysWithoutWaterMatch() {
        let valleys = [ValleyPoint(name: "무관측계곡", coordinate: GeoCoordinate(latitude: 36, longitude: 128))]
        let samples = [
            WeatherGridSample(valleyName: "무관측계곡", gridX: 1, gridY: 1,
                              temperature: 20, windSpeed: 1, precipitationCode: 0)
        ]
        let cards = DashboardSummaryMapper.riskCards(
            valleys: valleys,
            samples: samples,
            water: makeWaterSummary(matches: []),
            rain: nil,
            depth: nil,
            floodStatuses: nil,
            details: [:],
            facilityTags: { _ in [] }
        )
        XCTAssertTrue(cards.isEmpty)
    }

    // MARK: - 검색 리스트

    func testRegionParsing() {
        XCTAssertEqual(DashboardSummaryMapper.region(fromAddress: "경상북도 봉화군 소천면 고선리"), "봉화")
        XCTAssertEqual(DashboardSummaryMapper.region(fromAddress: "경상북도 포항시 북구"), "포항")
        XCTAssertEqual(DashboardSummaryMapper.region(fromAddress: nil), "기타")
    }

    func testListItemsIncludeAllValleysWithoutCap() {
        // 수위 관측소가 안 걸린 계곡도 리스트에는 포함됩니다. (카드와 다름)
        let valleys = [
            ValleyPoint(name: "고선계곡", coordinate: GeoCoordinate(latitude: 36.98, longitude: 128.96)),
            ValleyPoint(name: "무관측계곡", coordinate: GeoCoordinate(latitude: 36.0, longitude: 128.0))
        ]
        let samples = [
            WeatherGridSample(valleyName: "고선계곡", gridX: 94, gridY: 115,
                              temperature: 23.9, windSpeed: 0.5, precipitationCode: 0),
            WeatherGridSample(valleyName: "무관측계곡", gridX: 1, gridY: 1,
                              temperature: 20.0, windSpeed: 1.0, precipitationCode: 0)
        ]
        let water = makeWaterSummary(matches: [
            makeValleyWaterLevel(valleyName: "고선계곡", stationCode: "A", waterLevel: 2.4, alertLevel: 2.5)
        ])
        let details: [String: DashboardValleyDetail] = [
            "고선계곡": DashboardValleyDetail(address: "경상북도 봉화군 소천면 고선리", imageURL: nil),
            "무관측계곡": DashboardValleyDetail(address: "경상북도 성주군 수륜면", imageURL: nil)
        ]

        let items = DashboardSummaryMapper.listItems(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: nil,
            depth: nil,
            floodStatuses: nil,
            details: details,
            facilityTags: { _ in [] }
        )

        XCTAssertEqual(items.count, 2)
        let goseon = items.first { $0.name == "고선계곡" }!
        XCTAssertEqual(goseon.region, "봉화")
        XCTAssertGreaterThan(goseon.dhri, 0.5)

        let unmatched = items.first { $0.name == "무관측계곡" }!
        XCTAssertEqual(unmatched.region, "성주")
        XCTAssertEqual(unmatched.riskGrade, .safe)
    }

    func testRegionsAreUniqueSortedWithAllFirst() {
        let items = [
            ("가계곡", "울진"), ("나계곡", "봉화"), ("다계곡", "봉화"), ("라계곡", "성주")
        ].map { name, region in
            ValleyListItemDisplay(
                id: name, name: name, address: "경상북도", region: region,
                facilityTags: [], riskGrade: .safe, dhri: 0.1, imageURL: nil, imageName: nil
            )
        }
        XCTAssertEqual(
            DashboardSummaryMapper.regions(from: items),
            ["전체", "봉화", "성주", "울진"]
        )
    }

    func testRiskCardsSortByDistanceWhenUserLocationProvided() {
        // 고선(봉화, 북쪽)이 DHRI는 더 높지만, 사용자 위치가 성주 근처면 대가천이 먼저 옵니다.
        let valleys = [
            ValleyPoint(name: "고선계곡", coordinate: GeoCoordinate(latitude: 36.98, longitude: 128.96)),
            ValleyPoint(name: "대가천계곡", coordinate: GeoCoordinate(latitude: 35.83, longitude: 128.20))
        ]
        let samples = [
            WeatherGridSample(valleyName: "고선계곡", gridX: 94, gridY: 115,
                              temperature: 23.9, windSpeed: 0.5, precipitationCode: 0),
            WeatherGridSample(valleyName: "대가천계곡", gridX: 82, gridY: 89,
                              temperature: 25.0, windSpeed: 1.0, precipitationCode: 0)
        ]
        let water = makeWaterSummary(matches: [
            makeValleyWaterLevel(valleyName: "고선계곡", stationCode: "A", waterLevel: 2.4, alertLevel: 2.5),
            makeValleyWaterLevel(valleyName: "대가천계곡", stationCode: "B", waterLevel: 0.5, alertLevel: 2.5)
        ])

        let cards = DashboardSummaryMapper.riskCards(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: nil,
            depth: nil,
            floodStatuses: nil,
            details: [:],
            facilityTags: { _ in [] },
            userLocation: GeoCoordinate(latitude: 35.85, longitude: 128.25)
        )

        XCTAssertEqual(cards.map(\.name), ["대가천계곡", "고선계곡"])
    }

    func testRiskCardsFallBackToRiskOrderWithoutUserLocation() {
        let valleys = [
            ValleyPoint(name: "고선계곡", coordinate: GeoCoordinate(latitude: 36.98, longitude: 128.96)),
            ValleyPoint(name: "대가천계곡", coordinate: GeoCoordinate(latitude: 35.83, longitude: 128.20))
        ]
        let samples = [
            WeatherGridSample(valleyName: "고선계곡", gridX: 94, gridY: 115,
                              temperature: 23.9, windSpeed: 0.5, precipitationCode: 0),
            WeatherGridSample(valleyName: "대가천계곡", gridX: 82, gridY: 89,
                              temperature: 25.0, windSpeed: 1.0, precipitationCode: 0)
        ]
        let water = makeWaterSummary(matches: [
            makeValleyWaterLevel(valleyName: "고선계곡", stationCode: "A", waterLevel: 2.4, alertLevel: 2.5),
            makeValleyWaterLevel(valleyName: "대가천계곡", stationCode: "B", waterLevel: 0.5, alertLevel: 2.5)
        ])

        let cards = DashboardSummaryMapper.riskCards(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: nil,
            depth: nil,
            floodStatuses: nil,
            details: [:],
            facilityTags: { _ in [] },
            userLocation: nil
        )

        XCTAssertEqual(cards.map(\.name), ["고선계곡", "대가천계곡"])
    }

    // MARK: - 예측(안내) 문구

    func testNoticeTextRainAlwaysWins() {
        XCTAssertEqual(
            DashboardSummaryMapper.noticeText(isPrecipitating: true, waterLevelChange: 0.0),
            DashboardSummaryMapper.rainNoticeText
        )
    }

    func testNoticeTextClearCalmUnderThreshold() {
        XCTAssertEqual(
            DashboardSummaryMapper.noticeText(isPrecipitating: false, waterLevelChange: 0.01),
            DashboardSummaryMapper.clearCalmNoticeText
        )
        XCTAssertEqual(
            DashboardSummaryMapper.noticeText(isPrecipitating: false, waterLevelChange: nil),
            DashboardSummaryMapper.clearCalmNoticeText
        )
    }

    func testNoticeTextClearActiveAtThreshold() {
        // 하강도 절댓값 기준으로 판정합니다.
        XCTAssertEqual(
            DashboardSummaryMapper.noticeText(isPrecipitating: false, waterLevelChange: -0.05),
            DashboardSummaryMapper.clearActiveNoticeText
        )
        XCTAssertEqual(
            DashboardSummaryMapper.noticeText(isPrecipitating: false, waterLevelChange: 0.12),
            DashboardSummaryMapper.clearActiveNoticeText
        )
    }

    func testRiskCardsFloodForecastPromotesToSevere() {
        let valleys = [ValleyPoint(name: "고선계곡", coordinate: GeoCoordinate(latitude: 36.98, longitude: 128.96))]
        let samples = [
            WeatherGridSample(valleyName: "고선계곡", gridX: 94, gridY: 115,
                              temperature: 23.9, windSpeed: 0.5, precipitationCode: 0)
        ]
        let water = makeWaterSummary(matches: [
            makeValleyWaterLevel(valleyName: "고선계곡", stationCode: "A", waterLevel: 0.2, alertLevel: 2.5)
        ])
        let flood = FloodForecastStatus(
            stationCode: "A", stationName: "관측소", riverName: nil,
            kind: "홍수주의보", announcedAt: nil, forecastAt: nil
        )
        let cards = DashboardSummaryMapper.riskCards(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: nil,
            depth: nil,
            floodStatuses: ["A": flood],
            details: [:],
            facilityTags: { _ in [] }
        )
        XCTAssertEqual(cards.first?.riskGrade, .severe)
        XCTAssertEqual(cards.first?.riskLabel, "위험")
    }
}
