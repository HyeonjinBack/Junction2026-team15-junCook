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
    selected_valley가 있으면 그 계곡이 현재 대화에 고정된 대상이다. 사용자가 valley_candidates의 다른 계곡을 명시하면 그 계곡 ID를 matched_valley_id에 넣되 needs_clarification=true로 두고 계곡을 다시 선택해야 한다는 이유를 반환한다. 후보와 정확히 연결되지 않더라도 선택 계곡이 아닌 별도의 계곡 이름을 질문한 것이 분명하면 matched_valley_id=null, needs_clarification=true로 둔다. 그렇지 않으면 선택 계곡을 유지한다.
    selected_valley가 없으면 한국어 오타·띄어쓰기·괄호 속 별칭을 고려해 valley_candidates 중 하나만 매칭한다. 확정할 수 없으면 임의 선택하지 않는다.
    질문에서 확인되는 enum 의도만 intents에 넣는다. `그거`, `그 정보`, `방금 내용`처럼 이전 질문을 가리키면 previous_intents를 사용하고, 해당 enum이 없는 일반 계곡 질문은 빈 배열을 허용한다. 지정된 JSON 스키마만 반환하라.
    out_of_scope이면 matched_valley_id=null, intents=[], needs_clarification=false, clarification_reason=null로 둔다. in_domain이지만 계곡을 확정할 수 없을 때만 needs_clarification=true와 이유를 반환한다. 계곡을 확정하면 confidence=high, needs_clarification=false, clarification_reason=null로 둔다.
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
