//
//  KMAForecastEndpoint.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated struct KMAForecastEndpoint: Requestable {
    let baseURL = "https://apis.data.go.kr/1360000/VilageFcstInfoService_2.0"
    let path: String
    let httpMethod: HTTPMethod = .get
    let bodyParameters: Encodable? = nil
    let headers: [String: String] = [:]
    let queryParameters: Encodable?

    static func ultraShortObservation(
        baseTime: KMARequestTime,
        gridX: Int,
        gridY: Int,
        serviceKey: String? = AppConfiguration.kmaForecastServiceKey
    ) throws -> KMAForecastEndpoint {
        try make(
            path: "/getUltraSrtNcst",
            baseTime: baseTime,
            gridX: gridX,
            gridY: gridY,
            serviceKey: serviceKey
        )
    }

    static func ultraShortForecast(
        baseTime: KMARequestTime,
        gridX: Int,
        gridY: Int,
        serviceKey: String? = AppConfiguration.kmaForecastServiceKey
    ) throws -> KMAForecastEndpoint {
        try make(
            path: "/getUltraSrtFcst",
            baseTime: baseTime,
            gridX: gridX,
            gridY: gridY,
            serviceKey: serviceKey
        )
    }

    private static func make(
        path: String,
        baseTime: KMARequestTime,
        gridX: Int,
        gridY: Int,
        serviceKey: String?
    ) throws -> KMAForecastEndpoint {
        guard let serviceKey, !serviceKey.isEmpty else {
            throw NetworkError.invalidAPIKey
        }

        let parameters: [String: String] = [
            "serviceKey": serviceKey,
            "pageNo": "1",
            "numOfRows": "1000",
            "dataType": "JSON",
            "base_date": baseTime.date,
            "base_time": baseTime.time,
            "nx": String(gridX),
            "ny": String(gridY)
        ]

        return KMAForecastEndpoint(path: path, queryParameters: parameters)
    }
}
