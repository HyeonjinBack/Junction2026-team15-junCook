//
//  DashboardFormatter.swift
//  ValleyRisk
//

import Foundation

/// 대시보드 표시용 문자열 포맷 함수 모음입니다.
///
/// 실데이터 연동 시 ContentViewModel의 요약 결과를 표시용 모델로 매핑할 때 사용합니다.
nonisolated enum DashboardFormatter {

    /// 수위 변화량. 양수는 +, 0은 부호 없이 소수 둘째 자리까지 표기합니다.
    static func deltaText(_ delta: Double) -> String {
        if delta == 0 {
            return "0.00m"
        }
        return String(format: "%+.2fm", delta)
    }

    /// 수위와 변화량을 한 행으로 합칩니다. 예: "2.10m(-0.01m/60분)"
    static func levelWithChange(level: Double, change: Double, windowMinutes: Int) -> String {
        String(format: "%.2fm(%@/%d분)", level, deltaText(change), windowMinutes)
    }

    /// 수심 범위. 예: "1.0m~2.0m"
    static func depthRange(minimum: Double, maximum: Double) -> String {
        String(format: "%.1fm~%.1fm", minimum, maximum)
    }

    /// 기온. 예: "23.9℃"
    static func temperature(_ celsius: Double) -> String {
        String(format: "%.1f℃", celsius)
    }

    /// 풍속. 예: "0.5m/s"
    static func windSpeed(_ metersPerSecond: Double) -> String {
        String(format: "%.1fm/s", metersPerSecond)
    }

    /// 한국어 날짜. 예: "8월 22일 토요일"
    static func koreanDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 EEEE"
        return formatter.string(from: date)
    }

    /// 24시간제 시각. 예: "18:00"
    static func clockTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    /// 수위 변화 예측 문장. 예: "6시간 이내 수위 변화가 +0.50m로 예측돼요"
    static func predictionSentence(hours: Int, delta: Double) -> String {
        "\(hours)시간 이내 수위 변화가 \(deltaText(delta))로 예측돼요"
    }
}
