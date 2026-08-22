//
//  RiskQuestionResolver.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated enum RiskQuestionIntent: String, Codable, CaseIterable, Sendable {
    case actualDepth
    case actualDepthRange
    case temperature
    case precipitationType
    case rainfall
    case windSpeed
    case stationWaterLevel
    case valleyEstimatedWaterLevel
    case waterLevelPredictions
    case visitorSuitability
    case riskAssessment
    case recommendedActions
}

nonisolated struct RiskQuestionMatch: Equatable, Sendable {
    let valleyID: String
    let intents: [RiskQuestionIntent]
    let confidence: Double
}

nonisolated enum RiskQuestionClarificationKind: Equatable, Sendable {
    case waterLevelKind
    case valleySelection
}

nonisolated enum RiskQuestionResolution: Equatable, Sendable {
    case matched(RiskQuestionMatch)
    /// 사용자가 계곡을 직접 고른 뒤 다른 계곡을 명시한 경우입니다.
    case outsideSelectedValley(referencedValleyID: String?)
    case needsClarification(
        preferredValleyID: String?,
        kind: RiskQuestionClarificationKind
    )
    /// 로컬에서 확정한 계곡과 의도는 Gemini가 누락하더라도 보존합니다.
    case needsGemini(
        preferredValleyID: String?,
        recognizedIntents: [RiskQuestionIntent]
    )
}

nonisolated struct RiskQuestionResolver: Sendable {
    static func resolve(
        question: String,
        snapshots: [RiskSnapshot],
        selectedSnapshot: RiskSnapshot? = nil,
        previousIntents: [RiskQuestionIntent] = []
    ) -> RiskQuestionResolution {
        let normalizedQuestion = normalize(question)
        guard !normalizedQuestion.isEmpty else {
            return .needsGemini(
                preferredValleyID: selectedSnapshot?.valley.id,
                recognizedIntents: []
            )
        }
        let intents = detectIntents(in: normalizedQuestion)
        let hasUnqualifiedWaterLevel = containsUnqualifiedWaterLevel(normalizedQuestion)

        let named = snapshots.compactMap { snapshot -> (RiskSnapshot, Double, Int)? in
            let name = normalize(snapshot.valley.name)
            guard !name.isEmpty, normalizedQuestion.contains(name) else { return nil }
            return (snapshot, 1.0, name.count)
        }.sorted { $0.2 > $1.2 }

        let snapshotAndConfidence: (RiskSnapshot, Double)?
        if let longestNameLength = named.first?.2 {
            let longestMatches = named.filter { $0.2 == longestNameLength }
            if let selectedSnapshot,
               let selectedMatch = longestMatches.first(where: {
                   $0.0.snapshotID == selectedSnapshot.snapshotID
               }) {
                snapshotAndConfidence = (selectedMatch.0, selectedMatch.1)
            } else if longestMatches.count == 1, let exact = longestMatches.first {
                snapshotAndConfidence = (exact.0, exact.1)
            } else if selectedSnapshot != nil {
                return .outsideSelectedValley(referencedValleyID: nil)
            } else {
                return .needsClarification(
                    preferredValleyID: nil,
                    kind: .valleySelection
                )
            }
        } else if let selectedSnapshot,
                  snapshots.contains(where: { $0.snapshotID == selectedSnapshot.snapshotID }) {
            let usesPreviousReference = previousIntents.isEmpty == false
                && containsReferenceWord(normalizedQuestion)
            if hasUnqualifiedWaterLevel {
                return .needsClarification(
                    preferredValleyID: selectedSnapshot.valley.id,
                    kind: .waterLevelKind
                )
            }
            if containsUnmatchedValleyReference(normalizedQuestion) {
                return .outsideSelectedValley(referencedValleyID: nil)
            }
            if usesPreviousReference || !intents.isEmpty {
                snapshotAndConfidence = (selectedSnapshot, 0.9)
            } else {
                return .needsGemini(
                    preferredValleyID: selectedSnapshot.valley.id,
                    recognizedIntents: []
                )
            }
        } else if let fuzzy = fuzzySnapshot(in: snapshots, question: normalizedQuestion) {
            snapshotAndConfidence = fuzzy
        } else {
            if hasUnqualifiedWaterLevel {
                return .needsClarification(
                    preferredValleyID: nil,
                    kind: .waterLevelKind
                )
            }
            return .needsGemini(
                preferredValleyID: nil,
                recognizedIntents: intents
            )
        }

        if let selectedSnapshot,
           let referencedSnapshot = snapshotAndConfidence?.0,
           referencedSnapshot.valley.id != selectedSnapshot.valley.id {
            return .outsideSelectedValley(
                referencedValleyID: referencedSnapshot.valley.id
            )
        }

        if hasUnqualifiedWaterLevel {
            return .needsClarification(
                preferredValleyID: snapshotAndConfidence?.0.valley.id,
                kind: .waterLevelKind
            )
        }

        let resolvedIntents = intents.isEmpty && containsReferenceWord(normalizedQuestion)
            ? previousIntents
            : intents
        guard !resolvedIntents.isEmpty else {
            return .needsGemini(
                preferredValleyID: snapshotAndConfidence?.0.valley.id,
                recognizedIntents: []
            )
        }
        if !intents.isEmpty,
           (containsPotentiallyUnmatchedCompositeIntent(
                normalizedQuestion,
                matchedIntentCount: intents.count
           ) || containsPotentiallyMisspelledIntent(
                normalizedQuestion,
                excluding: intents
           )) {
            return .needsGemini(
                preferredValleyID: snapshotAndConfidence?.0.valley.id,
                recognizedIntents: intents
            )
        }

        return .matched(
            RiskQuestionMatch(
                valleyID: snapshotAndConfidence!.0.valley.id,
                intents: resolvedIntents,
                confidence: snapshotAndConfidence!.1
            )
        )
    }
}

private extension RiskQuestionResolver {
    nonisolated static func normalize(_ value: String) -> String {
        value
            .lowercased()
            .replacingOccurrences(of: "[^가-힣a-z0-9]", with: "", options: .regularExpression)
    }

    nonisolated static func containsReferenceWord(_ question: String) -> Bool {
        [
            "그계곡", "이계곡", "저계곡", "그건", "그거", "그정보", "그값",
            "아까", "앞서", "방금", "언제기준"
        ].contains { question.contains($0) }
    }

    /// 이름을 확정하지 못했더라도 명시적인 계곡 표현을 현재 선택 계곡으로 귀속하지 않습니다.
    nonisolated static func containsUnmatchedValleyReference(_ question: String) -> Bool {
        var remaining = question
        for domainTerm in [
            "계곡추정수위", "계곡수위추정", "계곡예측수위", "계곡수위", "계곡수심",
            "계곡추정", "계곡예측"
        ] {
            remaining = remaining.replacingOccurrences(of: domainTerm, with: "")
        }
        for reference in ["그계곡", "이계곡", "저계곡"] {
            remaining = remaining.replacingOccurrences(of: reference, with: "")
        }
        return containsApproximateTerm("계곡", in: remaining, maximumDistance: 1)
    }

    /// 관측소·계곡 추정·예측이라는 수식어가 없는 `수위`는 서로 다른 데이터이므로
    /// Gemini가 임의로 하나를 선택하게 하지 않습니다.
    nonisolated static func containsUnqualifiedWaterLevel(_ question: String) -> Bool {
        var remaining = question
        for qualifiedTerm in [
            "관측소수위", "관측수위", "수위관측",
            "계곡추정수위", "계곡수위추정", "추정수위", "수위추정",
            "예측수위", "미래수위", "수위예측", "수위전망"
        ] {
            remaining = remaining.replacingOccurrences(of: qualifiedTerm, with: "")
        }
        return remaining.contains("수위")
    }

    /// 복합 질문의 연결 항목 수보다 로컬에서 찾은 의도가 부족하면 일부 오타가
    /// 누락됐을 수 있으므로, 불완전한 답을 만들지 않고 Gemini에 구조화 매칭을 맡깁니다.
    nonisolated static func containsPotentiallyUnmatchedCompositeIntent(
        _ question: String,
        matchedIntentCount: Int
    ) -> Bool {
        var remaining = question
        var connectorCount = 0

        for connector in ["그리고", "이랑", "하고", "및", "랑", "와", "과"] {
            while let range = remaining.range(of: connector) {
                connectorCount += 1
                remaining.removeSubrange(range)
            }
        }

        return connectorCount > 0 && matchedIntentCount <= connectorCount
    }

    /// 연결어가 없는 `수심, 기옹` 같은 질문도 이미 찾은 항목만 답하지 않도록
    /// 미인식 의도 키워드의 한 글자 오타 가능성을 감지합니다. 실제 의도 확정은 Gemini가 합니다.
    nonisolated static func containsPotentiallyMisspelledIntent(
        _ question: String,
        excluding intents: [RiskQuestionIntent]
    ) -> Bool {
        let aliases: [(RiskQuestionIntent, [String])] = [
            (.actualDepth, ["수심", "물깊이"]),
            (.actualDepthRange, ["최고수심", "최저수심", "수심범위", "최대수심", "최소수심"]),
            (.temperature, ["기온", "온도"]),
            (.precipitationType, ["강수형태", "비형태"]),
            (.rainfall, ["강수량", "시간강수"]),
            (.windSpeed, ["풍속", "바람"]),
            (.stationWaterLevel, ["관측소수위", "관측수위", "수위관측"]),
            (.valleyEstimatedWaterLevel, ["계곡추정수위", "계곡수위추정", "추정수위", "수위추정"]),
            (.waterLevelPredictions, ["예측수위", "미래수위", "수위예측", "수위전망"]),
            (.visitorSuitability, ["어린이입수", "어린이물놀이", "아이입수", "아이물놀이", "이용적합"]),
            (.riskAssessment, ["위험등급", "위험도", "안전등급"]),
            (.recommendedActions, ["권장행동", "주의사항", "대피"])
        ]

        let exactKeywords = aliases.flatMap(\.1) + [
            "몇도", "더워", "추워", "비와", "눈와", "얼마나내렸",
            "위험해", "안전해", "괜찮아", "어떻게해야", "행동",
            "놀아도돼", "가도돼", "기상상태", "날씨"
        ]
        let unmatchedQuestion = exactKeywords
            .sorted { $0.count > $1.count }
            .reduce(question) { partial, keyword in
                partial.replacingOccurrences(of: keyword, with: "")
            }

        return aliases.contains { intent, keywords in
            guard !intents.contains(intent) else { return false }
            return keywords.contains { keyword in
                containsApproximateTerm(keyword, in: unmatchedQuestion, maximumDistance: 1)
            }
        }
    }

    nonisolated static func containsApproximateTerm(
        _ term: String,
        in question: String,
        maximumDistance: Int
    ) -> Bool {
        let questionCharacters = Array(question)
        let termLength = term.count
        guard termLength > 0, !questionCharacters.isEmpty else { return false }

        for length in max(1, termLength - 1)...(termLength + 1) where length <= questionCharacters.count {
            for start in 0...(questionCharacters.count - length) {
                let candidate = String(questionCharacters[start..<(start + length)])
                if levenshtein(term, candidate) <= maximumDistance {
                    return true
                }
            }
        }
        return false
    }

    nonisolated static func fuzzySnapshot(
        in snapshots: [RiskSnapshot],
        question: String
    ) -> (RiskSnapshot, Double)? {
        let candidates = snapshots.compactMap { snapshot -> (RiskSnapshot, Double)? in
            let name = normalize(snapshot.valley.name)
            guard name.count >= 2 else { return nil }
            let questionCharacters = Array(question)
            let nameLength = name.count
            let lengths = max(1, nameLength - 1)...(nameLength + 1)
            let distance = lengths
                .filter { $0 <= questionCharacters.count }
                .map { length in
                    (0...(questionCharacters.count - length)).map { start in
                        levenshtein(name, String(questionCharacters[start..<(start + length)]))
                    }.min() ?? Int.max
                }
                .min() ?? Int.max
            guard distance <= max(1, name.count / 3) else { return nil }
            return (snapshot, 0.85)
        }
        guard candidates.count == 1 else { return nil }
        return candidates[0]
    }

    nonisolated static func detectIntents(in question: String) -> [RiskQuestionIntent] {
        var result: [RiskQuestionIntent] = []
        func add(_ intent: RiskQuestionIntent, when condition: Bool) {
            if condition && !result.contains(intent) { result.append(intent) }
        }

        let mentionsVisitor = [
            "어린이", "아이", "아동", "유아", "초등학생", "성인", "노약자", "세이하"
        ].contains { question.contains($0) }
        let asksSuitability = [
            "들어가", "입수", "물놀이", "데려가", "이용해도", "적합", "만한가"
        ].contains { question.contains($0) }
        let isVisitorSuitabilityQuestion = mentionsVisitor && asksSuitability

        add(.visitorSuitability, when: isVisitorSuitabilityQuestion)
        add(.actualDepthRange, when: ["최고수심", "최저수심", "수심범위", "최대수심", "최소수심"].contains { question.contains($0) })
        add(.actualDepth, when: ["수심", "물깊이"].contains { question.contains($0) } && !result.contains(.actualDepthRange))
        add(.temperature, when: ["기온", "온도", "몇도", "더워", "추워"].contains { question.contains($0) })
        add(.precipitationType, when: ["강수형태", "비형태", "비와", "눈와"].contains { question.contains($0) })
        add(.rainfall, when: question.contains("강수량") || question.contains("시간강수") || question.contains("얼마나내렸"))
        add(.windSpeed, when: question.contains("풍속") || question.contains("바람"))
        add(.stationWaterLevel, when: ["관측소수위", "관측수위", "수위관측"].contains { question.contains($0) })
        add(.valleyEstimatedWaterLevel, when: ["계곡추정수위", "계곡수위추정", "추정수위", "수위추정"].contains { question.contains($0) })
        add(.waterLevelPredictions, when: ["예측수위", "미래수위", "수위예측", "수위전망"].contains { question.contains($0) })
        add(.riskAssessment, when: !isVisitorSuitabilityQuestion && ["위험등급", "위험도", "안전등급", "위험해", "안전해", "괜찮아"].contains { question.contains($0) })
        add(.recommendedActions, when: !isVisitorSuitabilityQuestion && ["권장행동", "어떻게해야", "행동", "주의사항", "대피", "놀아도돼", "가도돼"].contains { question.contains($0) })

        if question.contains("기상상태") || question.contains("날씨") {
            add(.precipitationType, when: true)
            add(.rainfall, when: true)
            add(.temperature, when: true)
            add(.windSpeed, when: true)
        }
        return result
    }

    nonisolated static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs), b = Array(rhs)
        var row = Array(0...b.count)
        for i in 1...a.count {
            var next = [i]
            for j in 1...b.count {
                next.append(a[i - 1] == b[j - 1]
                    ? row[j - 1]
                    : min(row[j - 1], row[j], next[j - 1]) + 1)
            }
            row = next
        }
        return row[b.count]
    }
}
