//
//  ContentViewModel+Logging.swift
//  ValleyRisk
//

import Foundation

// MARK: - 콘솔 로그·포맷

extension ContentViewModel {
    func printDashboardMapping() {
        guard let summary = dashboardSummary else {
            print("[대시보드] 요약 매핑 결과 없음")
            return
        }

        print("\n========== 대시보드 표시 데이터 ==========")
        print("날짜: \(summary.dateText) | 갱신 시각: \(summary.updatedTimeText)")
        print(
            "헤드라인: \(summary.headlineHighlight) 있어요 | " +
            "게이지 \(Int((summary.gaugeFillRatio * 100).rounded()))% | " +
            "평균 변화(하루) \(summary.levelDeltaText)"
        )
        print("칩(하루 기준): " + summary.trendChips.map(\.text).joined(separator: " · "))
        print("검색 리스트 \(searchItems.count)곳 · 지역 \(searchRegions.count - 1)개 · 구조함 \(searchDetails.values.filter { !$0.rescueBoxCoordinates.isEmpty }.count) · 구조인력 \(searchDetails.values.filter { !$0.rescuerCoordinates.isEmpty }.count)곳 보유")
        print("계곡 카드 \(riskValleyCards.count)곳 (위치 있으면 가까운 순, 없으면 DHRI순):")

        for (index, card) in riskValleyCards.enumerated() {
            let metrics = card.metrics
                .map { "\($0.label) \($0.value)\($0.detail ?? "")" }
                .joined(separator: " | ")
            print("[\(index + 1)] \(card.name) [\(card.riskLabel)] \(card.address)")
            print("    \(metrics)")
            print(
                "    태그: \(card.facilityTags.isEmpty ? "없음" : card.facilityTags.joined(separator: ", ")) | " +
                "사진: \(card.imageURL?.absoluteString ?? "없음")"
            )
        }
        print("==========================================")
    }

    func printSummary(
        issueTime: KMARequestTime,
        weather: RegionWeatherSummary,
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?
    ) {
        print("\n========== 경상북도 계곡 실황 요약 ==========")
        print("기준시각: \(readableTime(issueTime)) (10분 실황)")
        print("대상 계곡: \(weather.pointCount)곳")
        print("")
        print("기온 평균      \(measurementLine(weather.temperature, unit: "℃"))")
        print("풍속 평균      \(measurementLine(weather.windSpeed, unit: "m/s"))")
        print("강수형태       \(precipitationLine(weather.precipitation))")

        if let water {
            print("수위 평균      \(measurementLine(water.level, unit: "m", fractionDigits: 2))")
            print("주의수위 대비  \(ratioLine(water.attentionRatio))")
            print("수위 변화      \(changeLine(water))")
            print("수위관측소     경상북도 \(water.stationCount)개 (계곡에 걸린 곳 \(water.matches.count)개)")
        } else {
            print("수위 평균      조회 실패")
        }

        if let rain {
            print("10분 강수량    \(measurementLine(rain.latest, unit: "mm"))")
            print("\(waterLevelWindowMinutes)분 누적      \(measurementLine(rain.accumulated, unit: "mm"))" +
                  "  지금 비 \(rain.rainingCount)곳 · 최근 비 \(rain.recentlyRainedCount)곳")
            print("우량관측소     경상북도 \(rain.stationCount)개 (계곡에 걸린 곳 \(rain.matches.count)개)")
        } else {
            print("10분 강수량    조회 실패")
        }

        if let depth {
            print("수심 얕은 곳   \(measurementLine(depth.averageDepth, unit: "m"))")
            print("수심 깊은 곳   \(measurementLine(depth.maximumDepth, unit: "m"))")
            print("위험지역 \(depth.dangerZoneCount)곳 · 얕아 보이나 깊은 구간 있음 \(depth.deceptiveCount)곳")
        } else {
            print("수심           조회 실패")
        }

        if let water, !water.unmatchedValleyNames.isEmpty {
            let radius = Int(NearestStationFinder.defaultMaximumDistance)
            print("반경 \(radius)km 안 수위관측소 없음: \(water.unmatchedValleyNames.joined(separator: ", "))")
        }

        if let rain, !rain.unmatchedValleyNames.isEmpty {
            let radius = Int(NearestStationFinder.defaultMaximumDistance)
            print("반경 \(radius)km 안 우량관측소 없음: \(rain.unmatchedValleyNames.joined(separator: ", "))")
        }

        if let depth, !depth.unmatchedValleyNames.isEmpty {
            let radius = Int(RegionSummaryBuilder.waterPlayMaximumDistance)
            print("반경 \(radius)km 안 물놀이지점 없음: \(depth.unmatchedValleyNames.joined(separator: ", "))")
        }

        printFloodForecastLine(floodStatuses, water: water)
        print("==========================================")
    }

    @discardableResult
    func printValleyDetails(
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?
    ) -> [String: String] {
        let waterByValley = (water?.matches ?? []).reduce(into: [String: ValleyWaterLevel]()) { result, match in
            result[match.valleyName] = match
        }
        let rainByValley = (rain?.matches ?? []).reduce(into: [String: ValleyRainfall]()) { result, match in
            result[match.valleyName] = match
        }
        let depthByValley = (depth?.matches ?? []).reduce(into: [String: ValleyWaterPlay]()) { result, match in
            result[match.valleyName] = match
        }

        var detailTexts: [String: String] = [:]
        print("\n---------- 계곡별 상세 ----------")
        for (index, sample) in samples.enumerated() {
            var lines = [
                "[\(index + 1)] \(sample.valleyName) (격자 \(sample.gridX),\(sample.gridY))",
                "기온 \(number(sample.temperature, unit: "℃")) | " +
                    "풍속 \(number(sample.windSpeed, unit: "m/s")) | " +
                    "강수형태 \(sample.precipitationType?.label ?? "값 없음")"
            ]

            if let match = waterByValley[sample.valleyName] {
                let ratio = match.attentionRatio.map { "주의수위 대비 \(Int(($0 * 100).rounded()))%" }
                    ?? "기준수위 미설정"
                let observed = match.observedAt.map { " | \(clockTime($0)) 관측" } ?? ""
                lines.append(
                    "수위 \(number(match.waterLevel, unit: "m", fractionDigits: 2)) " +
                    "\(changeMark(match.change)) | \(ratio) | " +
                    "\(match.stationName) \(number(match.distance, unit: "km"))\(observed)"
                )
                lines.append(
                    "  유량 \(number(match.flowRate, unit: "㎥/s", fractionDigits: 2)) | " +
                    "관측 \(match.changeSampleCount)건 | 기준수위 \(warningLevelLine(match))"
                )

                // 홍수예보는 관측소 코드로만 붙입니다. 계곡 최근접 관측소에 발령이 없으면 줄을 생략합니다.
                if let status = floodStatuses?[match.stationCode], status.isActive {
                    let forecast = status.forecastAt.map { " | \(clockTime($0)) 도달예상" } ?? ""
                    let river = status.riverName.map { " | \($0)" } ?? ""
                    lines.append("  ⚠ 홍수예보 \(status.kind)\(river)\(forecast)")
                }
            } else {
                lines.append("수위 반경 밖")
            }

            if let match = rainByValley[sample.valleyName] {
                // 미관측 관측소가 있어 누적 0mm와 값 없음을 구분해 씁니다.
                let accumulated = match.accumulated
                    .map { String(format: "%.1fmm", $0) } ?? "미관측"
                let observed = match.observedAt.map { " | \(clockTime($0)) 관측" } ?? ""
                lines.append(
                    "강수 10분 \(number(match.latestRainfall, unit: "mm")) / " +
                    "\(waterLevelWindowMinutes)분 누적 \(accumulated) (\(match.sampleCount)건) | " +
                    "\(match.stationName) \(number(match.distance, unit: "km"))\(observed)"
                )
            } else {
                lines.append("강수 반경 밖")
            }

            if let match = depthByValley[sample.valleyName] {
                let flags = [
                    match.isDangerZone ? "위험지역" : nil,
                    match.isDeceptive ? "얕아 보이나 깊은 구간" : nil
                ]
                .compactMap { $0 }
                .joined(separator: " · ")

                lines.append(
                    "수심 얕은 곳 \(number(match.averageDepth, unit: "m")) / " +
                    "깊은 곳 \(number(match.maximumDepth, unit: "m"))" +
                    (flags.isEmpty ? "" : " | \(flags)") +
                    " | \(match.areaName) \(number(match.distance, unit: "km"))"
                )
            } else {
                lines.append("수심 반경 밖")
            }

            let detailText = lines.joined(separator: "\n")
            detailTexts[sample.valleyID ?? sample.valleyName] = detailText
            print("\n\(detailText)")
        }
        print("--------------------------------")
        return detailTexts
    }

    private func readableTime(_ time: KMARequestTime) -> String {
        let date = time.date
        let clock = time.time

        guard date.count == 8, clock.count == 4 else {
            return time.dateTime
        }

        let year = date.prefix(4)
        let month = date.dropFirst(4).prefix(2)
        let day = date.suffix(2)
        return "\(year)-\(month)-\(day) \(clock.prefix(2)):\(clock.suffix(2))"
    }

    private func measurementLine(
        _ summary: MeasurementSummary,
        unit: String,
        fractionDigits: Int = 1
    ) -> String {
        guard summary.average != nil else {
            return "값 없음"
        }

        let range = [summary.minimum, summary.maximum]
            .compactMap { $0 }
            .map { String(format: "%.\(fractionDigits)f", $0) }
            .joined(separator: " ~ ")

        return "\(number(summary.average, unit: unit, fractionDigits: fractionDigits))" +
            "  (\(range), \(summary.count)곳)"
    }

    private func ratioLine(_ summary: MeasurementSummary) -> String {
        guard let average = summary.average else {
            return "기준수위를 가진 관측소 없음"
        }

        return "\(Int((average * 100).rounded()))%  (\(summary.count)곳 기준)"
    }

    private func precipitationLine(_ summary: PrecipitationSummary) -> String {
        guard let dominant = summary.dominant else {
            return "값 없음"
        }

        let distribution = summary.distribution
            .map { "\($0.type.label) \($0.count)곳" }
            .joined(separator: " · ")

        return "\(dominant.label)  (\(distribution) / 강수 \(summary.precipitatingCount)곳)"
    }

    private func warningLevelLine(_ match: ValleyWaterLevel) -> String {
        let levels = [
            ("주의", match.attentionLevel),
            ("경계", match.warningLevel),
            ("경보", match.alertLevel),
            ("심각", match.seriousLevel)
        ]
        .compactMap { name, level in
            level.map { "\(name) \(String(format: "%.2f", $0))m" }
        }

        return levels.isEmpty ? "미설정 관측소" : levels.joined(separator: " · ")
    }

    private func printFloodForecastLine(
        _ statuses: [String: FloodForecastStatus]?,
        water: RegionWaterLevelSummary?
    ) {
        guard let statuses else {
            print("홍수예보       조회 실패")
            return
        }

        let active = statuses.values.filter(\.isActive)
        guard !active.isEmpty else {
            print("홍수예보       발령 없음")
            return
        }

        // 계곡의 최근접 관측소에 걸린 발령만 계곡별 상세에 나타납니다.
        let valleyStationCodes = Set((water?.matches ?? []).map(\.stationCode))
        let matchedCount = active.filter { valleyStationCodes.contains($0.stationCode) }.count

        print("홍수예보       발령 \(active.count)건 (계곡에 걸린 곳 \(matchedCount)곳)")
        for status in active.sorted(by: { ($0.announcedAt ?? "") > ($1.announcedAt ?? "") }) {
            let river = status.riverName.map { " · \($0)" } ?? ""
            print("  \(status.kind) | \(status.stationName ?? status.stationCode)\(river)")
        }
    }

    private func changeLine(_ water: RegionWaterLevelSummary) -> String {
        guard let average = water.change.average else {
            return "변화량을 잰 관측소 없음"
        }

        let range = [water.change.minimum, water.change.maximum]
            .compactMap { $0 }
            .map { String(format: "%+.2f", $0) }
            .joined(separator: " ~ ")

        return String(format: "%+.2fm", average) +
            "  (\(range), \(water.change.count)곳 / 최근 \(waterLevelWindowMinutes)분)" +
            "  상승 \(water.risingCount) · 하강 \(water.fallingCount) · 유지 \(water.steadyCount)"
    }

    private func changeMark(_ change: Double?) -> String {
        guard let change else {
            return "(변화량 없음)"
        }

        guard change != 0 else {
            return "(변화 없음/\(waterLevelWindowMinutes)분)"
        }

        let symbol = change > 0 ? "▲" : "▼"
        return String(format: "(%@%+.2fm/%d분)", symbol, change, waterLevelWindowMinutes)
    }

    private func clockTime(_ timestamp: String) -> String {
        guard timestamp.count >= 12 else { return timestamp }

        let clock = timestamp.suffix(4)
        return "\(clock.prefix(2)):\(clock.suffix(2))"
    }

    private func number(_ value: Double?, unit: String, fractionDigits: Int = 1) -> String {
        guard let value else { return "값 없음" }
        return String(format: "%.\(fractionDigits)f", value) + unit
    }
}
