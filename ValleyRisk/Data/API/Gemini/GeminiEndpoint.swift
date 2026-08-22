//
//  GeminiEndpoint.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// Gemini Interactions API 엔드포인트입니다.
///
/// 현재 구현은 개발 검증을 위한 직접 호출입니다. 배포 앱에서는 API 키 보호를 위해
/// 서버가 이 요청을 대신 수행하도록 전환해야 합니다.
nonisolated struct GeminiEndpoint: Requestable {
    static let model = "gemini-3.6-flash"

    let baseURL = "https://generativelanguage.googleapis.com"
    let path: String
    let httpMethod: HTTPMethod = .post
    let queryParameters: Encodable?
    let bodyParameters: Encodable?
    let headers: [String: String]

    private static let interactionPath = "/v1/interactions"

    private init(
        path: String,
        queryParameters: Encodable?,
        bodyParameters: Encodable?,
        headers: [String: String]
    ) {
        self.path = path
        self.queryParameters = queryParameters
        self.bodyParameters = bodyParameters
        self.headers = headers
    }

    /// 수치가 아닌 질문 분류 전용 Interactions API 요청입니다.
    static func interaction(
        body: GeminiRiskQuestionMatchRequestDTO,
        apiKey: String? = AppConfiguration.geminiAPIKey
    ) throws -> GeminiEndpoint {
        guard
            let apiKey,
            !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            throw NetworkError.invalidAPIKey
        }

        return GeminiEndpoint(
            path: interactionPath,
            queryParameters: nil,
            bodyParameters: body,
            headers: ["x-goog-api-key": apiKey]
        )
    }

}
