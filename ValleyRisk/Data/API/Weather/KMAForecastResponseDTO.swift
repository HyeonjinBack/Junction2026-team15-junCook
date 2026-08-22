//
//  KMAForecastResponseDTO.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated struct KMAForecastResponseDTO: Decodable {
    let response: Response

    struct Response: Decodable {
        let header: Header
        let body: Body?
    }

    struct Header: Decodable {
        let resultCode: String
        let resultMsg: String
    }

    struct Body: Decodable {
        let dataType: String
        let items: Items
        let pageNo: Int
        let numOfRows: Int
        let totalCount: Int
    }

    struct Items: Decodable {
        let item: [Item]
    }

    struct Item: Decodable, Equatable {
        let baseDate: String
        let baseTime: String
        let category: String
        let nx: Int
        let ny: Int
        let observationValue: String?
        let forecastDate: String?
        let forecastTime: String?
        let forecastValue: String?

        var value: String? {
            observationValue ?? forecastValue
        }

        var numericValue: Double? {
            value.flatMap(Double.init)
        }

        private enum CodingKeys: String, CodingKey {
            case baseDate
            case baseTime
            case category
            case nx
            case ny
            case observationValue = "obsrValue"
            case forecastDate = "fcstDate"
            case forecastTime = "fcstTime"
            case forecastValue = "fcstValue"
        }
    }
}
