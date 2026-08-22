# ValleyRisk

## Gemini 로컬 설정

챗봇은 `gemini-3.6-flash`와 Interactions API를 사용합니다. 사용자 질문만 보내지 않고,
선택한 계곡의 최신 `RiskSnapshot`을 구조화된 JSON으로 함께 전달합니다. 시스템 지침은
기상·수위·실제 수심·예측 수위·위험 평가를 서로 구분하고, 누락되거나 오래된 값을
추측하지 않도록 제한합니다. 질문의 계곡과 의도는 키워드 규칙으로 판정하지 않고
Gemini의 구조화된 라우팅 응답으로 확정하며, 확정할 수 없으면 계곡 선택을 요청합니다.

Git에서 제외된 `Config/Secrets.xcconfig`에 아래 값을 추가한 뒤 빌드합니다.

```text
GEMINI_API_KEY = 발급받은_API_KEY
```

현재 직접 호출 구조는 개발 검증용입니다. 배포 버전에서는 앱 번들에서 키를 추출할 수
있으므로, 백엔드 프록시에서 Gemini API를 호출하는 구조로 전환해야 합니다.

## Git Convention

### Branch

- `main`: 배포 가능한 안정 버전을 유지합니다.
- `develop`: 기능 개발 결과를 통합합니다.
- 작업 브랜치는 `develop`에서 생성하고 `<type>/<short-description>` 형식을 사용합니다.

```text
feat/valley-list
fix/tour-api-decoding
refactor/network-client
```

작업 완료 후 작업 브랜치를 `develop`에 병합하고, 배포 준비가 끝난 변경만 `main`에 반영합니다.

### Commit Message

커밋 메시지는 `<type>: <subject>` 형식을 사용합니다.

```text
feat: 계곡 목록 조회 구현
fix: 인코딩 서비스키 처리
test: TourAPI 엔드포인트 테스트 추가
```

| Type | 용도 |
| --- | --- |
| `feat` | 새로운 기능 추가 |
| `fix` | 버그 수정 |
| `refactor` | 동작 변경 없는 코드 구조 개선 |
| `test` | 테스트 추가 또는 수정 |
| `docs` | 문서 추가 또는 수정 |
| `build` | 빌드 설정, 의존성, 프로젝트 구성 변경 |
| `chore` | 코드 동작과 무관한 파일 정리 및 유지보수 |

커밋 작성 시 다음 원칙을 지킵니다.

- 제목은 변경 내용을 알 수 있도록 간결한 한글로 작성합니다.
- 제목 끝에 마침표를 붙이지 않습니다.
- 한 커밋에는 하나의 논리적인 변경만 포함합니다.
- API 키와 같은 인증정보는 커밋하지 않습니다.
- 로컬 인증정보는 `Config/Secrets.xcconfig`에서 관리합니다.

### Workflow

```text
develop에서 작업 브랜치 생성
→ 기능 구현 및 테스트
→ 컨벤션에 맞춰 커밋
→ develop 대상 Pull Request
→ 리뷰 및 테스트 통과 후 병합
→ 배포 시 main에 반영
```
