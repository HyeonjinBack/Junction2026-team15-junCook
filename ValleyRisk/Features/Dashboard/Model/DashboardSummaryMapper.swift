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

    /// 예측 모델 미정으로 문구는 목값을 유지합니다. (사용자 결정, 추후 교체)
    static let placeholderPredictionText = "6시간 이내 수위 변화가 +0.50m로 예측돼요"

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

        let highlight: (text: String, color: Color)
        switch dailyChange {
        case .some(let change) where change > trendDeadband:
            highlight = ("높아지고", .appRed)
        case .some(let change) where change < -trendDeadband:
            highlight = ("낮아지고", .appBlue)
        default:
            highlight = ("유지되고", .appGray500)
        }

        let ratio = water?.attentionRatio.average ?? 0
        let trendSource = dailyWater ?? water

        return DashboardSummaryDisplay(
            dateText: DashboardFormatter.koreanDate(now),
            headlinePrefix: "지금 경상북도\n계곡의 평균 수위는\n",
            headlineHighlight: highlight.text,
            headlineHighlightColor: highlight.color,
            headlineSuffix: " 있어요",
            gaugeFillRatio: CGFloat(min(max(ratio, 0), 1)),
            levelDeltaText: DashboardFormatter.deltaText(dailyChange ?? 0),
            trendChips: [
                TrendChipDisplay(label: "상승", count: trendSource?.risingCount ?? 0),
                TrendChipDisplay(label: "하강", count: trendSource?.fallingCount ?? 0),
                TrendChipDisplay(label: "유지", count: trendSource?.steadyCount ?? 0)
            ],
            updatedTimeText: DashboardFormatter.clockTime(now)
        )
    }

    /// 계곡 카드 목록을 만듭니다. DHRI 내림차순 정렬 후 상위 10곳만 남깁니다.
    ///
    /// 수위 관측소가 매칭되지 않은 계곡은 위험도를 계산할 수 없어 제외합니다.
    static func riskCards(
        valleys: [ValleyPoint],
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?,
        details: [String: DashboardValleyDetail],
        facilityTags: (GeoCoordinate) -> [String],
        maximumCount: Int = 10
    ) -> [RiskValleyCardDisplay] {
        let coordinateByValley = valleys.reduce(into: [String: GeoCoordinate]()) { $0[$1.name] = $1.coordinate }
        let waterByValley = (water?.matches ?? []).reduce(into: [String: ValleyWaterLevel]()) { $0[$1.valleyName] = $1 }
        let rainByValley = (rain?.matches ?? []).reduce(into: [String: ValleyRainfall]()) { $0[$1.valleyName] = $1 }
        let depthByValley = (depth?.matches ?? []).reduce(into: [String: ValleyWaterPlay]()) { $0[$1.valleyName] = $1 }

        let scored: [(card: RiskValleyCardDisplay, dhri: Double, ratio: Double)] = samples.compactMap { sample in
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
                predictionText: placeholderPredictionText,
                imageURL: detail?.imageURL,
                imageName: nil
            )

            return (card, dhri, waterMatch.attentionRatio ?? 0)
        }

        return scored
            .sorted {
                if $0.dhri != $1.dhri { return $0.dhri > $1.dhri }
                return $0.ratio > $1.ratio
            }
            .prefix(maximumCount)
            .map(\.card)
    }

    /// 주소에서 시군 이름을 뽑습니다. "경상북도 봉화군 …" → "봉화"
    static func region(fromAddress address: String?) -> String {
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
        rescueBoxCoordinates: (GeoCoordinate) -> [GeoCoordinate]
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
                metrics: metrics(
                    sample: sampleByValley[valley.name],
                    water: waterMatch,
                    depth: depthByValley[valley.name]
                ),
                rescueBoxCoordinates: rescueBoxCoordinates(valley.coordinate),
                rescuerCoordinates: []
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
                "(\(DashboardFormatter.deltaText($0))/60분)"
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
