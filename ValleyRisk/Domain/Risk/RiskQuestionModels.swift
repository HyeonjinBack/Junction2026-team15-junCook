//
//  RiskQuestionModels.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/23/26.
//

import Foundation

/// Gemini 질문 라우팅과 후속 질문 문맥에서 사용하는 도메인 의도입니다.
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

/// Gemini가 확정한 계곡과 질문 의도를 나타냅니다.
nonisolated struct RiskQuestionMatch: Equatable, Sendable {
    let valleyID: String
    let intents: [RiskQuestionIntent]
    let confidence: Double
}
