//
//  RiskSnapshotQueryAnswerBuilder.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// 매칭된 질문 의도를 `RiskSnapshot`의 확정값으로만 답변합니다.
/// 수치 계산과 의미 변경은 하지 않으며, 각 값의 기준 시각을 함께 안내합니다.
nonisolated struct RiskSnapshotQueryAnswerBuilder {
    static func answer(
        for intents: [RiskQuestionIntent],
        snapshot: RiskSnapshot
    ) -> String {
        let intents = intents.reduce(into: [RiskQuestionIntent]()) { result, intent in
            if !result.contains(intent) { result.append(intent) }
        }
        guard !intents.isEmpty else {
            return "\(snapshot.valley.name)의 요청한 정보는 RISK_SNAPSHOT에서 확인할 수 없습니다."
        }

        let weatherIntents: Set<RiskQuestionIntent> = [
            .temperature, .precipitationType, .rainfall, .windSpeed
        ]
        var answers: [String] = []

        let requestedWeather = intents.filter(weatherIntents.contains)
        if !requestedWeather.isEmpty {
            answers.append(weatherAnswer(for: requestedWeather, snapshot: snapshot))
        }

        answers.append(contentsOf: intents
            .filter { !weatherIntents.contains($0) }
            .map { answer(for: $0, snapshot: snapshot) })

        return answers.filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func answer(
        for match: RiskQuestionMatch,
        snapshot: RiskSnapshot
    ) -> String {
        guard match.valleyID == snapshot.valley.id else {
            return "선택한 계곡과 질문의 계곡이 일치하는지 확인할 수 없습니다."
        }
        return answer(for: match.intents, snapshot: snapshot)
    }
}

private extension RiskSnapshotQueryAnswerBuilder {
    nonisolated static func answer(
        for intent: RiskQuestionIntent,
        snapshot: RiskSnapshot
    ) -> String {
        switch intent {
        case .actualDepth:
            let value = snapshot.water.actualDepth
            guard
                value.availability == .available,
                let depth = value.depthMeters,
                let measuredAt = value.measuredAt
            else {
                return unavailable("실제 수심", snapshot.valley.name, value.availability)
                    + " 관측소 수위나 계곡 추정 수위를 실제 수심으로 대신 안내하지 않습니다."
            }
            return "\(snapshot.valley.name)의 실제 수심은 \(format(depth))m입니다. 측정 기준 시각은 \(measuredAt)이며, 출처는 \(value.source ?? "RISK_SNAPSHOT")입니다."

        case .actualDepthRange:
            guard
                let value = snapshot.water.actualDepthRange,
                value.availability == .available,
                let minimum = value.minimumDepthMeters,
                let maximum = value.maximumDepthMeters,
                let startedAt = value.periodStartedAt,
                let endedAt = value.periodEndedAt
            else {
                return "\(snapshot.valley.name)의 실제 수심 범위는 RISK_SNAPSHOT에서 확인할 수 없습니다. 관측소 수위와 예측 수위를 실제 수심으로 바꾸지 않습니다."
            }
            return "\(snapshot.valley.name)의 실제 수심 범위는 \(format(minimum))m부터 \(format(maximum))m까지입니다. 집계 기간은 \(startedAt)부터 \(endedAt)까지이며, 출처는 \(value.source ?? "RISK_SNAPSHOT")입니다."

        case .stationWaterLevel:
            let value = snapshot.water.stationObservation
            guard
                value.availability == .available,
                let level = value.waterLevelMeters,
                let observedAt = value.observedAt
            else {
                return unavailable("관측소 수위", snapshot.valley.name, value.availability)
            }
            return "\(snapshot.valley.name) 인근 \(value.stationName ?? "관측소")의 관측소 수위는 \(format(level))m입니다. 관측 기준 시각은 \(observedAt)이며 실제 계곡 수심과 다른 값입니다."

        case .valleyEstimatedWaterLevel:
            let value = snapshot.water.valleyEstimate
            guard
                value.availability == .available,
                let level = value.waterLevelMeters,
                let calculatedAt = value.calculatedAt,
                let referenceAt = value.referenceObservationAt
            else {
                return unavailable("계곡 추정 수위", snapshot.valley.name, value.availability)
            }
            return "\(snapshot.valley.name)의 계곡 추정 수위는 \(format(level))m입니다. 계산 기준 시각은 \(calculatedAt), 사용한 관측 기준 시각은 \(referenceAt)이며 실제 수심과 다른 값입니다."

        case .waterLevelPredictions:
            let value = snapshot.water.predictions
            guard
                value.availability == .available,
                let calculatedAt = value.calculatedAt,
                !value.values.isEmpty
            else {
                return unavailable("예측 수위", snapshot.valley.name, value.availability)
            }
            let values = value.values.prefix(6).map {
                "\($0.forecastAt) \(format($0.waterLevelMeters))m"
            }.joined(separator: ", ")
            return "\(snapshot.valley.name)의 예측 수위는 \(values)입니다. 예측 계산 기준 시각은 \(calculatedAt)이며 실제 수심과 다른 값입니다."

        case .riskAssessment:
            let value = snapshot.riskAssessment
            guard
                value.availability == .available,
                let grade = value.grade,
                let assessedAt = value.assessedAt
            else {
                return unavailable("위험등급", snapshot.valley.name, value.availability)
                    + " 확인할 수 없다는 사실을 안전으로 해석하면 안 됩니다."
            }
            let reasons = value.reasons.isEmpty
                ? "세부 판단 근거는 제공되지 않았습니다."
                : "판단 근거는 \(value.reasons.joined(separator: ", "))입니다."
            return "\(snapshot.valley.name)의 위험등급은 \(grade)이며 평가 기준 시각은 \(assessedAt)입니다. \(reasons)"

        case .recommendedActions:
            let value = snapshot.riskAssessment
            guard
                value.availability == .available,
                let assessedAt = value.assessedAt,
                !value.recommendedActions.isEmpty
            else {
                return unavailable("권장 행동", snapshot.valley.name, value.availability)
            }
            return "\(snapshot.valley.name)의 권장 행동은 \(value.recommendedActions.joined(separator: " "))입니다. 위험 평가 기준 시각은 \(assessedAt)이며 안내를 임의로 완화하지 않습니다."

        case .temperature, .precipitationType, .rainfall, .windSpeed:
            return weatherAnswer(for: [intent], snapshot: snapshot)
        }
    }

    nonisolated static func weatherAnswer(
        for intents: [RiskQuestionIntent],
        snapshot: RiskSnapshot
    ) -> String {
        let weather = snapshot.weatherObservation
        guard weather.availability == .available, let observedAt = weather.observedAt else {
            let labels = intents.map(weatherLabel).joined(separator: "·")
            return unavailable(labels, snapshot.valley.name, weather.availability)
                + " 데이터가 없거나 오래되었다는 사실이 안전을 의미하지는 않습니다."
        }

        var facts: [String] = []
        var missing: [String] = []
        for intent in intents {
            let fact: String?
            switch intent {
            case .temperature:
                fact = weather.temperatureCelsius.map { "기온 \(format($0))℃" }
            case .precipitationType:
                fact = weather.precipitationType.map { "강수형태 \($0)" }
            case .rainfall:
                fact = weather.oneHourRainfallMillimeters.map { "1시간 강수량 \(format($0))mm" }
            case .windSpeed:
                fact = weather.windSpeedMetersPerSecond.map { "풍속 \(format($0))m/s" }
            default:
                fact = nil
            }

            if let fact {
                facts.append(fact)
            } else {
                missing.append(weatherLabel(intent))
            }
        }

        var sentences: [String] = []
        if !facts.isEmpty {
            sentences.append("\(snapshot.valley.name)의 \(facts.joined(separator: ", "))입니다.")
            sentences.append("관측 기준 시각은 \(observedAt)이며, 출처는 \(weather.source)입니다.")
        }
        if !missing.isEmpty {
            sentences.append("\(missing.joined(separator: "·"))은 RISK_SNAPSHOT에서 확인할 수 없습니다.")
        }
        return sentences.joined(separator: " ")
    }

    nonisolated static func weatherLabel(_ intent: RiskQuestionIntent) -> String {
        switch intent {
        case .temperature: return "기온"
        case .precipitationType: return "강수형태"
        case .rainfall: return "1시간 강수량"
        case .windSpeed: return "풍속"
        default: return "기상 정보"
        }
    }

    nonisolated static func unavailable(
        _ label: String,
        _ name: String,
        _ availability: RiskSnapshot.Availability
    ) -> String {
        switch availability {
        case .stale:
            return "\(name)의 \(label)은 오래된 데이터이므로 현재 값으로 안내할 수 없습니다."
        case .available, .unavailable:
            return "\(name)의 \(label)은 RISK_SNAPSHOT에서 확인할 수 없습니다."
        }
    }

    nonisolated static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}
