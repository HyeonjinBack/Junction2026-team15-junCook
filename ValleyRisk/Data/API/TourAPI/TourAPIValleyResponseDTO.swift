//
//  TourAPIValleyResponseDTO.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// TourAPI 지역 기반 관광정보 목록 응답입니다.
nonisolated struct TourAPIValleyResponseDTO: Decodable {
    let response: Response

    struct Response: Decodable {
        let header: Header
        let body: Body
    }

    struct Header: Decodable {
        let resultCode: String
        let resultMsg: String
    }

    struct Body: Decodable {
        let items: Items?
        let numOfRows: Int
        let pageNo: Int
        let totalCount: Int

        private enum CodingKeys: String, CodingKey {
            case items
            case numOfRows
            case pageNo
            case totalCount
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)

            // TourAPI는 검색 결과가 없을 때 items를 객체 대신 빈 문자열로 내려줄 수 있습니다.
            items = try? container.decode(Items.self, forKey: .items)
            numOfRows = try container.decode(Int.self, forKey: .numOfRows)
            pageNo = try container.decode(Int.self, forKey: .pageNo)
            totalCount = try container.decode(Int.self, forKey: .totalCount)
        }
    }

    struct Items: Decodable {
        let item: [Valley]
    }

    /// TourAPI가 제공하는 계곡 관광정보 한 건입니다.
    struct Valley: Decodable, Equatable {
        let contentId: String?
        let contentTypeId: String?
        let title: String?
        let address1: String?
        let address2: String?
        let areaCode: String?
        let sigunguCode: String?
        let category1: String?
        let category2: String?
        let category3: String?
        let telephone: String?
        let firstImage: String?
        let firstImageThumbnail: String?
        let mapX: String?
        let mapY: String?
        let mapLevel: String?
        let createdTime: String?
        let modifiedTime: String?

        /// 경도(X 좌표)입니다. 좌표가 없거나 숫자로 변환할 수 없으면 nil입니다.
        var longitude: Double? {
            coordinate(from: mapX)
        }

        /// 위도(Y 좌표)입니다. 좌표가 없거나 숫자로 변환할 수 없으면 nil입니다.
        var latitude: Double? {
            coordinate(from: mapY)
        }

        var address: String? {
            let components = [address1, address2]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            return components.isEmpty ? nil : components.joined(separator: " ")
        }

        private enum CodingKeys: String, CodingKey {
            case contentId = "contentid"
            case contentTypeId = "contenttypeid"
            case title
            case address1 = "addr1"
            case address2 = "addr2"
            case areaCode = "areacode"
            case sigunguCode = "sigungucode"
            case category1 = "cat1"
            case category2 = "cat2"
            case category3 = "cat3"
            case telephone = "tel"
            case firstImage = "firstimage"
            case firstImageThumbnail = "firstimage2"
            case mapX = "mapx"
            case mapY = "mapy"
            case mapLevel = "mlevel"
            case createdTime = "createdtime"
            case modifiedTime = "modifiedtime"
        }

        private func coordinate(from value: String?) -> Double? {
            guard let value else { return nil }

            let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedValue.isEmpty else { return nil }

            return Double(trimmedValue)
        }
    }
}
