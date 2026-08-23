//
//  RegionSummary.swift
//  ValleyRisk
//

import Foundation

// MARK: - 값 요약

/// 여러 지점에서 잰 같은 종류의 값 하나를 요약합니다.
///
/// 값이 없는 지점은 평균에서 제외합니다. 관측을 못 한 것과 0을 잰 것은 다릅니다.
nonisolated struct MeasurementSummary: Equatable {
    let average: Double?
    let minimum: Double?
    let maximum: Double?
    /// 값이 실제로 있었던 지점 수입니다.
    let count: Int

    init(values: [Double?]) {
        let measurements = values.compactMap { $0 }

        count = measurements.count
        minimum = measurements.min()
        maximum = measurements.max()
        average = measurements.isEmpty
            ? nil
            : measurements.reduce(0, +) / Double(measurements.count)
    }
}

// MARK: - 강수형태

/// 초단기실황·초단기예보의 강수형태(PTY) 코드입니다.
nonisolated enum PrecipitationType: Int, CaseIterable {
    case none = 0
    case rain = 1
    case rainAndSnow = 2
    case snow = 3
    case shower = 4
    case drizzle = 5
    case drizzleAndSnowFlurry = 6
    case snowFlurry = 7

    var label: String {
        switch self {
        case .none: "없음"
        case .rain: "비"
        case .rainAndSnow: "비/눈"
        case .snow: "눈"
        case .shower: "소나기"
        case .drizzle: "빗방울"
        case .drizzleAndSnowFlurry: "빗방울눈날림"
        case .snowFlurry: "눈날림"
        }
    }

    var isPrecipitating: Bool {
        self != .none
    }

    /// 물놀이 위험에 가까울수록 큰 값입니다. 최빈값이 동률일 때 비교 기준입니다.
    var severity: Int {
        switch self {
        case .none: 0
        case .snowFlurry, .drizzleAndSnowFlurry, .drizzle: 1
        case .snow: 2
        case .rainAndSnow: 3
        case .rain: 4
        case .shower: 5
        }
    }
}

/// 여러 지점의 강수형태를 요약합니다.
///
/// 강수형태는 코드값이라 평균이 성립하지 않아 최빈값으로 대표합니다.
nonisolated struct PrecipitationSummary: Equatable {
    let dominant: PrecipitationType?
    /// 강수형태별 지점 수입니다. 많은 순, 같으면 위험한 순입니다.
    let distribution: [(type: PrecipitationType, count: Int)]
    /// 강수가 관측된 지점 수입니다.
    let precipitatingCount: Int
    /// 알려진 강수형태 코드가 내려온 지점 수입니다.
    let count: Int

    /// 정의되지 않은 코드는 넘겨짚지 않고 버립니다.
    init(codes: [Double?]) {
        let types = codes
            .compactMap { $0 }
            .compactMap { PrecipitationType(rawValue: Int($0)) }

        let counts = types.reduce(into: [PrecipitationType: Int]()) { result, type in
            result[type, default: 0] += 1
        }

        distribution = counts
            .map { (type: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                lhs.count == rhs.count
                    ? lhs.type.severity > rhs.type.severity
                    : lhs.count > rhs.count
            }
        dominant = distribution.first?.type
        precipitatingCount = types.filter(\.isPrecipitating).count
        count = types.count
    }

    static func == (lhs: PrecipitationSummary, rhs: PrecipitationSummary) -> Bool {
        lhs.dominant == rhs.dominant
            && lhs.precipitatingCount == rhs.precipitatingCount
            && lhs.count == rhs.count
            && lhs.distribution.elementsEqual(rhs.distribution) { $0 == $1 }
    }
}

// MARK: - 기상 요약

/// 이름과 좌표를 가진 계곡 한 곳입니다.
nonisolated struct ValleyPoint: Equatable {
    let id: String?
    let name: String
    let coordinate: GeoCoordinate

    init(
        id: String? = nil,
        name: String,
        coordinate: GeoCoordinate
    ) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
    }
}

/// 계곡 한 곳의 격자 기상 실황입니다.
nonisolated struct WeatherGridSample: Equatable {
    let valleyID: String?
    let valleyName: String
    let gridX: Int
    let gridY: Int
    let temperature: Double?
    let windSpeed: Double?
    let precipitationCode: Double?

    var precipitationType: PrecipitationType? {
        precipitationCode.flatMap { PrecipitationType(rawValue: Int($0)) }
    }

    init(
        valleyID: String? = nil,
        valleyName: String,
        gridX: Int,
        gridY: Int,
        temperature: Double?,
        windSpeed: Double?,
        precipitationCode: Double?
    ) {
        self.valleyID = valleyID
        self.valleyName = valleyName
        self.gridX = gridX
        self.gridY = gridY
        self.temperature = temperature
        self.windSpeed = windSpeed
        self.precipitationCode = precipitationCode
    }
}

/// 경상북도 계곡 전체의 기상 실황 요약입니다.
nonisolated struct RegionWeatherSummary: Equatable {
    let temperature: MeasurementSummary
    let windSpeed: MeasurementSummary
    let precipitation: PrecipitationSummary
    /// 요약 대상이 된 계곡 수입니다.
    let pointCount: Int
}

// MARK: - 수위 요약

/// 관측소 한 곳의 최근 수위 흐름입니다.
///
/// 기간 조회 응답은 최신순으로 내려오지만, 순서를 보장받을 수 없어 관측시각으로 다시 세웁니다.
nonisolated struct WaterLevelTrend: Equatable {
    let stationCode: String
    /// 가장 최근 수위입니다. 단위는 m입니다.
    let latestLevel: Double?
    /// 가장 최근 유량입니다. 단위는 ㎥/s입니다. 유량을 재지 않는 관측소가 많습니다.
    let latestFlowRate: Double?
    /// 가장 최근 관측시각입니다. `yyyyMMddHHmm` 형식입니다.
    let observedAt: String?
    /// 구간 시작 대비 변화량입니다. 단위는 m입니다.
    let change: Double?
    /// 값이 실제로 있었던 관측 건수입니다.
    let sampleCount: Int

    /// 값이 없는 관측은 최신값에서도 변화량에서도 제외합니다.
    init(stationCode: String, observations: [WaterLevelObservationDTO]) {
        self.stationCode = stationCode

        let measurements = observations
            .filter { $0.waterLevel != nil }
            .sorted { $0.observedAt > $1.observedAt }

        sampleCount = measurements.count
        latestLevel = measurements.first?.waterLevel
        latestFlowRate = measurements.first?.flowRate
        observedAt = measurements.first?.observedAt

        guard
            measurements.count > 1,
            let newestLevel = measurements.first?.waterLevel,
            let oldestLevel = measurements.last?.waterLevel
        else {
            change = nil
            return
        }

        change = newestLevel - oldestLevel
    }
}

/// 계곡 한 곳과 최근접 수위관측소를 짝지은 결과입니다.
nonisolated struct ValleyWaterLevel: Equatable {
    let valleyName: String
    let stationCode: String
    let stationName: String
    /// 계곡과 관측소 사이 거리입니다. 단위는 km입니다.
    let distance: Double
    /// 관측소 영점 기준 수위입니다. 단위는 m입니다.
    let waterLevel: Double?
    /// 가장 최근 관측시각입니다. `yyyyMMddHHmm` 형식입니다.
    let observedAt: String?
    /// 조회 구간 시작 대비 수위 변화량입니다. 단위는 m입니다.
    let change: Double?
    /// 변화량 계산에 쓴 관측 건수입니다.
    let changeSampleCount: Int
    /// 유량입니다. 단위는 ㎥/s입니다.
    let flowRate: Double?
    /// 주의 수위입니다. 단위는 m입니다.
    let attentionLevel: Double?
    /// 경계 수위입니다. 단위는 m입니다.
    let warningLevel: Double?
    /// 경보 수위입니다. 단위는 m입니다.
    let alertLevel: Double?
    /// 심각 수위입니다. 단위는 m입니다.
    let seriousLevel: Double?

    /// 주의수위 대비 현재 수위 비율입니다. 기준수위가 없는 관측소는 값이 없습니다.
    var attentionRatio: Double? {
        guard let waterLevel, let attentionLevel, attentionLevel > 0 else { return nil }
        return waterLevel / attentionLevel
    }
}

/// 경상북도 계곡 전체의 수위 요약입니다.
nonisolated struct RegionWaterLevelSummary: Equatable {
    let level: MeasurementSummary
    let attentionRatio: MeasurementSummary
    /// 조회 구간 동안의 수위 변화량 요약입니다. 단위는 m입니다.
    let change: MeasurementSummary
    /// 대상 지역의 수위관측소 총 개수입니다.
    let stationCount: Int
    let matches: [ValleyWaterLevel]
    /// 허용 반경 안에 관측소가 없던 계곡입니다.
    let unmatchedValleyNames: [String]
    let risingCount: Int
    let fallingCount: Int
    let steadyCount: Int
}

// MARK: - 집계

/// 계곡별 원자료를 지역 요약으로 접습니다.
nonisolated enum RegionSummaryBuilder {

    /// 전국 격자 한 장에서 계곡 좌표에 해당하는 값만 뽑습니다.
    ///
    /// 격자는 변수당 한 장이면 모든 계곡을 덮으므로, 계곡 수만큼 호출할 필요가 없습니다.
    static func weatherSamples(
        valleys: [ValleyPoint],
        temperatureGrid: KMAHubASCIIGridDTO?,
        windSpeedGrid: KMAHubASCIIGridDTO?,
        precipitationGrid: KMAHubASCIIGridDTO?
    ) -> [WeatherGridSample] {
        valleys.map { valley in
            let grid = KMAGridConverter.grid(for: valley.coordinate)

            return WeatherGridSample(
                valleyID: valley.id,
                valleyName: valley.name,
                gridX: grid.gridX,
                gridY: grid.gridY,
                temperature: temperatureGrid?.value(gridX: grid.gridX, gridY: grid.gridY),
                windSpeed: windSpeedGrid?.value(gridX: grid.gridX, gridY: grid.gridY),
                precipitationCode: precipitationGrid?.value(gridX: grid.gridX, gridY: grid.gridY)
            )
        }
    }

    static func weather(samples: [WeatherGridSample]) -> RegionWeatherSummary {
        RegionWeatherSummary(
            temperature: MeasurementSummary(values: samples.map(\.temperature)),
            windSpeed: MeasurementSummary(values: samples.map(\.windSpeed)),
            precipitation: PrecipitationSummary(codes: samples.map(\.precipitationCode)),
            pointCount: samples.count
        )
    }

    /// 계곡마다 최근접 관측소를 골라 코드만 추립니다.
    ///
    /// 여러 계곡이 같은 관측소를 쓰는 일이 흔해, 시계열을 받기 전에 중복을 걸러 냅니다.
    static func nearestStationCodes<Station: HydrologyStation>(
        valleys: [ValleyPoint],
        stations: [Station],
        maximumDistance: Double = NearestStationFinder.defaultMaximumDistance
    ) -> [String] {
        var codes: [String] = []

        for valley in valleys {
            guard let nearest = NearestStationFinder.nearest(
                to: valley.coordinate,
                in: stations,
                maximumDistance: maximumDistance
            ) else {
                continue
            }

            if !codes.contains(nearest.station.code) {
                codes.append(nearest.station.code)
            }
        }

        return codes
    }

    /// 계곡마다 최근접 수위관측소를 붙이고 최신 수위와 변화량을 채웁니다.
    ///
    /// 같은 관측소가 여러 계곡에 걸릴 수 있고, 그때는 계곡 수만큼 평균에 들어갑니다.
    /// 지역 평균이 아니라 "계곡에서 잰 값"의 평균이기 때문입니다.
    static func waterLevel(
        valleys: [ValleyPoint],
        stations: [WaterLevelStationDTO],
        trends: [String: WaterLevelTrend],
        maximumDistance: Double = NearestStationFinder.defaultMaximumDistance
    ) -> RegionWaterLevelSummary {
        var matches: [ValleyWaterLevel] = []
        var unmatchedValleyNames: [String] = []

        for valley in valleys {
            guard let nearest = NearestStationFinder.nearest(
                to: valley.coordinate,
                in: stations,
                maximumDistance: maximumDistance
            ) else {
                unmatchedValleyNames.append(valley.name)
                continue
            }

            let station = nearest.station
            let trend = trends[station.code]

            matches.append(
                ValleyWaterLevel(
                    valleyName: valley.name,
                    stationCode: station.code,
                    stationName: station.name ?? station.code,
                    distance: nearest.distance,
                    waterLevel: trend?.latestLevel,
                    observedAt: trend?.observedAt,
                    change: trend?.change,
                    changeSampleCount: trend?.sampleCount ?? 0,
                    flowRate: trend?.latestFlowRate,
                    attentionLevel: station.attentionLevel,
                    warningLevel: station.warningLevel,
                    alertLevel: station.alertLevel,
                    seriousLevel: station.seriousLevel
                )
            )
        }

        let changes = matches.compactMap(\.change)

        return RegionWaterLevelSummary(
            level: MeasurementSummary(values: matches.map(\.waterLevel)),
            attentionRatio: MeasurementSummary(values: matches.map(\.attentionRatio)),
            change: MeasurementSummary(values: matches.map(\.change)),
            stationCount: stations.count,
            matches: matches,
            unmatchedValleyNames: unmatchedValleyNames,
            risingCount: changes.filter { $0 > 0 }.count,
            fallingCount: changes.filter { $0 < 0 }.count,
            steadyCount: changes.filter { $0 == 0 }.count
        )
    }
}

// MARK: - 물놀이 지점 수심

/// 계곡 한 곳과 짝지은 물놀이관리지역입니다.
nonisolated struct ValleyWaterPlay: Equatable {
    let valleyName: String
    let areaName: String
    let placeType: String?
    /// 계곡과 물놀이 지점 사이 거리입니다. 단위는 km입니다.
    let distance: Double
    /// 얕은 쪽입니다. 단위는 m입니다.
    let averageDepth: Double?
    /// 깊은 쪽입니다. 단위는 m입니다.
    let maximumDepth: Double?
    let isDangerZone: Bool

    /// 평균은 얕은데 가장 깊은 곳이 성인 키를 넘는 지점인지 여부입니다.
    ///
    /// 물이 얕아 보여 들어갔다가 깊은 구간을 만나는 곳이라 따로 셉니다.
    var isDeceptive: Bool {
        guard
            let averageDepth,
            let maximumDepth,
            averageDepth <= RegionSummaryBuilder.shallowDepth
        else {
            return false
        }

        return maximumDepth >= RegionSummaryBuilder.adultHeight
    }
}

/// 계곡 전체의 얕은 수심·깊은 수심 요약입니다.
nonisolated struct RegionWaterPlaySummary: Equatable {
    let averageDepth: MeasurementSummary
    let maximumDepth: MeasurementSummary
    let matches: [ValleyWaterPlay]
    let unmatchedValleyNames: [String]
    let dangerZoneCount: Int
    /// 얕아 보이지만 깊은 구간이 있는 계곡 수입니다.
    let deceptiveCount: Int
}

extension RegionSummaryBuilder {
    /// 얕다고 볼 평균 수심의 상한입니다. 단위는 m입니다.
    nonisolated static let shallowDepth: Double = 1.0
    /// 성인 키 기준입니다. 단위는 m입니다.
    nonisolated static let adultHeight: Double = 1.8
    /// 계곡과 물놀이 지점을 같은 곳으로 볼 최대 거리입니다. 단위는 km입니다.
    nonisolated static let waterPlayMaximumDistance: Double = 5.0

    /// 계곡마다 가장 가까운 물놀이관리지역을 붙입니다.
    ///
    /// 조회는 시도 단위로만 되기 때문에, 받아 온 지점 중 계곡에 해당하는 것만 골라냅니다.
    static func waterPlay(
        valleys: [ValleyPoint],
        areas: [WaterPlayAreaDTO],
        maximumDistance: Double = waterPlayMaximumDistance
    ) -> [ValleyWaterPlay] {
        valleys.compactMap { valley in
            let nearest = areas
                .compactMap { area -> (area: WaterPlayAreaDTO, distance: Double)? in
                    guard let coordinate = area.coordinate else { return nil }
                    return (
                        area,
                        NearestStationFinder.distanceInKilometers(
                            from: valley.coordinate,
                            to: coordinate
                        )
                    )
                }
                .filter { $0.distance <= maximumDistance }
                .min { $0.distance < $1.distance }

            guard let nearest else { return nil }

            return ValleyWaterPlay(
                valleyName: valley.name,
                areaName: nearest.area.name,
                placeType: nearest.area.placeType,
                distance: nearest.distance,
                averageDepth: nearest.area.averageDepth,
                maximumDepth: nearest.area.maximumDepth,
                isDangerZone: nearest.area.isDangerZone
            )
        }
    }

    static func waterPlaySummary(
        matches: [ValleyWaterPlay],
        valleys: [ValleyPoint] = []
    ) -> RegionWaterPlaySummary {
        let matchedNames = Set(matches.map(\.valleyName))

        return RegionWaterPlaySummary(
            averageDepth: MeasurementSummary(values: matches.map(\.averageDepth)),
            maximumDepth: MeasurementSummary(values: matches.map(\.maximumDepth)),
            matches: matches,
            unmatchedValleyNames: valleys.map(\.name).filter { !matchedNames.contains($0) },
            dangerZoneCount: matches.filter(\.isDangerZone).count,
            deceptiveCount: matches.filter(\.isDeceptive).count
        )
    }
}


// MARK: - 강수량

/// 우량관측소 한 곳의 최근 강수 흐름입니다.
///
/// 값이 하나도 없는 관측소가 실제로 있어, 누적 0mm와 미관측을 구분해야 합니다.
/// 관측 자체가 없으면 누적도 `nil`입니다.
nonisolated struct RainfallTrend: Equatable {
    let stationCode: String
    /// 가장 최근 10분 강수량입니다. 단위는 mm입니다.
    let latestRainfall: Double?
    /// 가장 최근 관측시각입니다. `yyyyMMddHHmm` 형식입니다.
    let observedAt: String?
    /// 조회 구간의 누적 강수량입니다. 단위는 mm입니다.
    let accumulated: Double?
    /// 값이 실제로 있었던 관측 건수입니다.
    let sampleCount: Int

    init(stationCode: String, observations: [RainfallObservationDTO]) {
        self.stationCode = stationCode

        let measurements = observations
            .filter { $0.rainfall != nil }
            .sorted { $0.observedAt > $1.observedAt }

        sampleCount = measurements.count
        latestRainfall = measurements.first?.rainfall
        observedAt = measurements.first?.observedAt
        accumulated = measurements.isEmpty
            ? nil
            : measurements.compactMap(\.rainfall).reduce(0, +)
    }
}

/// 계곡 한 곳과 최근접 우량관측소를 짝지은 결과입니다.
nonisolated struct ValleyRainfall: Equatable {
    let valleyName: String
    let stationCode: String
    let stationName: String
    /// 계곡과 관측소 사이 거리입니다. 단위는 km입니다.
    let distance: Double
    /// 최근 10분 강수량입니다. 단위는 mm입니다.
    let latestRainfall: Double?
    /// 조회 구간의 누적 강수량입니다. 단위는 mm입니다.
    let accumulated: Double?
    let observedAt: String?
    /// 누적에 쓴 관측 건수입니다. 0이면 미관측 관측소입니다.
    let sampleCount: Int
}

/// 경상북도 계곡 전체의 강수량 요약입니다.
nonisolated struct RegionRainfallSummary: Equatable {
    let latest: MeasurementSummary
    let accumulated: MeasurementSummary
    /// 대상 지역의 우량관측소 총 개수입니다.
    let stationCount: Int
    let matches: [ValleyRainfall]
    let unmatchedValleyNames: [String]
    /// 지금 비가 오고 있는 계곡 수입니다.
    let rainingCount: Int
    /// 조회 구간 동안 비가 왔던 계곡 수입니다.
    let recentlyRainedCount: Int
}

extension RegionSummaryBuilder {
    /// 계곡마다 최근접 우량관측소를 붙이고 최근 강수량을 채웁니다.
    static func rainfall(
        valleys: [ValleyPoint],
        stations: [RainfallStationDTO],
        trends: [String: RainfallTrend],
        maximumDistance: Double = NearestStationFinder.defaultMaximumDistance
    ) -> RegionRainfallSummary {
        var matches: [ValleyRainfall] = []
        var unmatchedValleyNames: [String] = []

        for valley in valleys {
            guard let nearest = NearestStationFinder.nearest(
                to: valley.coordinate,
                in: stations,
                maximumDistance: maximumDistance
            ) else {
                unmatchedValleyNames.append(valley.name)
                continue
            }

            let station = nearest.station
            let trend = trends[station.code]

            matches.append(
                ValleyRainfall(
                    valleyName: valley.name,
                    stationCode: station.code,
                    stationName: station.name ?? station.code,
                    distance: nearest.distance,
                    latestRainfall: trend?.latestRainfall,
                    accumulated: trend?.accumulated,
                    observedAt: trend?.observedAt,
                    sampleCount: trend?.sampleCount ?? 0
                )
            )
        }

        return RegionRainfallSummary(
            latest: MeasurementSummary(values: matches.map(\.latestRainfall)),
            accumulated: MeasurementSummary(values: matches.map(\.accumulated)),
            stationCount: stations.count,
            matches: matches,
            unmatchedValleyNames: unmatchedValleyNames,
            rainingCount: matches.filter { ($0.latestRainfall ?? 0) > 0 }.count,
            recentlyRainedCount: matches.filter { ($0.accumulated ?? 0) > 0 }.count
        )
    }
}


// MARK: - 홍수예보

/// 관측소 한 곳의 최신 홍수예보 상태입니다.
nonisolated struct FloodForecastStatus: Equatable {
    let stationCode: String
    let stationName: String?
    let riverName: String?
    /// `홍수주의보 발령`, `홍수경보 해제` 같은 예보 종류입니다.
    let kind: String
    let announcedAt: String?
    /// 수위 도달 예상일시입니다.
    let forecastAt: String?

    /// 지금 발령 중인지 여부입니다.
    ///
    /// 같은 목록에 발령과 해제가 섞여 내려오고, 해제도 하나의 발표라 종류로 구분합니다.
    var isActive: Bool {
        !kind.contains("해제")
    }
}

extension RegionSummaryBuilder {
    /// 관측소별로 가장 최근 발표만 남깁니다.
    ///
    /// 이 API는 최근 24시간치를 한꺼번에 내려주어 한 관측소의 발령과 해제가 같이 옵니다.
    /// 가장 최근 발표를 봐야 지금 발령 중인지 알 수 있습니다.
    /// 관측소 코드가 없는 발표는 계곡에 붙일 방법이 없어 제외합니다.
    static func floodForecastStatuses(_ forecasts: [FloodForecastDTO]) -> [String: FloodForecastStatus] {
        forecasts.reduce(into: [String: FloodForecastStatus]()) { result, forecast in
            guard
                let stationCode = forecast.stationCode,
                let kind = forecast.kind
            else {
                return
            }

            let status = FloodForecastStatus(
                stationCode: stationCode,
                stationName: forecast.stationName,
                riverName: forecast.riverName,
                kind: kind,
                announcedAt: forecast.announcedAt,
                forecastAt: forecast.forecastAt
            )

            guard let existing = result[stationCode] else {
                result[stationCode] = status
                return
            }

            if (status.announcedAt ?? "") >= (existing.announcedAt ?? "") {
                result[stationCode] = status
            }
        }
    }
}
