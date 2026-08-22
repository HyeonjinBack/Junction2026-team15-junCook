//
//  RiskSnapshotDashboardMapperTests.swift
//  ValleyRiskTests
//

import XCTest
@testable import ValleyRisk

final class RiskSnapshotDashboardMapperTests: XCTestCase {
    func testBinggyeDashboardInputsMapToRiskSnapshot() throws {
        let snapshot = try makeMappedBinggyeSnapshot()

        XCTAssertEqual(snapshot.schemaVersion, "risk-context-v2")
        XCTAssertTrue(snapshot.snapshotID.hasPrefix("risk-binggye-"))
        XCTAssertNotEqual(snapshot.snapshotID, "initial-binggye")
        XCTAssertEqual(snapshot.generatedAt, generatedAt)

        XCTAssertEqual(snapshot.valley.id, "binggye")
        XCTAssertEqual(snapshot.valley.name, "빙계계곡")
        XCTAssertEqual(snapshot.valley.latitude, 36.284)
        XCTAssertEqual(snapshot.valley.longitude, 128.766)
        XCTAssertEqual(snapshot.valley.address, "경상북도 의성군 춘산면 빙계리")
        XCTAssertEqual(snapshot.valley.region, "의성")
        XCTAssertEqual(snapshot.valley.imageURL, "https://example.com/binggye.jpg")

        let weather = snapshot.weatherObservation
        XCTAssertEqual(weather.availability, .available)
        XCTAssertEqual(weather.source, "기상청 APIHub 10분 실황")
        XCTAssertEqual(weather.observedAt, weatherObservedAt)
        XCTAssertEqual(weather.precipitationType, "없음")
        XCTAssertNil(weather.oneHourRainfallMillimeters)
        XCTAssertEqual(weather.temperatureCelsius, 22.6)
        XCTAssertEqual(weather.windSpeedMetersPerSecond, 0.7)
        XCTAssertEqual(weather.gridX, 91)
        XCTAssertEqual(weather.gridY, 98)

        let station = snapshot.water.stationObservation
        XCTAssertEqual(station.availability, .unavailable)
        XCTAssertEqual(station.source, "한강홍수통제소 표준수문DB 수위")
        XCTAssertEqual(station.stationCode, "2001655")
        XCTAssertEqual(station.stationName, "가음")
        XCTAssertNil(station.observedAt)
        XCTAssertNil(station.waterLevelMeters)
        XCTAssertEqual(station.matchDistanceKilometers, 1.7)
        XCTAssertNil(station.changeSixtyMinuteMeters)
        XCTAssertNil(station.changeSinceStartOfDayMeters)
        XCTAssertEqual(station.changeSampleCount, 0)
        XCTAssertEqual(station.dailyChangeSampleCount, 0)
        XCTAssertNil(station.flowRateCubicMetersPerSecond)
        XCTAssertNil(station.attentionLevelMeters)
        XCTAssertNil(station.warningLevelMeters)
        XCTAssertNil(station.alertLevelMeters)
        XCTAssertNil(station.seriousLevelMeters)
        XCTAssertNil(station.attentionRatio)

        // 물놀이관리지역 등록값은 현장 실측 수심으로 바꾸지 않습니다.
        XCTAssertEqual(snapshot.water.actualDepth.availability, .unavailable)
        XCTAssertNil(snapshot.water.actualDepth.depthMeters)
        XCTAssertNil(snapshot.water.actualDepthRange)
        XCTAssertEqual(snapshot.water.valleyEstimate.availability, .unavailable)
        XCTAssertEqual(snapshot.water.predictions.availability, .unavailable)

        let rainfall = snapshot.rainfallObservation
        XCTAssertEqual(rainfall.availability, .available)
        XCTAssertEqual(rainfall.source, "한강홍수통제소 표준수문DB 우량")
        XCTAssertEqual(rainfall.observedAt, "2026-08-23T03:20:00+09:00")
        XCTAssertEqual(rainfall.retrievedAt, generatedAt)
        XCTAssertEqual(rainfall.stationCode, "4001655")
        XCTAssertEqual(rainfall.stationName, "군위군(읍내리)")
        XCTAssertEqual(rainfall.matchDistanceKilometers, 7.0)
        XCTAssertEqual(rainfall.latestTenMinuteMillimeters, 0)
        XCTAssertEqual(rainfall.accumulatedSixtyMinuteMillimeters, 0)
        XCTAssertEqual(rainfall.sampleCount, 7)

        let depth = snapshot.water.waterPlayReference
        XCTAssertEqual(depth.availability, .available)
        XCTAssertEqual(depth.source, "생활안전지도 물놀이관리지역")
        XCTAssertEqual(depth.retrievedAt, generatedAt)
        XCTAssertEqual(depth.areaName, "빙계계곡 2구역")
        XCTAssertEqual(depth.placeType, "계곡")
        XCTAssertEqual(depth.matchDistanceKilometers, 0.1)
        XCTAssertEqual(depth.averageDepthMeters, 0.5)
        XCTAssertEqual(depth.maximumDepthMeters, 1.0)
        XCTAssertEqual(depth.isDangerZone, false)
        XCTAssertEqual(depth.isDeceptive, false)

        let flood = snapshot.floodForecast
        XCTAssertEqual(flood.availability, .available)
        XCTAssertEqual(flood.retrievedAt, generatedAt)
        XCTAssertEqual(flood.stationCode, "2001655")
        XCTAssertEqual(flood.stationName, "가음")
        XCTAssertEqual(flood.isActive, false)
        XCTAssertNil(flood.kind)

        let facilities = snapshot.safetyFacilities
        XCTAssertEqual(facilities.availability, .available)
        XCTAssertEqual(facilities.retrievedAt, generatedAt)
        XCTAssertEqual(facilities.matchRadiusKilometers, 5)
        XCTAssertEqual(facilities.tags, ["인명 구조함", "위험표지판"])
        XCTAssertEqual(
            facilities.rescueBoxCoordinates,
            [.init(latitude: 36.285, longitude: 128.767)]
        )

        let regional = snapshot.regionalDashboardSummary
        XCTAssertEqual(regional.availability, .unavailable)
        XCTAssertEqual(regional.calculatedAt, generatedAt)
        XCTAssertEqual(regional.recentWindowMinutes, 60)
        XCTAssertEqual(regional.displayedChangeBasis, "unavailable")
        XCTAssertEqual(regional.waterStationCount, 1)
        XCTAssertEqual(regional.matchedValleyCount, 1)
        XCTAssertTrue(regional.unmatchedValleyNames.isEmpty)

        let risk = snapshot.riskAssessment
        XCTAssertEqual(risk.availability, .unavailable)
        XCTAssertEqual(risk.assessedAt, generatedAt)
        XCTAssertEqual(try XCTUnwrap(risk.dhri), 0.16, accuracy: 0.000_001)
        XCTAssertEqual(risk.grade, "안전")
        XCTAssertEqual(risk.safetyLabel, "양호")
        XCTAssertEqual(risk.methodVersion, "dhri-simplified-v1")
        XCTAssertEqual(
            risk.missingInputs,
            [
                "water.station_observation.water_level_meters",
                "water.station_observation.observed_at",
                "water.station_observation.alert_level_meters"
            ]
        )
        XCTAssertTrue(risk.reasons.contains { $0.contains("부분 계산값") })
        XCTAssertEqual(risk.recommendedActions, ["현장 통제에 따르세요."])
    }

    func testBinggyeWaterPlayReferenceIsIncludedInGeminiJSON() throws {
        let snapshot = try makeMappedBinggyeSnapshot()
        let input = try GeminiChatPrompt.makeInput(
            question: "빙계계곡 수심은 어느 정도야?",
            snapshot: snapshot,
            previousIntents: [.actualDepth]
        )
        let root = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(input.utf8)) as? [String: Any]
        )
        let encodedSnapshot = try XCTUnwrap(
            root["selected_risk_snapshot"] as? [String: Any]
        )
        let water = try XCTUnwrap(encodedSnapshot["water"] as? [String: Any])
        let reference = try XCTUnwrap(
            water["water_play_reference"] as? [String: Any]
        )

        XCTAssertEqual(encodedSnapshot["schema_version"] as? String, "risk-context-v2")
        XCTAssertEqual(reference["availability"] as? String, "available")
        XCTAssertEqual(reference["source"] as? String, "생활안전지도 물놀이관리지역")
        XCTAssertEqual(reference["retrieved_at"] as? String, generatedAt)
        XCTAssertEqual(reference["area_name"] as? String, "빙계계곡 2구역")
        XCTAssertEqual(reference["place_type"] as? String, "계곡")
        XCTAssertEqual(reference["match_distance_kilometers"] as? Double, 0.1)
        XCTAssertEqual(reference["average_depth_meters"] as? Double, 0.5)
        XCTAssertEqual(reference["maximum_depth_meters"] as? Double, 1.0)
        XCTAssertEqual(reference["is_danger_zone"] as? Bool, false)
        XCTAssertEqual(reference["is_deceptive"] as? Bool, false)
        XCTAssertEqual(root["previous_intents"] as? [String], ["actualDepth"])
        XCTAssertFalse(input.contains("+0.50m"))
        XCTAssertFalse(input.contains("6시간 이내"))
    }

    func testUnavailableActualDepthUsesRegisteredDepthOnlyAsReference() throws {
        let snapshot = try makeMappedBinggyeSnapshot()

        let answer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.actualDepth],
            snapshot: snapshot
        )

        XCTAssertTrue(answer.contains("현재 빙계계곡의 현장 실제 수심 정보를 확인할 수 없습니다"))
        XCTAssertTrue(answer.contains("빙계계곡 2구역"))
        XCTAssertTrue(answer.contains("계곡에서 약 0.1km 거리"))
        XCTAssertTrue(answer.contains("등록 평균 수심 0.5m"))
        XCTAssertTrue(answer.contains("등록 최대 수심 1m"))
        XCTAssertTrue(answer.contains("참고값"))
        XCTAssertTrue(answer.contains("현재 현장 수심이 아닙니다"))
        XCTAssertFalse(answer.contains("현재 현장 수심은 0.5m"))
        XCTAssertFalse(answer.contains("실제 수심은 0.5m"))
    }

    func testCompleteHydrologyAndActiveFloodMapToAvailableRiskAssessment() throws {
        let snapshot = try makeFullyMappedBinggyeSnapshot()
        let station = snapshot.water.stationObservation

        XCTAssertEqual(station.availability, .available)
        XCTAssertEqual(station.stationCode, "2001655")
        XCTAssertEqual(station.stationName, "가음")
        XCTAssertEqual(station.observedAt, "2026-08-23T03:20:00+09:00")
        XCTAssertEqual(station.waterLevelMeters, 1.2)
        XCTAssertEqual(station.matchDistanceKilometers, 1.7)
        XCTAssertEqual(station.changeSixtyMinuteMeters, 0.1)
        XCTAssertEqual(station.changeSinceStartOfDayMeters, 0.25)
        XCTAssertEqual(station.changeSampleCount, 7)
        XCTAssertEqual(station.dailyChangeSampleCount, 22)
        XCTAssertEqual(station.flowRateCubicMetersPerSecond, 12.3)
        XCTAssertEqual(station.attentionLevelMeters, 2.0)
        XCTAssertEqual(station.warningLevelMeters, 2.5)
        XCTAssertEqual(station.alertLevelMeters, 3.0)
        XCTAssertEqual(station.seriousLevelMeters, 3.5)
        XCTAssertEqual(try XCTUnwrap(station.attentionRatio), 0.6, accuracy: 0.000_001)

        let flood = snapshot.floodForecast
        XCTAssertEqual(flood.availability, .available)
        XCTAssertEqual(flood.source, "한강홍수통제소 홍수예보")
        XCTAssertEqual(flood.retrievedAt, generatedAt)
        XCTAssertEqual(flood.stationCode, "2001655")
        XCTAssertEqual(flood.stationName, "가음")
        XCTAssertEqual(flood.riverName, "위천")
        XCTAssertEqual(flood.kind, "홍수주의보 발령")
        XCTAssertEqual(flood.isActive, true)
        XCTAssertEqual(flood.announcedAt, "2026-08-23T03:10:00+09:00")
        XCTAssertEqual(flood.forecastAt, "2026-08-23T04:00:00+09:00")

        let risk = snapshot.riskAssessment
        XCTAssertEqual(risk.availability, .available)
        XCTAssertEqual(risk.assessedAt, generatedAt)
        XCTAssertEqual(try XCTUnwrap(risk.dhri), 0.32, accuracy: 0.000_001)
        XCTAssertEqual(risk.grade, "매우 위험")
        XCTAssertEqual(risk.safetyLabel, "위험")
        XCTAssertTrue(risk.missingInputs.isEmpty)
        XCTAssertTrue(risk.reasons.contains { $0.contains("홍수예보") })
        XCTAssertEqual(risk.methodVersion, "dhri-simplified-v1")

        let regional = snapshot.regionalDashboardSummary
        XCTAssertEqual(regional.availability, .available)
        XCTAssertEqual(regional.averageWaterLevelMeters, 1.2)
        XCTAssertEqual(try XCTUnwrap(regional.averageAttentionRatio), 0.6, accuracy: 0.000_001)
        XCTAssertEqual(regional.recentChangeAverageMeters, 0.1)
        XCTAssertEqual(regional.todayChangeAverageMeters, 0.25)
        XCTAssertEqual(regional.displayedChangeMeters, 0.25)
        XCTAssertEqual(regional.displayedChangeBasis, "since_start_of_day")
        XCTAssertEqual(regional.risingCount, 1)
        XCTAssertEqual(regional.fallingCount, 0)
        XCTAssertEqual(regional.steadyCount, 0)
    }
}

private extension RiskSnapshotDashboardMapperTests {
    var generatedAt: String { "2026-08-23T03:30:00+09:00" }
    var weatherObservedAt: String { "2026-08-23T03:20:00+09:00" }

    func makeMappedBinggyeSnapshot() throws -> RiskSnapshot {
        let snapshots = RiskSnapshotDashboardMapper.merging(
            snapshots: [makeInitialBinggyeSnapshot()],
            generatedAt: generatedAt,
            weatherObservedAt: weatherObservedAt,
            samples: [
                WeatherGridSample(
                    valleyName: "빙계계곡",
                    gridX: 91,
                    gridY: 98,
                    temperature: 22.6,
                    windSpeed: 0.7,
                    precipitationCode: 0
                )
            ],
            water: makeWaterSummary(),
            dailyWater: nil,
            rain: makeRainfallSummary(),
            depth: makeWaterPlaySummary(),
            floodStatuses: [:],
            details: [
                "빙계계곡": DashboardValleyDetail(
                    address: "경상북도 의성군 춘산면 빙계리",
                    imageURL: URL(string: "https://example.com/binggye.jpg")
                )
            ],
            facilityTags: { _ in ["인명 구조함", "위험표지판"] },
            rescueBoxCoordinates: { _ in
                [GeoCoordinate(latitude: 36.285, longitude: 128.767)]
            }
        )

        XCTAssertEqual(snapshots.count, 1)
        return try XCTUnwrap(snapshots.first)
    }

    func makeFullyMappedBinggyeSnapshot() throws -> RiskSnapshot {
        let currentWater = makeCompleteWaterSummary(
            change: 0.1,
            sampleCount: 7
        )
        let dailyWater = makeCompleteWaterSummary(
            change: 0.25,
            sampleCount: 22
        )
        let flood = FloodForecastStatus(
            stationCode: "2001655",
            stationName: "가음",
            riverName: "위천",
            kind: "홍수주의보 발령",
            announcedAt: "202608230310",
            forecastAt: "202608230400"
        )
        let snapshots = RiskSnapshotDashboardMapper.merging(
            snapshots: [makeInitialBinggyeSnapshot()],
            generatedAt: generatedAt,
            weatherObservedAt: weatherObservedAt,
            samples: [],
            water: currentWater,
            dailyWater: dailyWater,
            rain: makeRainfallSummary(),
            depth: makeWaterPlaySummary(),
            floodStatuses: [flood.stationCode: flood],
            details: [:],
            facilityTags: { _ in [] },
            rescueBoxCoordinates: { _ in [] }
        )

        XCTAssertEqual(snapshots.count, 1)
        return try XCTUnwrap(snapshots.first)
    }

    func makeInitialBinggyeSnapshot() -> RiskSnapshot {
        RiskSnapshot(
            snapshotID: "initial-binggye",
            generatedAt: "2026-08-23T03:00:00+09:00",
            valley: .init(
                id: "binggye",
                name: "빙계계곡",
                latitude: 36.284,
                longitude: 128.766
            ),
            weatherObservation: .init(
                availability: .unavailable,
                source: "기상 API 미결합",
                observedAt: nil,
                precipitationType: nil,
                oneHourRainfallMillimeters: nil,
                temperatureCelsius: nil,
                windSpeedMetersPerSecond: nil
            ),
            water: .init(
                stationObservation: .init(
                    availability: .unavailable,
                    source: "수문 API 미결합",
                    stationCode: nil,
                    stationName: nil,
                    observedAt: nil,
                    waterLevelMeters: nil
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
                )
            ),
            riskAssessment: .init(
                availability: .unavailable,
                assessedAt: nil,
                grade: nil,
                reasons: [],
                recommendedActions: ["현장 통제에 따르세요."]
            )
        )
    }

    func makeWaterSummary() -> RegionWaterLevelSummary {
        let match = ValleyWaterLevel(
            valleyName: "빙계계곡",
            stationCode: "2001655",
            stationName: "가음",
            distance: 1.7,
            waterLevel: nil,
            observedAt: nil,
            change: nil,
            changeSampleCount: 0,
            flowRate: nil,
            attentionLevel: nil,
            warningLevel: nil,
            alertLevel: nil,
            seriousLevel: nil
        )

        return RegionWaterLevelSummary(
            level: MeasurementSummary(values: [match.waterLevel]),
            attentionRatio: MeasurementSummary(values: [match.attentionRatio]),
            change: MeasurementSummary(values: [match.change]),
            stationCount: 1,
            matches: [match],
            unmatchedValleyNames: [],
            risingCount: 0,
            fallingCount: 0,
            steadyCount: 0
        )
    }

    func makeCompleteWaterSummary(
        change: Double,
        sampleCount: Int
    ) -> RegionWaterLevelSummary {
        let match = ValleyWaterLevel(
            valleyName: "빙계계곡",
            stationCode: "2001655",
            stationName: "가음",
            distance: 1.7,
            waterLevel: 1.2,
            observedAt: "202608230320",
            change: change,
            changeSampleCount: sampleCount,
            flowRate: 12.3,
            attentionLevel: 2.0,
            warningLevel: 2.5,
            alertLevel: 3.0,
            seriousLevel: 3.5
        )

        return RegionWaterLevelSummary(
            level: MeasurementSummary(values: [match.waterLevel]),
            attentionRatio: MeasurementSummary(values: [match.attentionRatio]),
            change: MeasurementSummary(values: [match.change]),
            stationCount: 1,
            matches: [match],
            unmatchedValleyNames: [],
            risingCount: 1,
            fallingCount: 0,
            steadyCount: 0
        )
    }

    func makeRainfallSummary() -> RegionRainfallSummary {
        let match = ValleyRainfall(
            valleyName: "빙계계곡",
            stationCode: "4001655",
            stationName: "군위군(읍내리)",
            distance: 7.0,
            latestRainfall: 0,
            accumulated: 0,
            observedAt: "202608230320",
            sampleCount: 7
        )

        return RegionRainfallSummary(
            latest: MeasurementSummary(values: [match.latestRainfall]),
            accumulated: MeasurementSummary(values: [match.accumulated]),
            stationCount: 1,
            matches: [match],
            unmatchedValleyNames: [],
            rainingCount: 0,
            recentlyRainedCount: 0
        )
    }

    func makeWaterPlaySummary() -> RegionWaterPlaySummary {
        RegionSummaryBuilder.waterPlaySummary(
            matches: [
                ValleyWaterPlay(
                    valleyName: "빙계계곡",
                    areaName: "빙계계곡 2구역",
                    placeType: "계곡",
                    distance: 0.1,
                    averageDepth: 0.5,
                    maximumDepth: 1.0,
                    isDangerZone: false
                )
            ]
        )
    }
}
