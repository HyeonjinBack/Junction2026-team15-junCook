//
//  RiskSnapshotDashboardTextFormatter.swift
//  ValleyRisk
//

import Foundation

/// 계곡 한 곳의 구조화된 스냅샷을 콘솔의 `printValleyDetails` 형식으로 렌더링합니다.
///
/// 콘솔과 Gemini가 같은 포맷터를 사용해, 사람이 확인한 값과 모델에 전달되는 요약이
/// 서로 달라지는 것을 막습니다. 이 문자열은 읽기 편한 보조 표현이며 원본 사실 계약은
/// `RiskSnapshot`의 구조화 필드입니다.
nonisolated enum RiskSnapshotDashboardTextFormatter {
    static let recentWindowMinutes = 60

    static func text(
        for snapshot: RiskSnapshot,
        index: Int? = nil
    ) -> String {
        let weather = snapshot.weatherObservation
        let station = snapshot.water.stationObservation
        let rain = snapshot.rainfallObservation
        let depth = snapshot.water.waterPlayReference
        let flood = snapshot.floodForecast

        let prefix = index.map { "[\($0)] " } ?? ""
        let grid: String
        if let gridX = weather.gridX, let gridY = weather.gridY {
            grid = " (격자 \(gridX),\(gridY))"
        } else {
            grid = ""
        }

        var lines = [
            "\(prefix)\(snapshot.valley.name)\(grid)",
            "기온 \(number(weather.temperatureCelsius, unit: "℃")) | "
                + "풍속 \(number(weather.windSpeedMetersPerSecond, unit: "m/s")) | "
                + "강수형태 \(weather.precipitationType ?? "값 없음")"
        ]

        if hasStationMatch(station) {
            let ratio = station.attentionRatio.map {
                "주의수위 대비 \(Int(($0 * 100).rounded()))%"
            } ?? "기준수위 미설정"
            let observed = clockTime(station.observedAt).map { " | \($0) 관측" } ?? ""
            let stationName = station.stationName ?? station.stationCode ?? "관측소"

            lines.append(
                "수위 \(number(station.waterLevelMeters, unit: "m", fractionDigits: 2)) "
                    + "\(changeMark(station.changeSixtyMinuteMeters)) | \(ratio) | "
                    + "\(stationName) "
                    + "\(number(station.matchDistanceKilometers, unit: "km"))\(observed)"
            )
            lines.append(
                "  유량 \(number(station.flowRateCubicMetersPerSecond, unit: "㎥/s", fractionDigits: 2)) | "
                    + "관측 \(station.changeSampleCount)건 | 기준수위 \(warningLevelLine(station))"
            )

            if flood.availability == .available, flood.isActive == true {
                let forecast = clockTime(flood.forecastAt).map { " | \($0) 도달예상" } ?? ""
                let river = flood.riverName.map { " | \($0)" } ?? ""
                lines.append("  ⚠ 홍수예보 \(flood.kind ?? "발령")\(river)\(forecast)")
            }
        } else {
            lines.append("수위 반경 밖")
        }

        if hasRainfallMatch(rain) {
            let accumulated = rain.accumulatedSixtyMinuteMillimeters
                .map { String(format: "%.1fmm", $0) } ?? "미관측"
            let observed = clockTime(rain.observedAt).map { " | \($0) 관측" } ?? ""
            let stationName = rain.stationName ?? rain.stationCode ?? "우량관측소"

            lines.append(
                "강수 10분 \(number(rain.latestTenMinuteMillimeters, unit: "mm")) / "
                    + "\(recentWindowMinutes)분 누적 \(accumulated) (\(rain.sampleCount)건) | "
                    + "\(stationName) "
                    + "\(number(rain.matchDistanceKilometers, unit: "km"))\(observed)"
            )
        } else {
            lines.append("강수 반경 밖")
        }

        if hasWaterPlayMatch(depth) {
            let flags = [
                depth.isDangerZone == true ? "위험지역" : nil,
                depth.isDeceptive == true ? "얕아 보이나 깊은 구간" : nil
            ]
            .compactMap { $0 }
            .joined(separator: " · ")

            lines.append(
                "수심 얕은 곳 \(number(depth.averageDepthMeters, unit: "m")) / "
                    + "깊은 곳 \(number(depth.maximumDepthMeters, unit: "m"))"
                    + (flags.isEmpty ? "" : " | \(flags)")
                    + " | \(depth.areaName ?? "물놀이관리지역") "
                    + number(depth.matchDistanceKilometers, unit: "km")
            )
        } else {
            lines.append("수심 반경 밖")
        }

        return lines.joined(separator: "\n")
    }
}

private extension RiskSnapshotDashboardTextFormatter {
    static func hasStationMatch(
        _ station: RiskSnapshot.StationWaterLevelObservation
    ) -> Bool {
        station.stationCode != nil
            || station.stationName != nil
            || station.matchDistanceKilometers != nil
            || station.waterLevelMeters != nil
    }

    static func hasRainfallMatch(_ rain: RiskSnapshot.RainfallObservation) -> Bool {
        rain.stationCode != nil
            || rain.stationName != nil
            || rain.matchDistanceKilometers != nil
            || rain.latestTenMinuteMillimeters != nil
            || rain.accumulatedSixtyMinuteMillimeters != nil
    }

    static func hasWaterPlayMatch(_ depth: RiskSnapshot.WaterPlayReference) -> Bool {
        depth.areaName != nil
            || depth.matchDistanceKilometers != nil
            || depth.averageDepthMeters != nil
            || depth.maximumDepthMeters != nil
    }

    static func warningLevelLine(
        _ station: RiskSnapshot.StationWaterLevelObservation
    ) -> String {
        let levels = [
            ("주의", station.attentionLevelMeters),
            ("경계", station.warningLevelMeters),
            ("경보", station.alertLevelMeters),
            ("심각", station.seriousLevelMeters)
        ]
        .compactMap { name, level in
            level.map { "\(name) \(String(format: "%.2f", $0))m" }
        }

        return levels.isEmpty ? "미설정 관측소" : levels.joined(separator: " · ")
    }

    static func changeMark(_ change: Double?) -> String {
        guard let change else { return "(변화량 없음)" }
        guard change != 0 else { return "(변화 없음/\(recentWindowMinutes)분)" }

        let symbol = change > 0 ? "▲" : "▼"
        return String(
            format: "(%@%+.2fm/%d분)",
            symbol,
            change,
            recentWindowMinutes
        )
    }

    static func clockTime(_ timestamp: String?) -> String? {
        guard let timestamp, !timestamp.isEmpty else { return nil }

        if let separator = timestamp.firstIndex(of: "T") {
            let timeStart = timestamp.index(after: separator)
            let time = timestamp[timeStart...].prefix(5)
            return time.count == 5 ? String(time) : timestamp
        }

        guard timestamp.count >= 12 else { return timestamp }
        let clock = timestamp.prefix(12).suffix(4)
        return "\(clock.prefix(2)):\(clock.suffix(2))"
    }

    static func number(
        _ value: Double?,
        unit: String,
        fractionDigits: Int = 1
    ) -> String {
        guard let value else { return "값 없음" }
        return String(format: "%.\(fractionDigits)f", value) + unit
    }
}
