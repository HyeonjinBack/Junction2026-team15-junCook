//
//  HydrologyEndpoint.swift
//  ValleyRisk
//

import Foundation

/// 한강홍수통제소 표준수문DB 엔드포인트입니다.
///
/// 다른 API와 달리 인증키가 쿼리가 아닌 경로에 들어갑니다.
/// ```
/// https://api.hrfco.go.kr/{인증키}/{자료종류}/list/{시간단위}[/{관측소코드}[/{시작}/{끝}]].json
/// https://api.hrfco.go.kr/{인증키}/{자료종류}/info.json
/// ```
nonisolated struct HydrologyEndpoint: Requestable {
    enum DataType: String {
        case waterLevel = "waterlevel"
        case rainfall
        case dam
        case bo
        case floodForecast = "fldfct"
    }

    enum TimeUnit: String {
        case tenMinutes = "10M"
        case hourly = "1H"
        case daily = "1D"
    }

    let baseURL = "https://api.hrfco.go.kr"
    let path: String
    let httpMethod: HTTPMethod = .get
    let queryParameters: Encodable? = nil
    let bodyParameters: Encodable? = nil
    let headers: [String: String] = [:]

    /// 관측소 제원 전체 목록입니다. 코드를 지정한 단건 조회는 지원하지 않습니다.
    static func stationList(
        _ dataType: DataType,
        serviceKey: String? = AppConfiguration.hydrologyServiceKey
    ) throws -> HydrologyEndpoint {
        try make(components: [dataType.rawValue, "info"], serviceKey: serviceKey)
    }

    /// 관측소를 지정하지 않은 조회입니다. 전 관측소의 최신 자료 한 건씩 내려옵니다.
    static func latestObservations(
        _ dataType: DataType,
        timeUnit: TimeUnit = .tenMinutes,
        serviceKey: String? = AppConfiguration.hydrologyServiceKey
    ) throws -> HydrologyEndpoint {
        try make(
            components: [dataType.rawValue, "list", timeUnit.rawValue],
            serviceKey: serviceKey
        )
    }

    /// 특정 관측소의 자료입니다. 기간을 지정하면 최신순으로 내려옵니다.
    static func observations(
        _ dataType: DataType,
        stationCode: String,
        timeUnit: TimeUnit = .tenMinutes,
        from startTime: KMARequestTime? = nil,
        to endTime: KMARequestTime? = nil,
        serviceKey: String? = AppConfiguration.hydrologyServiceKey
    ) throws -> HydrologyEndpoint {
        var components = [dataType.rawValue, "list", timeUnit.rawValue, stationCode]

        if let startTime, let endTime {
            components.append(startTime.dateTime)
            components.append(endTime.dateTime)
        }

        return try make(components: components, serviceKey: serviceKey)
    }

    /// 홍수예보 발령 정보입니다. 발령이 없으면 응답 코드 `990`이 내려옵니다.
    static func floodForecasts(
        serviceKey: String? = AppConfiguration.hydrologyServiceKey
    ) throws -> HydrologyEndpoint {
        try make(
            components: [DataType.floodForecast.rawValue, "list"],
            serviceKey: serviceKey
        )
    }

    private static func make(
        components: [String],
        serviceKey: String?
    ) throws -> HydrologyEndpoint {
        guard let serviceKey, !serviceKey.isEmpty else {
            throw NetworkError.invalidAPIKey
        }

        let path = "/" + ([serviceKey] + components).joined(separator: "/") + ".json"
        return HydrologyEndpoint(path: path)
    }
}
