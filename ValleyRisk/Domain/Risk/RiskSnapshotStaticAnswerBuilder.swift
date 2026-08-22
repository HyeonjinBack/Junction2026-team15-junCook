//
//  RiskSnapshotStaticAnswerBuilder.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// Gemini를 호출하지 않고 `RiskSnapshot`의 확정 데이터만 안내하는 첫 질문입니다.
nonisolated enum StaticChatQuestion: String, CaseIterable, Identifiable, Sendable {
    case waterDepth
    case weather
    case minMaxWaterDepth
    case waterLevelForecast
    case currentRisk
    case recommendedAction

    var id: String { rawValue }

    func title(for valleyName: String) -> String {
        switch self {
        case .waterDepth:
            return "\(valleyName)의 실제 수심이 궁금해요"
        case .weather:
            return "\(valleyName)의 기상 상태가 궁금해요"
        case .minMaxWaterDepth:
            return "\(valleyName)의 최고·최저 실제 수심이 궁금해요"
        case .waterLevelForecast:
            return "\(valleyName)의 예측 수위가 궁금해요"
        case .currentRisk:
            return "\(valleyName)의 현재 위험등급이 궁금해요"
        case .recommendedAction:
            return "\(valleyName)에서 지켜야 할 행동이 궁금해요"
        }
    }
}

/// 정적 첫 답변은 수치 계산 없이 스냅샷에 적힌 값을 그대로 문장으로 바꿉니다.
nonisolated struct RiskSnapshotStaticAnswerBuilder {
    static func answer(
        for question: StaticChatQuestion,
        snapshot: RiskSnapshot
    ) -> String {
        switch question {
        case .waterDepth:
            return waterDepthAnswer(snapshot)
        case .weather:
            return weatherAnswer(snapshot)
        case .minMaxWaterDepth:
            return depthRangeAnswer(snapshot)
        case .waterLevelForecast:
            return predictionAnswer(snapshot)
        case .currentRisk:
            return riskAnswer(snapshot)
        case .recommendedAction:
            return actionAnswer(snapshot)
        }
    }
}

private extension RiskSnapshotStaticAnswerBuilder {
    nonisolated static func waterDepthAnswer(_ snapshot: RiskSnapshot) -> String {
        let depth = snapshot.water.actualDepth
        guard
            depth.availability == .available,
            let meters = depth.depthMeters,
            let measuredAt = depth.measuredAt
        else {
            return "현재 \(snapshot.valley.name)의 실제 수심은 RISK_SNAPSHOT에서 확인할 수 없습니다. 관측소 수위와 계곡 추정 수위는 실제 수심이 아니므로 대신 안내하지 않습니다."
        }

        return "\(snapshot.valley.name)의 현장 측정 실제 수심은 \(measurement(meters))m입니다. 측정 기준 시각은 \(measuredAt)이며, 출처는 \(depth.source ?? "RISK_SNAPSHOT")입니다."
    }

    nonisolated static func weatherAnswer(_ snapshot: RiskSnapshot) -> String {
        let weather = snapshot.weatherObservation
        guard weather.availability == .available, let observedAt = weather.observedAt else {
            return "현재 \(snapshot.valley.name)의 기상 상태는 RISK_SNAPSHOT에서 확인할 수 없습니다. 데이터가 없거나 오래되었다는 사실이 안전을 의미하지는 않습니다."
        }

        var facts: [String] = []
        if let precipitationType = weather.precipitationType {
            facts.append("강수형태 \(precipitationType)")
        }
        if let rainfall = weather.oneHourRainfallMillimeters {
            facts.append("1시간 강수량 \(measurement(rainfall))mm")
        }
        if let temperature = weather.temperatureCelsius {
            facts.append("기온 \(measurement(temperature))℃")
        }
        if let windSpeed = weather.windSpeedMetersPerSecond {
            facts.append("풍속 \(measurement(windSpeed))m/s")
        }

        guard !facts.isEmpty else {
            return "\(snapshot.valley.name)의 기상 관측 기준 시각은 \(observedAt)이지만, 안내할 관측값은 RISK_SNAPSHOT에서 확인할 수 없습니다. 데이터가 없다는 사실이 안전을 의미하지는 않습니다."
        }

        return "\(snapshot.valley.name)의 기상 상태는 \(facts.joined(separator: ", "))입니다. 관측 기준 시각은 \(observedAt)이며, 출처는 \(weather.source)입니다."
    }

    nonisolated static func depthRangeAnswer(_ snapshot: RiskSnapshot) -> String {
        guard
            let range = snapshot.water.actualDepthRange,
            range.availability == .available,
            let minimum = range.minimumDepthMeters,
            let maximum = range.maximumDepthMeters,
            let startedAt = range.periodStartedAt,
            let endedAt = range.periodEndedAt
        else {
            return "\(snapshot.valley.name)의 최고·최저 실제 수심은 RISK_SNAPSHOT에서 확인할 수 없습니다. 예측 수위나 관측소 수위를 실제 수심 범위로 바꾸어 안내하지 않습니다."
        }

        return "\(snapshot.valley.name)의 실제 수심은 \(measurement(minimum))m부터 \(measurement(maximum))m까지입니다. 집계 기간은 \(startedAt)부터 \(endedAt)까지이며, 출처는 \(range.source ?? "RISK_SNAPSHOT")입니다."
    }

    nonisolated static func predictionAnswer(_ snapshot: RiskSnapshot) -> String {
        let predictions = snapshot.water.predictions
        guard
            predictions.availability == .available,
            let calculatedAt = predictions.calculatedAt,
            !predictions.values.isEmpty
        else {
            return "\(snapshot.valley.name)의 예측 수위는 RISK_SNAPSHOT에서 확인할 수 없습니다. 현재 관측값을 임의로 연장해 예측하지 않습니다."
        }

        let values = predictions.values.prefix(3).map {
            "\($0.forecastAt) \(measurement($0.waterLevelMeters))m"
        }
        return "\(snapshot.valley.name)의 예측 수위는 \(values.joined(separator: ", "))입니다. 예측 계산 기준 시각은 \(calculatedAt)이며 실제 수심과는 다른 값입니다."
    }

    nonisolated static func riskAnswer(_ snapshot: RiskSnapshot) -> String {
        let risk = snapshot.riskAssessment
        guard
            risk.availability == .available,
            let grade = risk.grade,
            let assessedAt = risk.assessedAt
        else {
            return "현재 \(snapshot.valley.name)의 위험등급은 RISK_SNAPSHOT에서 확인할 수 없습니다. 위험등급을 확인할 수 없다는 사실을 안전으로 해석하면 안 됩니다."
        }

        let reason = risk.reasons.isEmpty
            ? "세부 판단 근거는 제공되지 않았습니다."
            : "판단 근거는 \(risk.reasons.joined(separator: ", "))입니다."
        return "\(snapshot.valley.name)의 위험등급은 \(grade)이며 평가 기준 시각은 \(assessedAt)입니다. \(reason)"
    }

    nonisolated static func actionAnswer(_ snapshot: RiskSnapshot) -> String {
        let risk = snapshot.riskAssessment
        guard
            risk.availability == .available,
            let assessedAt = risk.assessedAt,
            !risk.recommendedActions.isEmpty
        else {
            return "현재 \(snapshot.valley.name)의 권장 행동은 RISK_SNAPSHOT에서 확인할 수 없습니다. 현장 통제와 관계 기관의 최신 안전 안내를 우선 확인해 주세요."
        }

        return "\(snapshot.valley.name)의 권장 행동은 \(risk.recommendedActions.joined(separator: " "))입니다. 위험 평가 기준 시각은 \(assessedAt)이며 안내를 임의로 완화하지 않습니다."
    }

    nonisolated static func measurement(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}
