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
        }
    }

    func testStaticFirstAnswerNeverCallsGeminiStream() {
        var streamRequestCount = 0
        let snapshot = makeSnapshot()
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            staticAnswerProvider: RiskSnapshotStaticAnswerBuilder.answer,
            streamAnswerProvider: { _, _, _ in
                streamRequestCount += 1
                return AsyncThrowingStream { continuation in
                    continuation.finish()
                }
            }
        )

        viewModel.selectValley(snapshot)
        viewModel.selectQuickQuestion(.waterDepth)

        XCTAssertEqual(streamRequestCount, 0)
        XCTAssertEqual(viewModel.step, .conversation)
        XCTAssertEqual(viewModel.messages.count, 2)
        XCTAssertEqual(viewModel.messages.last?.source, .staticRiskSnapshot)
    }

    func testFollowUpUsesLatestSnapshotAndAppendsStreamInOrder() async throws {
        let initialSnapshot = makeSnapshot(snapshotID: "snapshot-old")
        let latestSnapshot = makeSnapshot(snapshotID: "snapshot-latest")
        var receivedSnapshotID: String?
        var streamRequestCount = 0
        let viewModel = ChatbotViewModel(
            snapshots: [initialSnapshot],
            staticAnswerProvider: RiskSnapshotStaticAnswerBuilder.answer,
            streamAnswerProvider: { _, snapshot, _ in
                streamRequestCount += 1
                receivedSnapshotID = snapshot.snapshotID
                return AsyncThrowingStream { continuation in
                    continuation.yield("검증된 ")
                    continuation.yield("답변입니다.")
                    continuation.finish()
                }
            }
        )

        viewModel.selectValley(initialSnapshot)
        viewModel.selectQuickQuestion(.weather)
        viewModel.updateSnapshots([latestSnapshot])
        viewModel.inputText = "조금 더 알려줘"
        viewModel.sendFollowUp()

        try await waitForStreamingToFinish(viewModel)

        XCTAssertEqual(streamRequestCount, 1)
        XCTAssertEqual(receivedSnapshotID, "snapshot-latest")
        XCTAssertEqual(viewModel.messages.last?.text, "검증된 답변입니다.")
        XCTAssertEqual(viewModel.messages.last?.source, .geminiRiskSnapshot)
        XCTAssertFalse(viewModel.messages.last?.isStreaming == true)
    }

    func testFailedFollowUpDoesNotLeavePartialAssistantAnswer() async throws {
        struct StreamFailure: LocalizedError {
            var errorDescription: String? { "검증 실패" }
        }

        let snapshot = makeSnapshot()
        let viewModel = ChatbotViewModel(
            snapshots: [snapshot],
            staticAnswerProvider: RiskSnapshotStaticAnswerBuilder.answer,
            streamAnswerProvider: { _, _, _ in
                AsyncThrowingStream { continuation in
                    continuation.yield("표시하면 안 되는 일부")
                    continuation.finish(throwing: StreamFailure())
                }
            }
        )

        viewModel.selectValley(snapshot)
        viewModel.selectQuickQuestion(.currentRisk)
        viewModel.inputText = "후속 질문"
        viewModel.sendFollowUp()

        try await waitForStreamingToFinish(viewModel)

        XCTAssertEqual(viewModel.errorMessage, "검증 실패")
        XCTAssertFalse(
            viewModel.messages.contains(where: {
                $0.role == .assistant && $0.text.contains("표시하면 안 되는 일부")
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
                id: "valley-001",
                name: "고선계곡",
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
