//
//  TourAPIEndpoint.swift
//  ValleyRisk
//

import Foundation

nonisolated struct TourAPIEndpoint: Requestable {
    private enum Category: String {
        case valley = "A01010900"
        case river = "A01011800"
    }

    let baseURL = "https://apis.data.go.kr/B551011/KorService2"
    let path = "/areaBasedList2"
    let httpMethod: HTTPMethod = .get
    let bodyParameters: Encodable? = nil
    let headers: [String: String] = [:]

    let queryParameters: Encodable?

    static func valleys(
        pageNo: Int = 1,
        numOfRows: Int = 100,
        serviceKey: String? = AppConfiguration.tourAPIServiceKey
    ) throws -> TourAPIEndpoint {
        try make(
            category: .valley,
            pageNo: pageNo,
            numOfRows: numOfRows,
            serviceKey: serviceKey
        )
    }

    static func rivers(
        pageNo: Int = 1,
        numOfRows: Int = 100,
        serviceKey: String? = AppConfiguration.tourAPIServiceKey
    ) throws -> TourAPIEndpoint {
        try make(
            category: .river,
            pageNo: pageNo,
            numOfRows: numOfRows,
            serviceKey: serviceKey
        )
    }

    private static func make(
        category: Category,
        pageNo: Int,
        numOfRows: Int,
        serviceKey: String?
    ) throws -> TourAPIEndpoint {
        guard let serviceKey, !serviceKey.isEmpty else {
            throw NetworkError.invalidAPIKey
        }

        let parameters: [String: String] = [
            "serviceKey": serviceKey,
            "MobileOS": "IOS",
            "MobileApp": "ValleyRisk",
            "_type": "json",
            "areaCode": "35",
            "contentTypeId": "12",
            "cat1": "A01",
            "cat2": "A0101",
            "cat3": category.rawValue,
            "numOfRows": String(numOfRows),
            "pageNo": String(pageNo),
            "arrange": "A"
        ]

        return TourAPIEndpoint(queryParameters: parameters)
    }
}
