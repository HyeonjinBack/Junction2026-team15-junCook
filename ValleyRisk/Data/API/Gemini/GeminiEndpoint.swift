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
    private static let streamingPath = "/v1beta/interactions"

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

    static func interaction(
        body: GeminiInteractionRequestDTO,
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

    /// SSE 스트리밍 요청입니다. 최신 Interactions API의 SSE 응답을 명시적으로
    /// 선택하기 위해 `?alt=sse`를 사용합니다.
    static func streamingInteraction(
        body: GeminiInteractionRequestDTO,
        apiKey: String? = AppConfiguration.geminiAPIKey
    ) throws -> GeminiEndpoint {
        guard
            let apiKey,
            !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            throw NetworkError.invalidAPIKey
        }

        return GeminiEndpoint(
            path: streamingPath,
            queryParameters: GeminiSSEQuery.altSSE,
            bodyParameters: body,
            headers: ["x-goog-api-key": apiKey]
        )
    }
}

nonisolated struct GeminiSSEQuery: Encodable {
    let alt: String

    static let altSSE = GeminiSSEQuery(alt: "sse")
}
