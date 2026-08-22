//
//  DashboardMockData.swift
//  ValleyRisk
//

import Foundation
import SwiftUI

/// Figma Home 디자인(node 174:991)의 값을 그대로 옮긴 목 데이터입니다.
///
/// 실데이터 연동 시 ContentViewModel의 요약 결과 매핑으로 교체합니다.
enum DashboardMockData {

    static let summary = DashboardSummaryDisplay(
        dateText: "8월 22일 토요일",
        headlinePrefix: "지금 경상북도\n계곡의 평균 수위는\n",
        headlineHighlight: "낮아지고",
        headlineHighlightColor: .appBlue,
        headlineSuffix: " 있어요",
        gaugeFillRatio: 24 / 117,
        levelDeltaText: "-0.01m",
        trendChips: [
            TrendChipDisplay(label: "상승", count: 0),
            TrendChipDisplay(label: "하강", count: 11),
            TrendChipDisplay(label: "유지", count: 7)
        ],
        updatedTimeText: "18:00"
    )

    static let riskValleys: [RiskValleyCardDisplay] = [
        makeCard(id: "goseon", name: "고선계곡(구마계곡)", address: "경상북도 봉화군 소천면 고선리"),
        makeCard(id: "daegacheon", name: "대가천계곡", address: "경상북도 성주군 수륜면 백운리"),
        makeCard(id: "buryeong", name: "불영계곡", address: "경상북도 울진군 근남면 행곡리")
    ]

    private static func makeCard(id: String, name: String, address: String) -> RiskValleyCardDisplay {
        RiskValleyCardDisplay(
            id: id,
            name: name,
            riskGrade: .danger,
            riskLabel: "위험",
            address: address,
            facilityTags: ["인명 구조함", "인근 구조 인력"],
            metrics: [
                MetricDisplay(
                    label: "수위",
                    value: "2.10m",
                    detail: "(-0.01m/60분)"
                ),
                MetricDisplay(label: "수심", value: "1.0m~2.0m"),
                MetricDisplay(label: "기온", value: "23.9℃"),
                MetricDisplay(label: "풍속", value: "0.5m/s")
            ],
            predictionText: "6시간 이내 수위 변화가 +0.50m로 예측돼요",
            imageURL: nil,
            imageName: "ValleyPhotoSample"
        )
    }
}
