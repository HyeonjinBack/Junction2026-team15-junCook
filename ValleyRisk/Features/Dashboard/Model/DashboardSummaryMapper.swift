//
//  DashboardSummaryMapper.swift
//  ValleyRisk
//

import Foundation
import SwiftUI

/// 요약 파이프라인 결과를 대시보드 표시 모델로 바꾸는 순수 매퍼입니다.
enum DashboardSummaryMapper {

    /// 추세 문구가 "유지되고"로 떨어지는 평균 변화량 허용 범위입니다. 단위는 m입니다.
    static let trendDeadband: Double = 0.005

    /// 수위 변화량을 계산·표기하는 조회 구간입니다. 단위는 분입니다.
    /// ContentViewModel의 hrfco 기간 조회와 카드 "(…/60분)" 표기가 이 값을 공유합니다.
    static let waterLevelWindowMinutes = 60

    /// "수위 변화가 있는 편"으로 안내를 바꾸는 60분 변화량 기준입니다. 단위는 m입니다.
    ///
    /// 2026-08-23 실측 근거: 경북 15개 관측소의 오늘 60분 롤링 변화 182건 중
    /// p90 = 0.05m (p50·p75는 관측 최소단위 0.01m). 0.05m는 노이즈(0.01)의 5배이고,
    /// DHRI 보고서의 급상승 알림 기준(0.2m/30분)보다 한 단계 아래의 주의 환기 레벨입니다.
    static let activeChangeThreshold: Double = 0.05

    /// 강수 실황이 있을 때 카드 하단에 쓰는 안내 문구입니다.
    static let rainNoticeText = "오늘 해당 지역은 비가 올 예정이에요. 수위가 급격히 높아질 수 있으니 주의하세요."
    /// 맑고 수위 변화가 적을 때 문구입니다.
    static let clearCalmNoticeText = "오늘 해당 지역은 맑을 예정이에요. 수위 변화는 비교적 적은 편이에요."
    /// 맑지만 수위 변화가 기준 이상일 때 문구입니다.
    static let clearActiveNoticeText = "오늘 해당 지역은 맑을 예정이에요. 수위 변화가 있는 편이니 주의하세요."

    /// 강수 여부와 60분 수위 변화량으로 카드 안내 문구를 고릅니다.
    static func noticeText(isPrecipitating: Bool, waterLevelChange: Double?) -> String {
        if isPrecipitating {
            return rainNoticeText
        }
        if abs(waterLevelChange ?? 0) >= activeChangeThreshold {
            return clearActiveNoticeText
        }
        return clearCalmNoticeText
    }

    /// 지역 요약을 만듭니다.
    ///
    /// - Parameters:
    ///   - water: 최근 60분 기준 요약. 게이지(주의수위 대비 평균 비율)에 씁니다.
    ///   - dailyWater: 오늘 0시 대비 요약. 추세 문구·변화량·상승/하강/유지 칩에 씁니다.
    static func summary(
        now: Date,
        water: RegionWaterLevelSummary?,
        dailyWater: RegionWaterLevelSummary?
    ) -> DashboardSummaryDisplay {
        let dailyChange = dailyWater?.change.average ?? water?.change.average

        // 게이지는 추세를 상징적으로 보여줍니다: 낮아짐=바닥 24pt, 유지=절반, 높아짐=위 24pt만 남김.
        let highlight: (text: String, trend: WaterTrendDirection)
        let gaugeRatio: Double
        switch dailyChange {
        case .some(let change) where change > trendDeadband:
            highlight = ("높아지고", .rising)
            gaugeRatio = (117 - 24) / 117
        case .some(let change) where change < -trendDeadband:
            highlight = ("낮아지고", .falling)
            gaugeRatio = 24 / 117
        default:
            highlight = ("유지되고", .steady)
            gaugeRatio = 0.5
        }

        let trendSource = dailyWater ?? water

        return DashboardSummaryDisplay(
            dateText: DashboardFormatter.koreanDate(now),
            headlinePrefix: "경북 계곡의 평균 수위는\n",
            headlineHighlight: highlight.text,
            trend: highlight.trend,
            headlineSuffix: " 있어요",
            gaugeFillRatio: CGFloat(gaugeRatio),
            levelDeltaText: DashboardFormatter.deltaText(dailyChange ?? 0),
            trendChips: [
                TrendChipDisplay(label: "상승", count: trendSource?.risingCount ?? 0),
                TrendChipDisplay(label: "하강", count: trendSource?.fallingCount ?? 0),
                TrendChipDisplay(label: "유지", count: trendSource?.steadyCount ?? 0)
            ],
            updatedTimeText: DashboardFormatter.clockTime(now)
        )
    }

    /// 계곡 카드 목록을 만듭니다.
    ///
    /// 사용자 위치가 있으면 가까운 순, 없으면 DHRI 내림차순으로 상위 maximumCount곳을 남깁니다.
    /// 수위 관측소가 매칭되지 않은 계곡은 상태를 계산할 수 없어 제외합니다.
    static func riskCards(
        valleys: [ValleyPoint],
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?,
        details: [String: DashboardValleyDetail],
        facilityTags: (GeoCoordinate) -> [String],
        userLocation: GeoCoordinate? = nil,
        maximumCount: Int = 3
    ) -> [RiskValleyCardDisplay] {
        let coordinateByValley = valleys.reduce(into: [String: GeoCoordinate]()) { $0[$1.name] = $1.coordinate }
        let waterByValley = (water?.matches ?? []).reduce(into: [String: ValleyWaterLevel]()) { $0[$1.valleyName] = $1 }
        let rainByValley = (rain?.matches ?? []).reduce(into: [String: ValleyRainfall]()) { $0[$1.valleyName] = $1 }
        let depthByValley = (depth?.matches ?? []).reduce(into: [String: ValleyWaterPlay]()) { $0[$1.valleyName] = $1 }

        let scored: [(card: RiskValleyCardDisplay, dhri: Double, ratio: Double, distance: Double)] = samples.compactMap { sample in
            guard let waterMatch = waterByValley[sample.valleyName] else { return nil }

            let rainMatch = rainByValley[sample.valleyName]
            let depthMatch = depthByValley[sample.valleyName]
            let detail = details[sample.valleyName]

            let dhri = RiskIndexCalculator.simplified(
                rainfall60m: rainMatch?.accumulated,
                waterLevel: waterMatch.waterLevel,
                alertLevel: waterMatch.alertLevel
            )
            let floodActive = floodStatuses?[waterMatch.stationCode]?.isActive ?? false
            let grade = RiskGrade(dhri: dhri, floodForecastActive: floodActive)

            let tags = coordinateByValley[sample.valleyName].map(facilityTags) ?? []

            let card = RiskValleyCardDisplay(
                id: sample.valleyName,
                name: sample.valleyName,
                riskGrade: grade,
                riskLabel: grade.safetyLabel,
                address: detail?.address ?? "경상북도",
                facilityTags: tags,
                metrics: metrics(sample: sample, water: waterMatch, depth: depthMatch),
                predictionText: noticeText(
                    isPrecipitating: sample.precipitationType?.isPrecipitating ?? false,
                    waterLevelChange: waterMatch.change
                ),
                imageURL: detail?.imageURL,
                imageName: nil
            )

            let distance: Double
            if let userLocation, let valleyCoordinate = coordinateByValley[sample.valleyName] {
                distance = NearestStationFinder.distanceInKilometers(
                    from: userLocation,
                    to: valleyCoordinate
                )
            } else {
                distance = .infinity
            }

            return (card, dhri, waterMatch.attentionRatio ?? 0, distance)
        }

        let sorted: [(card: RiskValleyCardDisplay, dhri: Double, ratio: Double, distance: Double)]
        if userLocation != nil {
            // 내 위치 기준 가까운 순. 같은 거리면 더 위험한 곳을 먼저 보여줍니다.
            sorted = scored.sorted {
                if $0.distance != $1.distance { return $0.distance < $1.distance }
                return $0.dhri > $1.dhri
            }
        } else {
            sorted = scored.sorted {
                if $0.dhri != $1.dhri { return $0.dhri > $1.dhri }
                return $0.ratio > $1.ratio
            }
        }

        return sorted
            .prefix(maximumCount)
            .map(\.card)
    }

    /// 주소에서 시군 이름을 뽑습니다. "경상북도 봉화군 …" → "봉화"
    nonisolated static func region(fromAddress address: String?) -> String {
        guard let address else { return "기타" }

        let tokens = address.split(separator: " ")
        guard tokens.count >= 2 else { return "기타" }

        var name = String(tokens[1])
        for suffix in ["시", "군", "구"] where name.hasSuffix(suffix) && name.count > 1 {
            name = String(name.dropLast())
            break
        }
        return name
    }

    /// 검색 리스트 항목을 만듭니다. 카드와 달리 개수 제한 없이 모든 계곡을 포함합니다.
    ///
    /// 수위 관측소가 안 걸린 계곡은 강우·경사 항만으로 DHRI를 계산합니다.
    static func listItems(
        valleys: [ValleyPoint],
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?,
        details: [String: DashboardValleyDetail],
        facilityTags: (GeoCoordinate) -> [String]
    ) -> [ValleyListItemDisplay] {
        let waterByValley = (water?.matches ?? []).reduce(into: [String: ValleyWaterLevel]()) { $0[$1.valleyName] = $1 }
        let rainByValley = (rain?.matches ?? []).reduce(into: [String: ValleyRainfall]()) { $0[$1.valleyName] = $1 }

        return valleys.map { valley in
            let waterMatch = waterByValley[valley.name]
            let rainMatch = rainByValley[valley.name]
            let detail = details[valley.name]

            let dhri = RiskIndexCalculator.simplified(
                rainfall60m: rainMatch?.accumulated,
                waterLevel: waterMatch?.waterLevel,
                alertLevel: waterMatch?.alertLevel
            )
            let floodActive = waterMatch
                .flatMap { floodStatuses?[$0.stationCode]?.isActive } ?? false

            return ValleyListItemDisplay(
                id: valley.name,
                name: valley.name,
                address: detail?.address ?? "경상북도",
                region: region(fromAddress: detail?.address),
                facilityTags: facilityTags(valley.coordinate),
                riskGrade: RiskGrade(dhri: dhri, floodForecastActive: floodActive),
                dhri: dhri,
                imageURL: detail?.imageURL,
                imageName: nil
            )
        }
    }

    /// 지역 칩 목록입니다. "전체" 뒤에 시군을 가나다순으로 붙입니다.
    static func regions(from items: [ValleyListItemDisplay]) -> [String] {
        let unique = Set(items.map(\.region)).sorted()
        return [SearchListFilter.allRegions] + unique
    }

    /// 계곡별 상세 화면 표시 값을 만듭니다.
    static func detailDisplays(
        valleys: [ValleyPoint],
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?,
        details: [String: DashboardValleyDetail],
        facilityTags: (GeoCoordinate) -> [String] = { _ in [] },
        rescueBoxCoordinates: (GeoCoordinate) -> [GeoCoordinate],
        rescuerCoordinates: (GeoCoordinate) -> [GeoCoordinate] = { _ in [] }
    ) -> [String: ValleyDetailDisplay] {
        let sampleByValley = samples.reduce(into: [String: WeatherGridSample]()) { $0[$1.valleyName] = $1 }
        let waterByValley = (water?.matches ?? []).reduce(into: [String: ValleyWaterLevel]()) { $0[$1.valleyName] = $1 }
        let rainByValley = (rain?.matches ?? []).reduce(into: [String: ValleyRainfall]()) { $0[$1.valleyName] = $1 }
        let depthByValley = (depth?.matches ?? []).reduce(into: [String: ValleyWaterPlay]()) { $0[$1.valleyName] = $1 }

        return valleys.reduce(into: [String: ValleyDetailDisplay]()) { result, valley in
            let waterMatch = waterByValley[valley.name]
            let detail = details[valley.name]
            let dhri = RiskIndexCalculator.simplified(
                rainfall60m: rainByValley[valley.name]?.accumulated,
                waterLevel: waterMatch?.waterLevel,
                alertLevel: waterMatch?.alertLevel
            )
            let floodActive = waterMatch
                .flatMap { floodStatuses?[$0.stationCode]?.isActive } ?? false

            result[valley.name] = ValleyDetailDisplay(
                name: valley.name,
                address: detail?.address ?? "경상북도",
                riskGrade: RiskGrade(dhri: dhri, floodForecastActive: floodActive),
                heroImageURL: detail?.imageURL,
                heroImageName: nil,
                facilityTags: facilityTags(valley.coordinate),
                metrics: metrics(
                    sample: sampleByValley[valley.name],
                    water: waterMatch,
                    depth: depthByValley[valley.name]
                ),
                noticeText: noticeText(
                    isPrecipitating: sampleByValley[valley.name]?
                        .precipitationType?.isPrecipitating ?? false,
                    waterLevelChange: waterMatch?.change
                ),
                rescueBoxCoordinates: rescueBoxCoordinates(valley.coordinate),
                rescuerCoordinates: rescuerCoordinates(valley.coordinate)
            )
        }
    }

    private static func metrics(
        sample: WeatherGridSample?,
        water: ValleyWaterLevel?,
        depth: ValleyWaterPlay?
    ) -> [MetricDisplay] {
        let levelMetric: MetricDisplay
        if let level = water?.waterLevel {
            let detail = water?.change.map {
                "(\(DashboardFormatter.deltaText($0))/\(waterLevelWindowMinutes)분)"
            }
            levelMetric = MetricDisplay(
                label: "수위",
                value: String(format: "%.2fm", level),
                detail: detail
            )
        } else {
            levelMetric = MetricDisplay(label: "수위", value: "—")
        }

        let depthMetric: MetricDisplay
        if let shallow = depth?.averageDepth, let deep = depth?.maximumDepth {
            depthMetric = MetricDisplay(
                label: "수심",
                value: DashboardFormatter.depthRange(minimum: shallow, maximum: deep)
            )
        } else {
            depthMetric = MetricDisplay(label: "수심", value: "—")
        }

        return [
            levelMetric,
            depthMetric,
            MetricDisplay(
                label: "기온",
                value: sample?.temperature.map(DashboardFormatter.temperature) ?? "—"
            ),
            MetricDisplay(
                label: "풍속",
                value: sample?.windSpeed.map(DashboardFormatter.windSpeed) ?? "—"
            )
        ]
    }
}
