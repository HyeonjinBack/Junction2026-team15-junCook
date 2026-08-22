//
//  SearchDisplayModel.swift
//  ValleyRisk
//

import Foundation

/// 검색 리스트 한 행의 표시 값입니다.
struct ValleyListItemDisplay: Identifiable, Equatable, Hashable, Codable {
    let id: String
    let name: String
    let address: String
    /// 지역 칩 필터에 쓰는 시군 이름입니다. 예: "봉화"
    let region: String
    let facilityTags: [String]
    let riskGrade: RiskGrade
    /// 위험도 정렬에 쓰는 DHRI 값입니다.
    let dhri: Double
    let imageURL: URL?
    let imageName: String?
}

/// 계곡 상세 화면의 표시 값입니다.
struct ValleyDetailDisplay: Equatable, Codable {
    let name: String
    let address: String
    let riskGrade: RiskGrade
    let heroImageURL: URL?
    let heroImageName: String?
    let metrics: [MetricDisplay]
    let rescueBoxCoordinates: [GeoCoordinate]
    let rescuerCoordinates: [GeoCoordinate]
}
