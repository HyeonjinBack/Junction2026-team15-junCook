//
//  KMAAPIHubEndpoint.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated struct KMAAPIHubEndpoint: Requestable {
    enum WeatherVariable: String, CaseIterable {
        case temperature = "T1H"
        case precipitationType = "PTY"
        case hourlyPrecipitation = "RN1"
        case windSpeed = "WSD"
        case humidity = "REH"
        case precipitationProbability = "POP"
    }

    enum RadarProduct: String, CaseIterable {
        case hybridSurfaceRainfall = "HSR"
        case hourlyAccumulatedRainfall = "PCPH"

        var qualityControl: String {
            "MSK"
        }
    }

    let baseURL = "https://apihub.kma.go.kr"
    let path: String
    let httpMethod: HTTPMethod = .get
    let bodyParameters: Encodable? = nil
    let headers: [String: String] = [:]
    let queryParameters: Encodable?

    static func gridCoordinate(
        latitude: Double,
        longitude: Double,
        authKey: String? = AppConfiguration.kmaAPIHubAuthKey
    ) throws -> KMAAPIHubEndpoint {
        try make(
            path: "/api/typ01/cgi-bin/url/nph-dfs_xy_lonlat",
            parameters: [
                "lat": String(latitude),
                "lon": String(longitude),
                "help": "0"
            ],
            authKey: authKey
        )
    }

    static func tenMinuteObservation(
        issueTime: KMARequestTime,
        variable: WeatherVariable,
        authKey: String? = AppConfiguration.kmaAPIHubAuthKey
    ) throws -> KMAAPIHubEndpoint {
        try make(
            path: "/api/typ01/cgi-bin/url/nph-dfs_odam_grd",
            parameters: [
                "tmfc": issueTime.dateTime,
                "vars": variable.rawValue
            ],
            authKey: authKey
        )
    }

    static func tenMinuteForecast(
        issueTime: KMARequestTime,
        effectiveTime: KMARequestTime,
        variable: WeatherVariable,
        authKey: String? = AppConfiguration.kmaAPIHubAuthKey
    ) throws -> KMAAPIHubEndpoint {
        try make(
            path: "/api/typ01/cgi-bin/url/nph-dfs_vsrt_grd",
            parameters: [
                "tmfc": issueTime.dateTime,
                "tmef": effectiveTime.hourlyDateTime,
                "vars": variable.rawValue
            ],
            authKey: authKey
        )
    }

    static func radarMetadata(
        product: RadarProduct,
        observationTime: KMARequestTime = .latestRadar(),
        authKey: String? = AppConfiguration.kmaAPIHubAuthKey
    ) throws -> KMAAPIHubEndpoint {
        try make(
            path: "/api/typ01/cgi-bin/url/nph-rdr_cmp_inf",
            parameters: [
                "tm": observationTime.dateTime,
                "cmp": product.rawValue,
                "qcd": product.qualityControl
            ],
            authKey: authKey
        )
    }

    static func weatherWarnings(
        authKey: String? = AppConfiguration.kmaAPIHubAuthKey
    ) throws -> KMAAPIHubEndpoint {
        try make(
            path: "/api/typ01/url/wrn_now_data_new.php",
            parameters: [
                "fe": "f",
                "disp": "0",
                "help": "0"
            ],
            authKey: authKey
        )
    }

    private static func make(
        path: String,
        parameters: [String: String],
        authKey: String?
    ) throws -> KMAAPIHubEndpoint {
        guard let authKey, !authKey.isEmpty else {
            throw NetworkError.invalidAPIKey
        }

        var parameters = parameters
        parameters["authKey"] = authKey
        return KMAAPIHubEndpoint(path: path, queryParameters: parameters)
    }
}
