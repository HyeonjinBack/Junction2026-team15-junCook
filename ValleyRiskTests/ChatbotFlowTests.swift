//
//  ChatbotFlowTests.swift
//  ValleyRiskTests
//
//  Created by 백현진 on 8/22/26.
//

import XCTest
@testable import ValleyRisk

@MainActor
final class ChatbotFlowTests: XCTestCase {
    func testStaticQuestionTitlesUseSelectedValleyName() {
        let valleyName = "고선계곡"

        for question in StaticChatQuestion.allCases {
            XCTAssertTrue(
                question.title(for: valleyName).contains(valleyName),
                "질문 \(question.rawValue)에 선택된 계곡명이 포함되어야 합니다."
            )
        }
    }

    func testStaticWaterDepthAnswerUsesActualDepthNotWaterLevel() {
        let answer = RiskSnapshotStaticAnswerBuilder.answer(
            for: .waterDepth,
            snapshot: makeSnapshot()
        )

        XCTAssertTrue(answer.contains("실제 수심"))
        XCTAssertTrue(answer.contains("0.85m"))
        XCTAssertTrue(answer.contains("2026-08-22T09:00:00+09:00"))
        XCTAssertFalse(answer.contains("1.8m"), "관측소 수위를 실제 수심으로 안내하면 안 됩니다.")
        XCTAssertFalse(answer.contains("2.1m"), "계곡 추정 수위를 실제 수심으로 안내하면 안 됩니다.")
    }

    func testStaticWeatherAnswerIncludesObservedValuesAndReferenceTime() {
        let answer = RiskSnapshotStaticAnswerBuilder.answer(
            for: .weather,
            snapshot: makeSnapshot()
        )

        XCTAssertTrue(answer.contains("강수형태 비"))
        XCTAssertTrue(answer.contains("1시간 강수량 3.5mm"))
        XCTAssertTrue(answer.contains("기온 22℃"))
        XCTAssertTrue(answer.contains("풍속 4m/s"))
        XCTAssertTrue(answer.contains("2026-08-22T09:10:00+09:00"))
    }

    func testStaticDepthRangeAnswerUsesProvidedRangeAndPeriod() {
        let answer = RiskSnapshotStaticAnswerBuilder.answer(
            for: .minMaxWaterDepth,
            snapshot: makeSnapshot()
        )

        XCTAssertTrue(answer.contains("0.4m부터 1.2m까지"))
        XCTAssertTrue(answer.contains("2026-08-01T00:00:00+09:00"))
        XCTAssertTrue(answer.contains("2026-08-22T09:00:00+09:00"))
        XCTAssertFalse(answer.contains("관측소 수위"))
    }

    func testStaticPredictionAnswerDistinguishesPredictionFromActualDepth() {
        let answer = RiskSnapshotStaticAnswerBuilder.answer(
            for: .waterLevelForecast,
            snapshot: makeSnapshot()
        )

        XCTAssertTrue(answer.contains("예측 수위"))
        XCTAssertTrue(answer.contains("2026-08-22T10:00:00+09:00 2.1m"))
        XCTAssertTrue(answer.contains("2026-08-22T09:30:00+09:00"))
        XCTAssertTrue(answer.contains("실제 수심과는 다른 값"))
    }

    func testStaticRiskAndActionAnswersPreserveSnapshotValues() {
        let snapshot = makeSnapshot()

        let riskAnswer = RiskSnapshotStaticAnswerBuilder.answer(
            for: .currentRisk,
            snapshot: snapshot
        )
        let actionAnswer = RiskSnapshotStaticAnswerBuilder.answer(
            for: .recommendedAction,
            snapshot: snapshot
        )

        XCTAssertTrue(riskAnswer.contains("위험등급은 주의"))
        XCTAssertTrue(riskAnswer.contains("2026-08-22T09:20:00+09:00"))
        XCTAssertTrue(actionAnswer.contains("물놀이를 중단하고 물가에서 이탈하세요."))
        XCTAssertTrue(actionAnswer.contains("임의로 완화하지 않습니다"))
    }

    func testUnavailableStaticDataDoesNotInventValues() {
        let unavailable = makeSnapshot(
            actualDepth: .init(
                availability: .unavailable,
                source: nil,
                measuredAt: nil,
                depthMeters: nil
            ),
            weather: .init(
                availability: .unavailable,
                source: "KMA",
                observedAt: nil,
                precipitationType: nil,
                oneHourRainfallMillimeters: nil,
                temperatureCelsius: nil,
                windSpeedMetersPerSecond: nil
            ),
            depthRange: .init(
                availability: .unavailable,
                source: nil,
                periodStartedAt: nil,
                periodEndedAt: nil,
                minimumDepthMeters: nil,
                maximumDepthMeters: nil
            ),
            predictions: .init(
                availability: .unavailable,
                calculatedAt: nil,
                methodVersion: nil,
                values: []
            ),
            risk: .init(
                availability: .unavailable,
                assessedAt: nil,
                grade: nil,
                reasons: [],
                recommendedActions: []
            )
        )

        for question in StaticChatQuestion.allCases {
            let answer = RiskSnapshotStaticAnswerBuilder.answer(
                for: question,
                snapshot: unavailable
            )

            XCTAssertTrue(
                answer.contains("확인할 수 없습니다"),
                "데이터가 없는 \(question.rawValue) 질문은 확인 불가로 답해야 합니다."
            )
            XCTAssertFalse(answer.contains("RISK_SNAPSHOT"))
        }
    }

    func testVisitorSuitabilityUsesAvailableMetadataWithoutDeclaringChildSafety() {
        let answer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.visitorSuitability],
            snapshot: makeSnapshot()
        )

        XCTAssertTrue(answer.contains("실제 수심은 0.85m"))
        XCTAssertTrue(answer.contains("2026-08-22T09:00:00+09:00"))
        XCTAssertTrue(answer.contains("위험등급은 주의"))
        XCTAssertTrue(answer.contains("강수량 증가"))
        XCTAssertTrue(answer.contains("물놀이를 중단하고 물가에서 이탈하세요."))
        XCTAssertTrue(answer.contains("어린이에게 적합하다고 단정할 수 없습니다"))
        XCTAssertFalse(answer.contains("RISK_SNAPSHOT"))
    }

    func testVisitorSuitabilityWithUnavailableMetadataDoesNotInventSafety() {
        let snapshot = makeSnapshot(
            actualDepth: .init(
                availability: .unavailable,
                source: nil,
                measuredAt: nil,
                depthMeters: nil
            ),
            risk: .init(
                availability: .unavailable,
                assessedAt: nil,
                grade: nil,
                reasons: [],
                recommendedActions: []
            )
        )

        let answer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.visitorSuitability, .actualDepth, .riskAssessment, .recommendedActions],
            snapshot: snapshot
        )

        XCTAssertTrue(answer.contains("실제 수심·위험등급 정보를 확인할 수 없어"))
        XCTAssertTrue(answer.contains("어린이 이용 적합성을 판단할 수 없습니다"))
        XCTAssertTrue(answer.contains("물에 들어가도 된다고 안내할 수 없습니다"))
        XCTAssertFalse(answer.contains("RISK_SNAPSHOT"))
        XCTAssertFalse(answer.contains("안전합니다"))
    }

    func testQueryAnswerBuilderPreservesUnavailableAndStaleStates() {
        let stale = makeSnapshot(
            weather: .init(
                availability: .stale,
                source: "기상청",
                observedAt: "2026-08-22T09:10:00+09:00",
                precipitationType: "비",
                oneHourRainfallMillimeters: 3.5,
                temperatureCelsius: 22,
                windSpeedMetersPerSecond: 4
            )
        )
        let staleAnswer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.temperature],
            snapshot: stale
        )
        XCTAssertTrue(staleAnswer.contains("오래된 데이터"))

        let unavailable = makeSnapshot(
            weather: .init(
                availability: .unavailable,
                source: "기상청",
                observedAt: nil,
                precipitationType: nil,
                oneHourRainfallMillimeters: nil,
                temperatureCelsius: nil,
                windSpeedMetersPerSecond: nil
            )
        )
        let unavailableAnswer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [.temperature],
            snapshot: unavailable
        )
        XCTAssertTrue(unavailableAnswer.contains("확인할 수 없습니다"))
    }

    func testQueryAnswerBuilderSeparatesDepthFromWaterLevels() {
        let answer = RiskSnapshotQueryAnswerBuilder.answer(
            for: [
                .actualDepth,
                .stationWaterLevel,
                .valleyEstimatedWaterLevel,
                .waterLevelPredictions
            ],
            snapshot: makeSnapshot()
        )

        XCTAssertTrue(answer.contains("실제 수심은 0.85m"))
        XCTAssertTrue(answer.contains("관측소 수위는 1.8m"))
        XCTAssertTrue(answer.contains("계곡 추정 수위는 2.1m"))
        XCTAssertTrue(answer.contains("예측 수위는"))
        XCTAssertTrue(answer.contains("실제 수심과 다른 값"))
    }

    func testSelectingValleyPreparesComposerWithoutStartingConversation() {
        var followUpRequestCount = 0
        let snapshot = makeSnapshot()
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            followUpAnswerProvider: { _, _, _, _ in
                followUpRequestCount += 1
                return RiskChatAnswer(
                    text: "호출되면 안 됩니다.",
                    valleyID: snapshot.valley.id,
                    snapshotID: snapshot.snapshotID,
                    intents: [.actualDepth],
                    matchSource: .gemini,
                    needsClarification: false
                )
            }
        )

        viewModel.selectValley(snapshot)

        XCTAssertEqual(followUpRequestCount, 0)
        XCTAssertEqual(viewModel.step, .conversation)
        XCTAssertEqual(viewModel.selectedSnapshot, snapshot)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertTrue(viewModel.previousIntents.isEmpty)
        XCTAssertFalse(viewModel.canSend)

        viewModel.inputText = "기온을 알려줘"
        XCTAssertTrue(viewModel.canSend)
    }

    func testDirectQuestionCanStartConversationWithoutValleySelection() async throws {
        let snapshot = makeSnapshot()
        var receivedSelectedSnapshot: RiskSnapshot?
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            followUpAnswerProvider: { _, _, selectedSnapshot, _ in
                receivedSelectedSnapshot = selectedSnapshot
                return RiskChatAnswer(
                    text: "고선계곡의 기온은 22℃입니다.",
                    valleyID: snapshot.valley.id,
                    snapshotID: snapshot.snapshotID,
                    intents: [.temperature],
                    matchSource: .local,
                    needsClarification: false
                )
            }
        )

        viewModel.inputText = "고선계곡 기온을 알려줘"
        XCTAssertTrue(viewModel.canSend)
        viewModel.sendMessage()
        try await waitForStreamingToFinish(viewModel)

        XCTAssertNil(receivedSelectedSnapshot)
        XCTAssertNil(viewModel.selectedSnapshot, "직접 시작한 대화가 계곡 캡슐을 임의로 고정하면 안 됩니다.")
        XCTAssertEqual(viewModel.step, .conversation)
        XCTAssertEqual(viewModel.messages.count, 2)
        XCTAssertNil(viewModel.messages.first(where: { $0.role == .user })?.valleyContext)
        XCTAssertEqual(viewModel.messages.last?.text, "고선계곡의 기온은 22℃입니다.")
    }

    func testQuestionUsesLatestSelectedSnapshotAndLocallyStreamsAnswer() async throws {
        let initialSnapshot = makeSnapshot(snapshotID: "snapshot-old")
        let latestSnapshot = makeSnapshot(snapshotID: "snapshot-latest")
        var receivedSnapshotID: String?
        var receivedPreviousIntents: [RiskQuestionIntent] = []
        var followUpRequestCount = 0
        let viewModel = ChatbotViewModel(
            snapshots: [initialSnapshot],
            followUpAnswerProvider: { _, _, snapshot, previousIntents in
                followUpRequestCount += 1
                receivedSnapshotID = snapshot?.snapshotID
                receivedPreviousIntents = previousIntents
                return RiskChatAnswer(
                    text: "RISK_SNAPSHOT에서 만든 답변입니다.",
                    valleyID: latestSnapshot.valley.id,
                    snapshotID: latestSnapshot.snapshotID,
                    intents: [.temperature],
                    matchSource: .local,
                    needsClarification: false
                )
            }
        )

        viewModel.selectValley(initialSnapshot)
        viewModel.updateSnapshots([latestSnapshot])
        viewModel.inputText = "조금 더 알려줘"
        viewModel.sendMessage()

        try await waitForStreamingToFinish(viewModel)

        XCTAssertEqual(followUpRequestCount, 1)
        XCTAssertEqual(receivedSnapshotID, "snapshot-latest")
        XCTAssertEqual(receivedPreviousIntents, [])
        XCTAssertEqual(
            viewModel.messages.first(where: { $0.role == .user })?.valleyContext,
            ChatbotValleyContext(id: "valley-001", name: "고선계곡")
        )
        XCTAssertEqual(viewModel.messages.last?.text, "RISK_SNAPSHOT에서 만든 답변입니다.")
        XCTAssertEqual(viewModel.messages.last?.source, .localRiskSnapshot)
        XCTAssertFalse(viewModel.messages.last?.isStreaming == true)
        XCTAssertEqual(viewModel.previousIntents, [.temperature])
    }

    func testGeminiMatchingSourceDoesNotSupplyTheAnswerText() async throws {
        let snapshot = makeSnapshot()
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            followUpAnswerProvider: { _, _, _, _ in
                RiskChatAnswer(
                    text: RiskSnapshotQueryAnswerBuilder.answer(
                        for: [.actualDepth, .temperature],
                        snapshot: snapshot
                    ),
                    valleyID: snapshot.valley.id,
                    snapshotID: snapshot.snapshotID,
                    intents: [.actualDepth, .temperature],
                    matchSource: .gemini,
                    needsClarification: false
                )
            }
        )

        viewModel.selectValley(snapshot)
        viewModel.inputText = "수심이랑 기옹 알려줘"
        viewModel.sendMessage()

        try await waitForStreamingToFinish(viewModel)

        XCTAssertEqual(viewModel.messages.last?.source, .geminiMatchedRiskSnapshot)
        XCTAssertTrue(viewModel.messages.last?.text.contains("실제 수심은 0.85m") == true)
        XCTAssertTrue(viewModel.messages.last?.text.contains("기온 22℃") == true)
    }

    func testClarificationClearsPreviousIntentContext() async throws {
        let snapshot = makeSnapshot()
        var requestCount = 0
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            followUpAnswerProvider: { _, _, _, _ in
                requestCount += 1
                if requestCount == 1 {
                    return RiskChatAnswer(
                        text: "현재 위험등급은 주의입니다.",
                        valleyID: snapshot.valley.id,
                        snapshotID: snapshot.snapshotID,
                        intents: [.riskAssessment],
                        matchSource: .local,
                        needsClarification: false
                    )
                }
                return RiskChatAnswer(
                    text: "어떤 종류의 수위인지 다시 질문해 주세요.",
                    valleyID: snapshot.valley.id,
                    snapshotID: snapshot.snapshotID,
                    intents: [],
                    matchSource: .gemini,
                    needsClarification: true
                )
            }
        )

        viewModel.selectValley(snapshot)
        viewModel.inputText = "위험등급 알려줘"
        viewModel.sendMessage()
        try await waitForStreamingToFinish(viewModel)
        XCTAssertEqual(viewModel.previousIntents, [.riskAssessment])

        viewModel.inputText = "수위 알려줘"
        viewModel.sendMessage()
        try await waitForStreamingToFinish(viewModel)

        XCTAssertTrue(viewModel.previousIntents.isEmpty)
    }

    func testFollowUpRejectsAnswerFromOutdatedSnapshot() async throws {
        let snapshot = makeSnapshot(snapshotID: "snapshot-latest")
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            followUpAnswerProvider: { _, _, _, _ in
                RiskChatAnswer(
                    text: "표시되면 안 되는 이전 답변",
                    valleyID: snapshot.valley.id,
                    snapshotID: "snapshot-old",
                    intents: [.temperature],
                    matchSource: .local,
                    needsClarification: false
                )
            }
        )

        viewModel.selectValley(snapshot)
        viewModel.inputText = "기온 알려줘"
        viewModel.sendMessage()
        try await waitForStreamingToFinish(viewModel)

        XCTAssertEqual(
            viewModel.errorMessage,
            "답변을 준비하는 동안 계곡 정보가 갱신되었습니다. 다시 질문해 주세요."
        )
        XCTAssertFalse(viewModel.messages.contains { $0.text.contains("표시되면 안 되는 이전 답변") })
    }

    func testAnswerFromAnotherValleyCannotChangeSelectedContext() async throws {
        let selected = makeSnapshot()
        let other = makeSnapshot(
            snapshotID: "other-snapshot",
            valleyID: "valley-002",
            valleyName: "문경계곡"
        )
        let viewModel = ChatbotViewModel(
            snapshots: [selected, other],
            followUpAnswerProvider: { _, _, _, _ in
                RiskChatAnswer(
                    text: "표시되면 안 되는 다른 계곡 답변",
                    valleyID: other.valley.id,
                    snapshotID: other.snapshotID,
                    intents: [.temperature],
                    matchSource: .gemini,
                    needsClarification: false
                )
            }
        )

        viewModel.selectValley(selected)
        viewModel.inputText = "기온 알려줘"
        viewModel.sendMessage()
        try await waitForStreamingToFinish(viewModel)

        XCTAssertEqual(viewModel.selectedSnapshot?.valley.id, selected.valley.id)
        XCTAssertEqual(
            viewModel.errorMessage,
            "선택한 계곡과 다른 문맥의 답변은 표시할 수 없습니다."
        )
        XCTAssertFalse(viewModel.messages.contains { $0.text.contains("다른 계곡 답변") })
    }

    func testAnswerTextIsPublishedAsIncreasingStreamingPrefixes() async throws {
        let snapshot = makeSnapshot()
        let finalText = "RISK_SNAPSHOT에서 만든 스트리밍 답변이 순서대로 나타납니다."
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            followUpAnswerProvider: { _, _, _, _ in
                RiskChatAnswer(
                    text: finalText,
                    valleyID: snapshot.valley.id,
                    snapshotID: snapshot.snapshotID,
                    intents: [.riskAssessment],
                    matchSource: .local,
                    needsClarification: false
                )
            }
        )

        viewModel.selectValley(snapshot)
        viewModel.inputText = "위험도를 알려줘"
        viewModel.sendMessage()

        var streamedLengths = Set<Int>()
        for _ in 0..<200 where viewModel.isStreaming {
            if let text = viewModel.messages.last?.text, !text.isEmpty {
                streamedLengths.insert(text.count)
                XCTAssertTrue(finalText.hasPrefix(text))
            }
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertGreaterThanOrEqual(streamedLengths.count, 2)
        XCTAssertEqual(viewModel.messages.last?.text, finalText)
        XCTAssertFalse(viewModel.isStreaming)
    }

    func testFailedFollowUpDoesNotLeaveAssistantAnswer() async throws {
        struct ProviderFailure: LocalizedError {
            var errorDescription: String? { "검증 실패" }
        }

        let snapshot = makeSnapshot()
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            followUpAnswerProvider: { _, _, _, _ in
                throw ProviderFailure()
            }
        )

        viewModel.selectValley(snapshot)
        viewModel.inputText = "후속 질문"
        viewModel.sendMessage()

        try await waitForStreamingToFinish(viewModel)

        XCTAssertEqual(viewModel.errorMessage, "검증 실패")
        XCTAssertFalse(
            viewModel.messages.contains(where: {
                $0.role == .assistant && $0.isStreaming
            })
        )
    }
}

private extension ChatbotFlowTests {
    func waitForStreamingToFinish(_ viewModel: ChatbotViewModel) async throws {
        for _ in 0..<100 where viewModel.isStreaming {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertFalse(viewModel.isStreaming, "스트림이 제한 시간 안에 끝나야 합니다.")
    }

    func makeSnapshot(
        snapshotID: String = "static-chat-snapshot",
        valleyID: String = "valley-001",
        valleyName: String = "고선계곡",
        actualDepth: RiskSnapshot.ActualWaterDepth? = nil,
        weather: RiskSnapshot.WeatherObservation? = nil,
        depthRange: RiskSnapshot.ActualWaterDepthRange? = nil,
        predictions: RiskSnapshot.WaterLevelPredictions? = nil,
        risk: RiskSnapshot.RiskAssessment? = nil
    ) -> RiskSnapshot {
        let snapshotActualDepth = actualDepth ?? .init(
            availability: .available,
            source: "현장 측정",
            measuredAt: "2026-08-22T09:00:00+09:00",
            depthMeters: 0.85
        )
        let snapshotWeather = weather ?? .init(
            availability: .available,
            source: "기상청",
            observedAt: "2026-08-22T09:10:00+09:00",
            precipitationType: "비",
            oneHourRainfallMillimeters: 3.5,
            temperatureCelsius: 22,
            windSpeedMetersPerSecond: 4
        )
        let snapshotDepthRange = depthRange ?? .init(
            availability: .available,
            source: "현장 조사",
            periodStartedAt: "2026-08-01T00:00:00+09:00",
            periodEndedAt: "2026-08-22T09:00:00+09:00",
            minimumDepthMeters: 0.4,
            maximumDepthMeters: 1.2
        )
        let snapshotPredictions = predictions ?? .init(
            availability: .available,
            calculatedAt: "2026-08-22T09:30:00+09:00",
            methodVersion: "risk-v1",
            values: [
                .init(forecastAt: "2026-08-22T10:00:00+09:00", waterLevelMeters: 2.1),
                .init(forecastAt: "2026-08-22T11:00:00+09:00", waterLevelMeters: 2.4)
            ]
        )
        let snapshotRisk = risk ?? .init(
            availability: .available,
            assessedAt: "2026-08-22T09:20:00+09:00",
            grade: "주의",
            reasons: ["강수량 증가"],
            recommendedActions: ["물놀이를 중단하고 물가에서 이탈하세요."]
        )

        return RiskSnapshot(
            snapshotID: snapshotID,
            generatedAt: "2026-08-22T09:30:00+09:00",
            valley: .init(
                id: valleyID,
                name: valleyName,
                latitude: 36.1,
                longitude: 128.1
            ),
            weatherObservation: snapshotWeather,
            water: .init(
                stationObservation: .init(
                    availability: .available,
                    source: "낙동강홍수통제소",
                    stationCode: "station-001",
                    stationName: "고선관측소",
                    observedAt: "2026-08-22T09:00:00+09:00",
                    waterLevelMeters: 1.8
                ),
                valleyEstimate: .init(
                    availability: .available,
                    calculatedAt: "2026-08-22T09:15:00+09:00",
                    referenceObservationAt: "2026-08-22T09:00:00+09:00",
                    waterLevelMeters: 2.1,
                    methodVersion: "risk-v1"
                ),
                actualDepth: snapshotActualDepth,
                actualDepthRange: snapshotDepthRange,
                predictions: snapshotPredictions
            ),
            riskAssessment: snapshotRisk
        )
    }
}
