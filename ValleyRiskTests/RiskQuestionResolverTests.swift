//
//  RiskQuestionResolverTests.swift
//  ValleyRiskTests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest
@testable import ValleyRisk

final class RiskQuestionResolverTests: XCTestCase {
    func testExactValleyAndCompositeQuestionMatchMultipleIntents() {
        let result = RiskQuestionResolver.resolve(
            question: "고선계곡의 기온과 강수량, 풍속을 알려줘",
            snapshots: [snapshot(name: "고선계곡", id: "go-seon")]
        )

        guard case .matched(let match) = result else { return XCTFail("계곡과 복수 의도가 매칭되어야 합니다.") }
        XCTAssertEqual(match.valleyID, "go-seon")
        XCTAssertEqual(match.confidence, 1.0)
        XCTAssertEqual(Set(match.intents), Set([.temperature, .rainfall, .windSpeed]))
    }

    func testTypoInValleyNameUsesHighConfidenceFuzzyMatch() {
        let result = RiskQuestionResolver.resolve(
            question: "고선계곡ㄱ의 수심이 궁금해",
            snapshots: [snapshot(name: "고선계곡", id: "go-seon")]
        )

        guard case .matched(let match) = result else { return XCTFail("경미한 계곡명 오타는 매칭되어야 합니다.") }
        XCTAssertEqual(match.valleyID, "go-seon")
        XCTAssertGreaterThanOrEqual(match.confidence, 0.8)
        XCTAssertEqual(match.intents, [.actualDepth])
    }

    func testQuestionWithoutValleyUsesSelectedSnapshot() {
        let selected = snapshot(name: "문경계곡", id: "mungyeong")
        let result = RiskQuestionResolver.resolve(
            question: "현재 위험등급이 궁금해",
            snapshots: [snapshot(name: "고선계곡", id: "go-seon"), selected],
            selectedSnapshot: selected
        )

        guard case .matched(let match) = result else { return XCTFail("선택 계곡을 사용해야 합니다.") }
        XCTAssertEqual(match.valleyID, "mungyeong")
        XCTAssertEqual(match.intents, [.riskAssessment])
    }

    func testChildEntryQuestionMatchesVisitorSuitabilityIntent() {
        let selected = snapshot(name: "빙계계곡", id: "binggye")
        let result = RiskQuestionResolver.resolve(
            question: "빙계계곡이 8세 이하의 어린이가 들어갈 만한가?",
            snapshots: [selected],
            selectedSnapshot: selected
        )

        guard case .matched(let match) = result else {
            return XCTFail("어린이 입수 질문은 이용 적합성 의도로 연결되어야 합니다.")
        }
        XCTAssertEqual(match.valleyID, selected.valley.id)
        XCTAssertEqual(match.intents, [.visitorSuitability])
    }

    func testPreviousIntentResolvesReferenceQuestion() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let result = RiskQuestionResolver.resolve(
            question: "그 계곡의 기준 시각도 알려줘",
            snapshots: [selected],
            selectedSnapshot: selected,
            previousIntents: [.actualDepth]
        )

        guard case .matched(let match) = result else { return XCTFail("지시어는 이전 의도를 사용해야 합니다.") }
        XCTAssertEqual(match.intents, [.actualDepth])
    }

    func testOtherValleyNameIsRejectedWhenValleyContextIsSelected() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let other = snapshot(name: "문경계곡", id: "mungyeong")
        let result = RiskQuestionResolver.resolve(
            question: "문경계곡의 관측소 수위",
            snapshots: [selected, other],
            selectedSnapshot: selected
        )

        guard case .outsideSelectedValley(let referencedValleyID) = result else {
            return XCTFail("선택한 계곡과 다른 계곡은 현재 문맥에서 차단해야 합니다.")
        }
        XCTAssertEqual(referencedValleyID, "mungyeong")
    }

    func testAmbiguousQuestionWithoutValleyNeedsGemini() {
        let result = RiskQuestionResolver.resolve(
            question: "그거 알려줘",
            snapshots: [snapshot(name: "고선계곡", id: "go-seon"), snapshot(name: "문경계곡", id: "mungyeong")]
        )

        guard case .needsGemini = result else { return XCTFail("모호한 질문은 Gemini로 넘겨야 합니다.") }
    }

    func testBareWaterLevelRequiresLocalClarification() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let result = RiskQuestionResolver.resolve(
            question: "수위 알려줘",
            snapshots: [selected],
            selectedSnapshot: selected
        )

        guard case .needsClarification(let preferredValleyID, let kind) = result else {
            return XCTFail("구분 없는 수위 질문은 Gemini로 넘기지 않고 앱이 확인해야 합니다.")
        }
        XCTAssertEqual(preferredValleyID, selected.valley.id)
        XCTAssertEqual(kind, .waterLevelKind)
    }

    func testCompositeQuestionWithPartiallyUnknownIntentNeedsGemini() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let result = RiskQuestionResolver.resolve(
            question: "수심이랑 기옹 알려줘",
            snapshots: [selected],
            selectedSnapshot: selected
        )

        guard case .needsGemini(let preferredValleyID, let recognizedIntents) = result else {
            return XCTFail("인식된 수심만 답하고 기온 오타를 누락하면 안 됩니다.")
        }
        XCTAssertEqual(preferredValleyID, selected.valley.id)
        XCTAssertEqual(recognizedIntents, [.actualDepth])
    }

    func testUnmatchedExplicitValleyNameIsRejectedInSelectedContext() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let other = snapshot(name: "문경계곡", id: "mungyeong")
        let result = RiskQuestionResolver.resolve(
            question: "뭉개계곡의 기온 알려줘",
            snapshots: [selected, other],
            selectedSnapshot: selected
        )

        guard case .outsideSelectedValley(let referencedValleyID) = result else {
            return XCTFail("확정하지 못한 다른 계곡명도 선택 문맥에 귀속하면 안 됩니다.")
        }
        XCTAssertNil(referencedValleyID)
    }

    func testConnectorlessCompositeTypoNeedsGemini() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")

        for question in ["수심, 기옹 알려줘", "수심 기옹", "수심도 기옹도"] {
            let result = RiskQuestionResolver.resolve(
                question: question,
                snapshots: [selected],
                selectedSnapshot: selected
            )

            guard case .needsGemini(let preferredValleyID, let recognizedIntents) = result else {
                return XCTFail("\(question)에서 기온 오타를 조용히 누락하면 안 됩니다.")
            }
            XCTAssertEqual(preferredValleyID, selected.valley.id)
            XCTAssertEqual(recognizedIntents, [.actualDepth])
        }
    }

    func testValleySuffixTypoDoesNotFallBackToSelectedValley() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let other = snapshot(name: "문경계곡", id: "mungyeong")
        let result = RiskQuestionResolver.resolve(
            question: "뭉경계굑의 기온 알려줘",
            snapshots: [selected, other],
            selectedSnapshot: selected
        )

        guard case .outsideSelectedValley(let referencedValleyID) = result else {
            return XCTFail("계곡 접미사까지 틀려도 현재 선택 계곡으로 바꾸면 안 됩니다.")
        }
        XCTAssertNil(referencedValleyID)
    }

    func testValleyEstimatedWaterLevelTermUsesSelectedValleyWithoutGemini() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let result = RiskQuestionResolver.resolve(
            question: "계곡 추정 수위 알려줘",
            snapshots: [selected, snapshot(name: "문경계곡", id: "mungyeong")],
            selectedSnapshot: selected
        )

        guard case .matched(let match) = result else {
            return XCTFail("도메인 용어의 '계곡'을 다른 계곡명으로 오인하면 안 됩니다.")
        }
        XCTAssertEqual(match.valleyID, selected.valley.id)
        XCTAssertEqual(match.intents, [.valleyEstimatedWaterLevel])
    }

    func testQualifiedWaterLevelWithReversedWordOrderDoesNotClarify() {
        let selected = snapshot(name: "고선계곡", id: "go-seon")
        let result = RiskQuestionResolver.resolve(
            question: "수위 예측 알려줘",
            snapshots: [selected],
            selectedSnapshot: selected
        )

        guard case .matched(let match) = result else {
            return XCTFail("'수위 예측'은 명확한 예측 수위 의도로 연결해야 합니다.")
        }
        XCTAssertEqual(match.intents, [.waterLevelPredictions])
    }

    func testDuplicateValleyNamePrefersSelectedSnapshot() {
        let first = snapshot(name: "용추계곡", id: "yongchu-1")
        let selected = snapshot(name: "용추계곡", id: "yongchu-2")
        let result = RiskQuestionResolver.resolve(
            question: "용추계곡 기온 알려줘",
            snapshots: [first, selected],
            selectedSnapshot: selected
        )

        guard case .matched(let match) = result else {
            return XCTFail("동명 계곡은 현재 선택한 스냅샷을 우선해야 합니다.")
        }
        XCTAssertEqual(match.valleyID, selected.valley.id)
    }

    func testQueryAnswerBuilderPreservesUnavailableAndStaleStates() {
        var stale = snapshot(name: "고선계곡", id: "go-seon")
        stale = snapshot(name: stale.valley.name, id: stale.valley.id, weatherAvailability: .stale)
        let answer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.temperature, .rainfall],
            snapshot: stale
        )
        XCTAssertTrue(answer.contains("오래된 데이터"))

        let unavailable = snapshot(name: "고선계곡", id: "go-seon", weatherAvailability: .unavailable)
        let unavailableAnswer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.temperature],
            snapshot: unavailable
        )
        XCTAssertTrue(unavailableAnswer.contains("확인할 수 없습니다"))
    }

    func testQueryAnswerBuilderSeparatesDepthFromWaterLevels() {
        let snapshot = snapshot(name: "고선계곡", id: "go-seon")
        let answer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.actualDepth, .stationWaterLevel, .valleyEstimatedWaterLevel, .waterLevelPredictions],
            snapshot: snapshot
        )

        XCTAssertTrue(answer.contains("실제 수심은 0.85m"))
        XCTAssertTrue(answer.contains("관측소 수위는 1.8m"))
        XCTAssertTrue(answer.contains("계곡 추정 수위는 2.1m"))
        XCTAssertTrue(answer.contains("예측 수위는"))
        XCTAssertTrue(answer.contains("실제 수심과 다른 값"))
    }
}

private extension RiskQuestionResolverTests {
    func snapshot(
        name: String,
        id: String,
        weatherAvailability: RiskSnapshot.Availability = .available
    ) -> RiskSnapshot {
        RiskSnapshot(
            snapshotID: id,
            generatedAt: "2026-08-22T09:30:00+09:00",
            valley: .init(id: id, name: name, latitude: 36.1, longitude: 128.1),
            weatherObservation: .init(
                availability: weatherAvailability,
                source: "기상청",
                observedAt: "2026-08-22T09:10:00+09:00",
                precipitationType: "비",
                oneHourRainfallMillimeters: 3.5,
                temperatureCelsius: 22,
                windSpeedMetersPerSecond: 4
            ),
            water: .init(
                stationObservation: .init(
                    availability: .available,
                    source: "홍수통제소",
                    stationCode: "station",
                    stationName: "관측소",
                    observedAt: "2026-08-22T09:00:00+09:00",
                    waterLevelMeters: 1.8
                ),
                valleyEstimate: .init(
                    availability: .available,
                    calculatedAt: "2026-08-22T09:15:00+09:00",
                    referenceObservationAt: "2026-08-22T09:00:00+09:00",
                    waterLevelMeters: 2.1,
                    methodVersion: "v1"
                ),
                actualDepth: .init(
                    availability: .available,
                    source: "현장",
                    measuredAt: "2026-08-22T09:00:00+09:00",
                    depthMeters: 0.85
                ),
                actualDepthRange: nil,
                predictions: .init(
                    availability: .available,
                    calculatedAt: "2026-08-22T09:30:00+09:00",
                    methodVersion: "v1",
                    values: [.init(forecastAt: "2026-08-22T10:00:00+09:00", waterLevelMeters: 2.2)]
                )
            ),
            riskAssessment: .init(
                availability: .available,
                assessedAt: "2026-08-22T09:20:00+09:00",
                grade: "주의",
                reasons: ["강수"],
                recommendedActions: ["물가에서 이탈하세요."]
            )
        )
    }
}
