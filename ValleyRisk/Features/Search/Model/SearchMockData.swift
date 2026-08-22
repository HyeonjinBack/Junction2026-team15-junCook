//
//  SearchMockData.swift
//  ValleyRisk
//

import Foundation

/// 검색 화면 목 데이터입니다. Figma Card list(185:954)/Card detail(185:1591) 값을 따릅니다.
///
/// 실데이터 연동 시 DashboardSummaryMapper의 리스트 매핑으로 교체합니다.
enum SearchMockData {

    /// UI 단계의 지역 칩 목록입니다. 데이터 연동 시 주소에서 추출한 시군으로 교체합니다.
    static let regions = [
        "전체", "포항", "경주", "김천", "안동", "구미",
        "영주", "영천", "상주", "문경", "경산"
    ]

    static let items: [ValleyListItemDisplay] = [
        ValleyListItemDisplay(
            id: "goseon",
            name: "고선계곡(구마계곡)",
            address: "경상북도 봉화군 소천면 고선리",
            region: "봉화",
            facilityTags: ["인명 구조함", "인근 구조 인력"],
            riskGrade: .danger,
            dhri: 0.62,
            imageURL: nil,
            imageName: "ValleyPhotoSample"
        ),
        ValleyListItemDisplay(
            id: "yongbong-1",
            name: "용봉산계곡(계철계곡)",
            address: "경상북도 봉화군 소천면 고선리",
            region: "봉화",
            facilityTags: ["인명 구조함", "인근 구조 인력"],
            riskGrade: .safe,
            dhri: 0.18,
            imageURL: nil,
            imageName: "ValleyPhotoSample"
        ),
        ValleyListItemDisplay(
            id: "yongbong-2",
            name: "용봉산계곡(계철계곡)",
            address: "경상북도 봉화군 소천면 고선리",
            region: "포항",
            facilityTags: ["인명 구조함"],
            riskGrade: .caution,
            dhri: 0.41,
            imageURL: nil,
            imageName: "ValleyPhotoSample"
        ),
        ValleyListItemDisplay(
            id: "yongbong-3",
            name: "용봉산계곡(계철계곡)",
            address: "경상북도 봉화군 소천면 고선리",
            region: "문경",
            facilityTags: ["안전 안내판"],
            riskGrade: .caution,
            dhri: 0.35,
            imageURL: nil,
            imageName: "ValleyPhotoSample"
        ),
        ValleyListItemDisplay(
            id: "yongbong-4",
            name: "용봉산계곡(계철계곡)",
            address: "경상북도 봉화군 소천면 고선리",
            region: "영주",
            facilityTags: ["응급처치 키트"],
            riskGrade: .safe,
            dhri: 0.12,
            imageURL: nil,
            imageName: "ValleyPhotoSample"
        )
    ]

    /// 리스트 항목으로 상세 표시 값을 만듭니다. (UI 단계: 지표는 Figma 값 고정)
    ///
    /// 구조함 좌표는 첫 항목에만 넣어 보유/미보유 두 상태를 모두 확인할 수 있게 합니다.
    static func detail(for item: ValleyListItemDisplay) -> ValleyDetailDisplay {
        let rescueBoxes: [GeoCoordinate] = item.id == "goseon"
            ? [
                GeoCoordinate(latitude: 36.9856, longitude: 128.9656),
                GeoCoordinate(latitude: 36.9902, longitude: 128.9581)
            ]
            : []

        return ValleyDetailDisplay(
            name: item.name,
            address: item.address,
            riskGrade: item.riskGrade,
            heroImageURL: item.imageURL,
            heroImageName: item.imageName,
            facilityTags: item.facilityTags,
            metrics: [
                MetricDisplay(label: "수위", value: "2.10m", detail: "(-0.01m/60분)"),
                MetricDisplay(label: "수심", value: "1.0m~2.0m"),
                MetricDisplay(label: "기온", value: "23.9℃"),
                MetricDisplay(label: "풍속", value: "0.5m/s")
            ],
            noticeText: DashboardSummaryMapper.clearCalmNoticeText,
            rescueBoxCoordinates: rescueBoxes,
            rescuerCoordinates: []
        )
    }
}
