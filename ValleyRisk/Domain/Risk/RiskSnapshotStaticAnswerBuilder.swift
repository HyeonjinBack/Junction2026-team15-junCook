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
            return "현재 \(snapshot.valley.name)의 현장 실제 수심 정보를 확인할 수 없습니다."
                + waterPlayReferenceSentence(snapshot)
                + " 관측소 수위와 계곡 추정 수위는 실제 수심이 아니므로 대신 안내하지 않습니다."
        }

        return "\(snapshot.valley.name)의 현장 측정 실제 수심은 \(measurement(meters))m입니다. 측정 기준 시각은 \(measuredAt)입니다.\(sourceSentence(depth.source))"
    }

    nonisolated static func weatherAnswer(_ snapshot: RiskSnapshot) -> String {
        let weather = snapshot.weatherObservation
        guard weather.availability == .available, let observedAt = weather.observedAt else {
            return "현재 \(snapshot.valley.name)의 기상 상태를 확인할 수 없습니다. 데이터가 없거나 오래되었다는 사실이 안전을 의미하지는 않습니다."
        }

        var facts: [String] = []
        if let precipitationType = weather.precipitationType {
            facts.append("강수형태 \(precipitationType)")
        }
        // 구형 스냅샷 호환용입니다. 새 대시보드 경로는 별도 rainfallObservation을 씁니다.
        if snapshot.rainfallObservation.availability != .available,
           let rainfall = weather.oneHourRainfallMillimeters {
            facts.append("1시간 강수량 \(measurement(rainfall))mm")
        }
        if let temperature = weather.temperatureCelsius {
            facts.append("기온 \(measurement(temperature))℃")
        }
        if let windSpeed = weather.windSpeedMetersPerSecond {
            facts.append("풍속 \(measurement(windSpeed))m/s")
        }

        guard !facts.isEmpty else {
            return "\(snapshot.valley.name)의 기상 관측 기준 시각은 \(observedAt)이지만, 안내할 관측값을 확인할 수 없습니다. 데이터가 없다는 사실이 안전을 의미하지는 않습니다."
        }

        var answer = "\(snapshot.valley.name)의 기상 상태는 \(facts.joined(separator: ", "))입니다. 관측 기준 시각은 \(observedAt)이며, 출처는 \(weather.source)입니다."
        let rain = snapshot.rainfallObservation
        if rain.availability == .available,
           let rainObservedAt = rain.observedAt,
           let accumulated = rain.accumulatedSixtyMinuteMillimeters {
            let latest = rain.latestTenMinuteMillimeters.map {
                ", 최근 10분 \(measurement($0))mm"
            } ?? ""
            answer += " 인근 \(rain.stationName ?? "우량관측소")의 60분 누적 강수량은 \(measurement(accumulated))mm\(latest)이며 관측 기준 시각은 \(rainObservedAt)입니다."
        }
        return answer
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
            return "현재 \(snapshot.valley.name)의 최고·최저 현장 실측 수심을 확인할 수 없습니다."
                + waterPlayReferenceSentence(snapshot)
                + " 등록 평균 수심을 최저 수심으로 바꾸거나 예측 수위·관측소 수위를 실제 수심 범위로 바꾸어 안내하지 않습니다."
        }

        return "\(snapshot.valley.name)의 실제 수심은 \(measurement(minimum))m부터 \(measurement(maximum))m까지입니다. 집계 기간은 \(startedAt)부터 \(endedAt)까지입니다.\(sourceSentence(range.source))"
    }

    nonisolated static func predictionAnswer(_ snapshot: RiskSnapshot) -> String {
        let predictions = snapshot.water.predictions
        guard
            predictions.availability == .available,
            let calculatedAt = predictions.calculatedAt,
            !predictions.values.isEmpty
        else {
            return "현재 \(snapshot.valley.name)의 예측 수위를 확인할 수 없습니다. 현재 관측값을 임의로 연장해 예측하지 않습니다."
        }

        let values = predictions.values.prefix(3).map {
            "\($0.forecastAt) \(measurement($0.waterLevelMeters))m"
        }
        return "\(snapshot.valley.name)의 예측 수위는 \(values.joined(separator: ", "))입니다. 예측 계산 기준 시각은 \(calculatedAt)이며 실제 수심과는 다른 값입니다."
    }

    nonisolated static func riskAnswer(_ snapshot: RiskSnapshot) -> String {
        let risk = snapshot.riskAssessment
        if risk.availability != .available,
           let grade = risk.grade,
           let dhri = risk.dhri {
            let missing = risk.missingInputs.isEmpty
                ? "필수 입력의 완전성을 확인할 수 없습니다."
                : "누락 입력은 \(risk.missingInputs.joined(separator: ", "))입니다."
            return "\(snapshot.valley.name)의 대시보드 부분 계산값은 DHRI \(measurement(dhri)), \(grade)입니다. \(missing) 이 값만으로 현재 안전하다고 판단할 수 없습니다."
        }
        guard
            risk.availability == .available,
            let grade = risk.grade,
            let assessedAt = risk.assessedAt
        else {
            return "현재 \(snapshot.valley.name)의 위험등급을 확인할 수 없습니다. 위험등급을 확인할 수 없다는 사실을 안전으로 해석하면 안 됩니다."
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
            return "현재 \(snapshot.valley.name)의 권장 행동 정보를 확인할 수 없습니다. 현장 통제와 관계 기관의 최신 안전 안내를 우선 확인해 주세요."
        }

        return "\(snapshot.valley.name)의 권장 행동은 다음과 같습니다. \(risk.recommendedActions.joined(separator: " ")) 위험 평가 기준 시각은 \(assessedAt)이며 안내를 임의로 완화하지 않습니다."
    }

    nonisolated static func sourceSentence(_ source: String?) -> String {
        guard let source, !source.isEmpty else { return "" }
        return " 출처는 \(source)입니다."
    }

    nonisolated static func measurement(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    nonisolated static func waterPlayReferenceSentence(_ snapshot: RiskSnapshot) -> String {
        let reference = snapshot.water.waterPlayReference
        guard reference.availability == .available else { return "" }

        var values: [String] = []
        if let average = reference.averageDepthMeters {
            values.append("등록 평균 수심 \(measurement(average))m")
        }
        if let maximum = reference.maximumDepthMeters {
            values.append("등록 최대 수심 \(measurement(maximum))m")
        }
        guard !values.isEmpty else { return "" }

        let area = reference.areaName ?? "인근 물놀이관리지역"
        let distance = reference.matchDistanceKilometers.map {
            ", 계곡에서 약 \(measurement($0))km 거리"
        } ?? ""
        return " 다만 \(area)\(distance)의 \(values.joined(separator: ", ")) 참고값이 있습니다. 이는 생활안전지도 등록 자료이며 현재 현장 수심이 아닙니다."
    }
}
