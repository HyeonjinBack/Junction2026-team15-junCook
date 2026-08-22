//
//  DashboardDisplayModel.swift
//  ValleyRisk
//

import Foundation
import SwiftUI

/// 상승/하강/유지 요약 칩 하나의 표시 값입니다.
struct TrendChipDisplay: Identifiable, Equatable {
    let label: String
    let count: Int

    var id: String { label }
    var text: String { "\(label) \(count)" }
}

/// 대시보드 상단(날짜·타이틀·게이지·칩·갱신 시각) 표시 값입니다.
struct DashboardSummaryDisplay: Equatable {
    let dateText: String
    let headlinePrefix: String
    let headlineHighlight: String
    let headlineHighlightColor: Color
    let headlineSuffix: String
    let gaugeFillRatio: CGFloat
    let levelDeltaText: String
    let trendChips: [TrendChipDisplay]
    let updatedTimeText: String
}

/// 계곡 카드의 라벨-값 한 행입니다. value는 SemiBold, detail은 Medium으로 그립니다.
struct MetricDisplay: Identifiable, Equatable {
    let label: String
    let value: String
    let detail: String?

    init(label: String, value: String, detail: String? = nil) {
        self.label = label
        self.value = value
        self.detail = detail
    }

    var id: String { label }
}

/// 위험 계곡 카드 하나의 표시 값입니다.
struct RiskValleyCardDisplay: Identifiable, Equatable {
    let id: String
    let name: String
    let riskGrade: RiskGrade
    let riskLabel: String
    let address: String
    let facilityTags: [String]
    let metrics: [MetricDisplay]
    let predictionText: String
    /// 원격 이미지가 우선이고, 없으면 로컬 에셋 이름을 씁니다.
    let imageURL: URL?
    let imageName: String?
}

/// 매퍼가 카드에 얹을 계곡별 부가 정보(TourAPI 원본)입니다.
nonisolated struct DashboardValleyDetail {
    let address: String?
    let imageURL: URL?
}
