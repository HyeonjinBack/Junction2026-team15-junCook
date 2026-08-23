//
//  RiskSnapshotDashboardMapper.swift
//  ValleyRisk
//

import Foundation

/// 대시보드가 사용한 계곡별 원천과 계산 결과를 챗봇 스냅샷에 그대로 합칩니다.
///
/// 표시 문자열을 다시 파싱하지 않고 `DashboardSummaryMapper`와 동일한 입력으로 매핑합니다.
/// 물놀이관리지역의 평균·최대 수심은 현장 실측 수심과 의미가 달라 별도 참고값으로 둡니다.
nonisolated enum RiskSnapshotDashboardMapper {
    static let recentWaterWindowMinutes = 60
    static let facilityMatchRadiusKilometers = 5.0

    static func merging(
        snapshots: [RiskSnapshot],
        generatedAt: String,
        weatherObservedAt: String?,
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        dailyWater: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?,
        details: [String: DashboardValleyDetail],
        facilityTags: (GeoCoordinate) -> [String]?,
        rescueBoxCoordinates: (GeoCoordinate) -> [GeoCoordinate]?
    ) -> [RiskSnapshot] {
        let sampleByValley = dictionaryByValley(samples, name: \.valleyName)
        let waterByValley = dictionaryByValley(water?.matches ?? [], name: \.valleyName)
        let dailyWaterByValley = dictionaryByValley(dailyWater?.matches ?? [], name: \.valleyName)
        let rainByValley = dictionaryByValley(rain?.matches ?? [], name: \.valleyName)
        let depthByValley = dictionaryByValley(depth?.matches ?? [], name: \.valleyName)
        let regionalSummary = makeRegionalSummary(
            generatedAt: generatedAt,
            water: water,
            dailyWater: dailyWater
        )

        return snapshots.map { snapshot in
            let name = snapshot.valley.name
            let sample = sampleByValley[name]
            let waterMatch = waterByValley[name]
            let dailyWaterMatch = dailyWaterByValley[name]
            let rainMatch = rainByValley[name]
            let depthMatch = depthByValley[name]
            let detail = details[name]
            let coordinate = GeoCoordinate(
                latitude: snapshot.valley.latitude,
                longitude: snapshot.valley.longitude
            )
            let stationObservation = makeStationObservation(
                current: waterMatch,
                daily: dailyWaterMatch
            )
            let rainfallObservation = makeRainfallObservation(
                match: rainMatch,
                retrievedAt: rain == nil ? nil : generatedAt
            )
            let waterPlayReference = makeWaterPlayReference(
                match: depthMatch,
                retrievedAt: depth == nil ? nil : generatedAt
            )
            let floodForecast = makeFloodForecast(
                station: waterMatch,
                statuses: floodStatuses,
                retrievedAt: floodStatuses == nil ? nil : generatedAt
            )
            let facilities = makeSafetyFacilities(
                generatedAt: generatedAt,
                tags: facilityTags(coordinate),
                coordinates: rescueBoxCoordinates(coordinate)
            )
            let riskAssessment = makeRiskAssessment(
                generatedAt: generatedAt,
                water: waterMatch,
                rain: rainMatch,
                floodStatuses: floodStatuses,
                previousRecommendedActions: snapshot.riskAssessment.recommendedActions
            )

            return RiskSnapshot(
                snapshotID: "risk-\(snapshot.valley.id)-\(UUID().uuidString)",
                generatedAt: generatedAt,
                valley: RiskSnapshot.Valley(
                    id: snapshot.valley.id,
                    name: name,
                    latitude: snapshot.valley.latitude,
                    longitude: snapshot.valley.longitude,
                    address: detail?.address ?? snapshot.valley.address,
                    region: DashboardSummaryMapper.region(
                        fromAddress: detail?.address ?? snapshot.valley.address
                    ),
                    imageURL: detail?.imageURL?.absoluteString ?? snapshot.valley.imageURL
                ),
                weatherObservation: makeWeatherObservation(
                    sample: sample,
                    observedAt: weatherObservedAt
                ),
                water: RiskSnapshot.Water(
                    stationObservation: stationObservation,
                    valleyEstimate: snapshot.water.valleyEstimate,
                    actualDepth: snapshot.water.actualDepth,
                    actualDepthRange: snapshot.water.actualDepthRange,
                    predictions: snapshot.water.predictions,
                    waterPlayReference: waterPlayReference
                ),
                riskAssessment: riskAssessment,
                rainfallObservation: rainfallObservation,
                floodForecast: floodForecast,
                safetyFacilities: facilities,
                regionalDashboardSummary: regionalSummary
            )
        }
    }
}

nonisolated private extension RiskSnapshotDashboardMapper {
    static func dictionaryByValley<Value>(
        _ values: [Value],
        name: KeyPath<Value, String>
    ) -> [String: Value] {
        // 대시보드 매퍼와 동일하게 같은 이름이 여러 번 오면 마지막 값을 사용합니다.
        values.reduce(into: [:]) { result, value in
            result[value[keyPath: name]] = value
        }
    }

    static func makeWeatherObservation(
        sample: WeatherGridSample?,
        observedAt: String?
    ) -> RiskSnapshot.WeatherObservation {
        let hasValue = sample?.temperature != nil
            || sample?.windSpeed != nil
            || sample?.precipitationType != nil

        return RiskSnapshot.WeatherObservation(
            availability: hasValue && observedAt != nil ? .available : .unavailable,
            source: "기상청 APIHub 10분 실황",
            observedAt: observedAt,
            precipitationType: sample?.precipitationType?.label,
            oneHourRainfallMillimeters: nil,
            temperatureCelsius: sample?.temperature,
            windSpeedMetersPerSecond: sample?.windSpeed,
            gridX: sample?.gridX,
            gridY: sample?.gridY
        )
    }

    static func makeStationObservation(
        current: ValleyWaterLevel?,
        daily: ValleyWaterLevel?
    ) -> RiskSnapshot.StationWaterLevelObservation {
        RiskSnapshot.StationWaterLevelObservation(
            availability: current?.waterLevel != nil && current?.observedAt != nil
                ? .available
                : .unavailable,
            source: "한강홍수통제소 표준수문DB 수위",
            stationCode: current?.stationCode,
            stationName: current?.stationName,
            observedAt: iso8601Timestamp(from: current?.observedAt),
            waterLevelMeters: current?.waterLevel,
            matchDistanceKilometers: current?.distance,
            changeSixtyMinuteMeters: current?.change,
            changeSinceStartOfDayMeters: daily?.change,
            changeSampleCount: current?.changeSampleCount ?? 0,
            dailyChangeSampleCount: daily?.changeSampleCount ?? 0,
            flowRateCubicMetersPerSecond: current?.flowRate,
            attentionLevelMeters: current?.attentionLevel,
            warningLevelMeters: current?.warningLevel,
            alertLevelMeters: current?.alertLevel,
            seriousLevelMeters: current?.seriousLevel,
            attentionRatio: current?.attentionRatio
        )
    }

    static func makeRainfallObservation(
        match: ValleyRainfall?,
        retrievedAt: String?
    ) -> RiskSnapshot.RainfallObservation {
        let observedAt = iso8601Timestamp(from: match?.observedAt)
        let hasValue = match?.latestRainfall != nil || match?.accumulated != nil
        let availability: RiskSnapshot.Availability = hasValue
            && observedAt != nil
            && (match?.sampleCount ?? 0) > 0
            ? .available
            : .unavailable

        return RiskSnapshot.RainfallObservation(
            availability: availability,
            source: "한강홍수통제소 표준수문DB 우량",
            observedAt: observedAt,
            retrievedAt: retrievedAt,
            stationCode: match?.stationCode,
            stationName: match?.stationName,
            matchDistanceKilometers: match?.distance,
            latestTenMinuteMillimeters: match?.latestRainfall,
            accumulatedSixtyMinuteMillimeters: match?.accumulated,
            sampleCount: match?.sampleCount ?? 0
        )
    }

    static func makeWaterPlayReference(
        match: ValleyWaterPlay?,
        retrievedAt: String?
    ) -> RiskSnapshot.WaterPlayReference {
        let hasDepth = match?.averageDepth != nil || match?.maximumDepth != nil

        return RiskSnapshot.WaterPlayReference(
            availability: hasDepth ? .available : .unavailable,
            source: "생활안전지도 물놀이관리지역",
            retrievedAt: retrievedAt,
            areaName: match?.areaName,
            placeType: match?.placeType,
            matchDistanceKilometers: match?.distance,
            averageDepthMeters: match?.averageDepth,
            maximumDepthMeters: match?.maximumDepth,
            isDangerZone: match?.isDangerZone,
            isDeceptive: match?.isDeceptive
        )
    }

    static func makeFloodForecast(
        station: ValleyWaterLevel?,
        statuses: [String: FloodForecastStatus]?,
        retrievedAt: String?
    ) -> RiskSnapshot.FloodForecast {
        guard let statuses, let station else {
            return RiskSnapshot.FloodForecast(
                availability: .unavailable,
                source: "한강홍수통제소 홍수예보",
                retrievedAt: retrievedAt,
                stationCode: station?.stationCode,
                stationName: station?.stationName,
                riverName: nil,
                kind: nil,
                isActive: nil,
                announcedAt: nil,
                forecastAt: nil
            )
        }

        let status = statuses[station.stationCode]
        return RiskSnapshot.FloodForecast(
            availability: .available,
            source: "한강홍수통제소 홍수예보",
            retrievedAt: retrievedAt,
            stationCode: station.stationCode,
            stationName: status?.stationName ?? station.stationName,
            riverName: status?.riverName,
            kind: status?.kind,
            isActive: status?.isActive ?? false,
            announcedAt: iso8601Timestamp(from: status?.announcedAt),
            forecastAt: iso8601Timestamp(from: status?.forecastAt)
        )
    }

    static func makeSafetyFacilities(
        generatedAt: String,
        tags: [String]?,
        coordinates: [GeoCoordinate]?
    ) -> RiskSnapshot.SafetyFacilities {
        let isLoaded = tags != nil && coordinates != nil
        return RiskSnapshot.SafetyFacilities(
            availability: isLoaded ? .available : .unavailable,
            source: "공공데이터포털 인명구조함·위험표지판 표준데이터",
            retrievedAt: isLoaded ? generatedAt : nil,
            matchRadiusKilometers: facilityMatchRadiusKilometers,
            tags: tags ?? [],
            rescueBoxCoordinates: (coordinates ?? []).map {
                RiskSnapshot.Coordinate(latitude: $0.latitude, longitude: $0.longitude)
            }
        )
    }

    static func makeRiskAssessment(
        generatedAt: String,
        water: ValleyWaterLevel?,
        rain: ValleyRainfall?,
        floodStatuses: [String: FloodForecastStatus]?,
        previousRecommendedActions: [String]
    ) -> RiskSnapshot.RiskAssessment {
        let rainfall = rain?.accumulated
        let dhri = RiskIndexCalculator.simplified(
            rainfall60m: rainfall,
            waterLevel: water?.waterLevel,
            alertLevel: water?.alertLevel
        )
        let floodActive = water
            .flatMap { floodStatuses?[$0.stationCode]?.isActive }
            ?? false
        let grade = RiskGrade(dhri: dhri, floodForecastActive: floodActive)

        var missingInputs: [String] = []
        if rainfall == nil {
            missingInputs.append("rainfall_observation.accumulated_sixty_minute_millimeters")
        }
        if rain?.observedAt == nil {
            missingInputs.append("rainfall_observation.observed_at")
        }
        if water?.waterLevel == nil {
            missingInputs.append("water.station_observation.water_level_meters")
        }
        if water?.observedAt == nil {
            missingInputs.append("water.station_observation.observed_at")
        }
        if water?.alertLevel == nil || (water?.alertLevel ?? 0) <= 0 {
            missingInputs.append("water.station_observation.alert_level_meters")
        }
        if floodStatuses == nil {
            missingInputs.append("flood_forecast")
        }

        var reasons = [
            "60분 누적 강우, 관측소 수위와 경보수위, 고정 경사항으로 DHRI를 계산했습니다."
        ]
        if floodActive {
            reasons.append("연결된 수위관측소에 현재 발령 중인 홍수예보가 있어 최고 위험등급으로 올렸습니다.")
        }
        if !missingInputs.isEmpty {
            reasons.append("일부 입력이 없어 대시보드 위험도는 부분 계산값이며 안전 판단에 사용할 수 없습니다.")
        }

        return RiskSnapshot.RiskAssessment(
            availability: missingInputs.isEmpty ? .available : .unavailable,
            assessedAt: generatedAt,
            grade: grade.label,
            reasons: reasons,
            recommendedActions: previousRecommendedActions,
            dhri: dhri,
            safetyLabel: grade.safetyLabel,
            missingInputs: missingInputs,
            methodVersion: "dhri-simplified-v1"
        )
    }

    static func makeRegionalSummary(
        generatedAt: String,
        water: RegionWaterLevelSummary?,
        dailyWater: RegionWaterLevelSummary?
    ) -> RiskSnapshot.RegionalDashboardSummary {
        let displayedChange = dailyWater?.change.average ?? water?.change.average
        let trendSource = dailyWater ?? water
        let basis: String
        if dailyWater?.change.average != nil {
            basis = "since_start_of_day"
        } else if water?.change.average != nil {
            basis = "recent_window"
        } else {
            basis = "unavailable"
        }
        let hasValue = water?.level.average != nil
            || water?.attentionRatio.average != nil
            || displayedChange != nil

        return RiskSnapshot.RegionalDashboardSummary(
            availability: hasValue ? .available : .unavailable,
            calculatedAt: generatedAt,
            recentWindowMinutes: recentWaterWindowMinutes,
            averageWaterLevelMeters: water?.level.average,
            averageAttentionRatio: water?.attentionRatio.average,
            recentChangeAverageMeters: water?.change.average,
            todayChangeAverageMeters: dailyWater?.change.average,
            displayedChangeMeters: displayedChange,
            displayedChangeBasis: basis,
            risingCount: trendSource?.risingCount ?? 0,
            fallingCount: trendSource?.fallingCount ?? 0,
            steadyCount: trendSource?.steadyCount ?? 0,
            waterStationCount: water?.stationCount ?? 0,
            matchedValleyCount: water?.matches.count ?? 0,
            unmatchedValleyNames: water?.unmatchedValleyNames ?? []
        )
    }

    static func iso8601Timestamp(from compactTimestamp: String?) -> String? {
        guard let compactTimestamp, !compactTimestamp.isEmpty else { return nil }

        for format in ["yyyyMMddHHmm", "yyyyMMddHHmmss"] {
            let parser = DateFormatter()
            parser.calendar = Calendar(identifier: .gregorian)
            parser.locale = Locale(identifier: "en_US_POSIX")
            parser.timeZone = TimeZone(identifier: "Asia/Seoul")
            parser.dateFormat = format

            if let date = parser.date(from: compactTimestamp) {
                let formatter = ISO8601DateFormatter()
                formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
                formatter.formatOptions = [.withInternetDateTime, .withColonSeparatorInTimeZone]
                return formatter.string(from: date)
            }
        }

        // 원천이 이미 ISO 8601이거나 알 수 없는 형식이면 의미를 바꾸지 않고 보존합니다.
        return compactTimestamp
    }
}
