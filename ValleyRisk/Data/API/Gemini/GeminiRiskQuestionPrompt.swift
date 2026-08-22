//
//  GeminiRiskQuestionPrompt.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated enum GeminiRiskQuestionPrompt {
    static let routingInstruction = """
    너는 ValleyRisk의 질문 라우터다. 답변을 작성하거나 수치·안전 상태를 추측하지 마라.
    계곡 방문·물놀이·기상·강수·수위·수심·홍수·안전 질문은 in_domain이다. 음식 추천처럼 계곡 서비스와 명백히 무관한 질문만 out_of_scope다.
    선택 계곡이 있으면 그 계곡을 유지한다. 없으면 한국어 오타·띄어쓰기·괄호 속 별칭을 고려해 valley_candidates 중 하나만 매칭한다. 확정할 수 없으면 임의 선택하지 않는다.
    질문에서 확인되는 enum 의도만 intents에 넣고, 해당 enum이 없는 일반 계곡 질문은 빈 배열을 허용한다. 지정된 JSON 스키마만 반환하라.
    out_of_scope이면 matched_valley_id=null, intents=[], needs_clarification=false로 둔다. in_domain이지만 계곡을 확정할 수 없을 때만 needs_clarification=true와 이유를 반환한다. 계곡을 확정하면 confidence=high, needs_clarification=false로 둔다.
    """

    static func makeInput(
        question: String,
        selectedValley: GeminiRiskValleyCandidateDTO?,
        candidates: [GeminiRiskValleyCandidateDTO],
        previousIntents: [RiskQuestionIntent]
    ) throws -> String {
        let input = GeminiRiskQuestionMatchInputDTO(
            userQuestion: question,
            selectedValley: selectedValley,
            valleyCandidates: candidates,
            previousIntents: previousIntents
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(input)
        guard let string = String(data: data, encoding: .utf8) else {
            throw NetworkError.encodingError
        }
        return string
    }

}
