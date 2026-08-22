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
            return "\(snapshot.valley.name)에서 어떤 안전 정보를 확인할지 다시 질문해 주세요."
        }

        let weatherIntents: Set<RiskQuestionIntent> = [
            .temperature, .precipitationType, .windSpeed
        ]
        var answers: [String] = []

        let requestedWeather = intents.filter(weatherIntents.contains)
        if !requestedWeather.isEmpty {
            answers.append(weatherAnswer(for: requestedWeather, snapshot: snapshot))
        }
        if intents.contains(.rainfall) {
            answers.append(rainfallAnswer(snapshot))
        }

        if intents.contains(.visitorSuitability) {
            answers.append(visitorSuitabilityAnswer(snapshot))
            return answers.filter { !$0.isEmpty }.joined(separator: " ")
        }

        answers.append(contentsOf: intents
            .filter { !weatherIntents.contains($0) && $0 != .rainfall }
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
                return unavailable("현장 실제 수심", snapshot.valley.name, value.availability)
                    + waterPlayReferenceSentence(snapshot)
                    + " 관측소 수위나 계곡 추정 수위를 실제 수심으로 대신 안내하지 않습니다."
            }
            return "\(snapshot.valley.name)의 실제 수심은 \(format(depth))m입니다. 측정 기준 시각은 \(measuredAt)입니다.\(sourceSentence(value.source))"

        case .actualDepthRange:
            guard
                let value = snapshot.water.actualDepthRange,
                value.availability == .available,
                let minimum = value.minimumDepthMeters,
                let maximum = value.maximumDepthMeters,
                let startedAt = value.periodStartedAt,
                let endedAt = value.periodEndedAt
            else {
                return "현재 \(snapshot.valley.name)의 최저·최고 현장 실측 수심 범위를 확인할 수 없습니다."
                    + waterPlayReferenceSentence(snapshot)
                    + " 등록 평균 수심을 최저 수심으로 바꾸거나 관측소 수위와 예측 수위를 실제 수심으로 바꾸지 않습니다."
            }
            return "\(snapshot.valley.name)의 실제 수심 범위는 \(format(minimum))m부터 \(format(maximum))m까지입니다. 집계 기간은 \(startedAt)부터 \(endedAt)까지입니다.\(sourceSentence(value.source))"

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

        case .visitorSuitability:
            return visitorSuitabilityAnswer(snapshot)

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
            return "\(snapshot.valley.name)의 권장 행동은 다음과 같습니다. \(value.recommendedActions.joined(separator: " ")) 위험 평가 기준 시각은 \(assessedAt)이며 안내를 임의로 완화하지 않습니다."

        case .rainfall:
            return rainfallAnswer(snapshot)

        case .temperature, .precipitationType, .windSpeed:
            return weatherAnswer(for: [intent], snapshot: snapshot)
        }
    }

    nonisolated static func rainfallAnswer(_ snapshot: RiskSnapshot) -> String {
        let rain = snapshot.rainfallObservation
        guard
            rain.availability == .available,
            let observedAt = rain.observedAt,
            let accumulated = rain.accumulatedSixtyMinuteMillimeters
        else {
            return unavailable("60분 누적 강수량", snapshot.valley.name, rain.availability)
                + " 미관측을 0mm로 바꾸지 않습니다."
        }

        var facts = ["60분 누적 \(format(accumulated))mm"]
        if let latest = rain.latestTenMinuteMillimeters {
            facts.append("최근 10분 \(format(latest))mm")
        }
        let station = rain.stationName ?? "우량관측소"
        let distance = rain.matchDistanceKilometers.map {
            " 계곡과의 거리는 \(format($0))km입니다."
        } ?? ""
        return "\(snapshot.valley.name) 인근 \(station)의 강수량은 \(facts.joined(separator: ", "))입니다. 관측 기준 시각은 \(observedAt)이며 출처는 \(rain.source)입니다.\(distance)"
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
            sentences.append("현재 \(snapshot.valley.name)의 \(missing.joined(separator: "·")) 정보를 확인할 수 없습니다.")
        }
        return sentences.joined(separator: " ")
    }

    nonisolated static func visitorSuitabilityAnswer(_ snapshot: RiskSnapshot) -> String {
        let name = snapshot.valley.name
        let depth = snapshot.water.actualDepth
        let risk = snapshot.riskAssessment
        var sentences: [String] = []
        var missing: [String] = []

        if depth.availability == .available,
           let meters = depth.depthMeters,
           let measuredAt = depth.measuredAt {
            sentences.append(
                "\(name)의 실제 수심은 \(format(meters))m이며 측정 기준 시각은 \(measuredAt)입니다.\(sourceSentence(depth.source))"
            )
        } else {
            missing.append("실제 수심")
            let reference = waterPlayReferenceSentence(snapshot)
                .trimmingCharacters(in: .whitespaces)
            if !reference.isEmpty {
                sentences.append(reference)
            }
        }

        if risk.availability == .available,
           let grade = risk.grade,
           let assessedAt = risk.assessedAt {
            let reasons = risk.reasons.isEmpty
                ? ""
                : " 판단 근거는 \(risk.reasons.joined(separator: ", "))입니다."
            sentences.append(
                "\(name)의 위험등급은 \(grade)이며 평가 기준 시각은 \(assessedAt)입니다.\(reasons)"
            )

            if !risk.recommendedActions.isEmpty {
                sentences.append("권장 행동은 다음과 같습니다. \(risk.recommendedActions.joined(separator: " "))")
            }
        } else {
            missing.append("위험등급")
        }

        if missing.isEmpty {
            sentences.append("이 정보에는 연령별 이용 기준이 없어 어린이에게 적합하다고 단정할 수 없습니다.")
        } else {
            sentences.append(
                "현재 \(name)의 \(missing.joined(separator: "·")) 정보를 확인할 수 없어 어린이 이용 적합성을 판단할 수 없습니다. 따라서 물에 들어가도 된다고 안내할 수 없습니다."
            )
        }

        return sentences.joined(separator: " ")
    }

    nonisolated static func weatherLabel(_ intent: RiskQuestionIntent) -> String {
        switch intent {
        case .temperature: return "기온"
        case .precipitationType: return "강수형태"
        case .rainfall: return "60분 누적 강수량"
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
            return "현재 \(name)의 \(label) 정보를 확인할 수 없습니다."
        }
    }

    nonisolated static func sourceSentence(_ source: String?) -> String {
        guard let source, !source.isEmpty else { return "" }
        return " 출처는 \(source)입니다."
    }

    nonisolated static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    nonisolated static func waterPlayReferenceSentence(_ snapshot: RiskSnapshot) -> String {
        let reference = snapshot.water.waterPlayReference
        guard reference.availability == .available else { return "" }

        var values: [String] = []
        if let average = reference.averageDepthMeters {
            values.append("등록 평균 수심 \(format(average))m")
        }
        if let maximum = reference.maximumDepthMeters {
            values.append("등록 최대 수심 \(format(maximum))m")
        }
        guard !values.isEmpty else { return "" }

        let area = reference.areaName ?? "인근 물놀이관리지역"
        let distance = reference.matchDistanceKilometers.map {
            ", 계곡에서 약 \(format($0))km 거리"
        } ?? ""
        return " 다만 \(area)\(distance)의 \(values.joined(separator: ", ")) 참고값이 있습니다. 이는 생활안전지도 등록 자료이며 현재 현장 수심이 아닙니다."
    }
}
