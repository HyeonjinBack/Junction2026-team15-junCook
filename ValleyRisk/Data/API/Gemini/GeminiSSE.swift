//
//  GeminiSSE.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

/// Interactions API의 한 개 SSE 이벤트입니다.
nonisolated struct GeminiSSEEvent: Equatable, Sendable {
    let name: String
    let data: String
}

nonisolated enum GeminiSSEParser {
    /// URLSession AsyncBytes의 SSE 라인을 이벤트 단위로 묶습니다.
    static func stream(
        from bytes: URLSession.AsyncBytes
    ) -> AsyncThrowingStream<GeminiSSEEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                var eventName = "message"
                var dataLines: [String] = []

                do {
                    for try await line in bytes.lines {
                        if line.isEmpty {
                            emitEvent(
                                name: eventName,
                                dataLines: dataLines,
                                to: continuation
                            )
                            eventName = "message"
                            dataLines.removeAll(keepingCapacity: true)
                            continue
                        }

                        if line.hasPrefix(":") {
                            continue
                        }
                        if line.hasPrefix("event:") {
                            eventName = String(line.dropFirst("event:".count))
                                .trimmingCharacters(in: .whitespaces)
                        } else if line.hasPrefix("data:") {
                            dataLines.append(
                                String(line.dropFirst("data:".count))
                                    .trimmingCharacters(in: .whitespaces)
                            )
                        }
                    }

                    emitEvent(
                        name: eventName,
                        dataLines: dataLines,
                        to: continuation
                    )
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func emitEvent(
        name: String,
        dataLines: [String],
        to continuation: AsyncThrowingStream<GeminiSSEEvent, Error>.Continuation
    ) {
        guard !dataLines.isEmpty else { return }
        continuation.yield(
            GeminiSSEEvent(
                name: name,
                data: dataLines.joined(separator: "\n")
            )
        )
    }
}

nonisolated struct GeminiSSEDeltaEvent: Decodable, Sendable {
    let delta: Delta

    struct Delta: Decodable, Sendable {
        let type: String
        let text: String?
    }
}

nonisolated struct GeminiSSEInteractionEvent: Decodable, Sendable {
    let interaction: Interaction

    struct Interaction: Decodable, Sendable {
        let id: String?
        let status: String?
    }
}

nonisolated struct GeminiSSEErrorEvent: Decodable, Sendable {
    let error: ErrorBody

    struct ErrorBody: Decodable, Sendable {
        let code: String?
        let message: String?
    }
}
