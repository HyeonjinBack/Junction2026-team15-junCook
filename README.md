# ValleyRisk

> **계곡 돌발홍수 위험을 실시간으로 계산해 보여주는 iOS 안전 대시보드**
> Junction 2026 · Team 15 **junCook**

여름철 계곡 물놀이 사고의 상당수는 상류 강우로 인한 **돌발홍수(Flash Flood)** 에서 발생합니다.
ValleyRisk는 공공 수문·기상 데이터를 실시간으로 수집해 계곡별 위험지수(DHRI)를 계산하고,
"지금 이 계곡에 들어가도 되는지"를 한눈에 보여줍니다.

---

## 주요 기능

| 기능 | 설명 |
| --- | --- |
| **위험 대시보드** | 경상북도 계곡별 위험 등급 카드 캐러셀, 수위 게이지, 강우·수위 트렌드 요약 |
| **계곡 검색** | 지역 필터·검색으로 계곡 탐색, 상세 화면에서 기상·수문·참고 수심 확인 |
| **홍수예보 반영** | 홍수통제소 예보 발령 시 위험도 계산을 건너뛰고 즉시 **매우 위험** 처리 |
| **구조시설 안내** | 계곡 인근 구조·안전시설 위치 제공 |
| **Gemini 챗봇** | 선택한 계곡의 실시간 데이터 원문을 Gemini에 전달해 자연어로 안전 질의응답 |

## 위험지수 (DHRI)

계곡 돌발홍수 위험지수 **DHRI**(Danger of Hazardous Rainfall Index)는 세 가지 항의 가중합으로 계산합니다.

```text
DHRI = 0.40 · min(1, R / 20)        # 60분 누적 강우 (mm)
     + 0.40 · min(1, W / ALMWL)     # 수위 / 경보수위
     + 0.20 · min(1, S / 0.05)      # 상류 종단경사 (결측 시 계곡 상수 0.8 폴백)
```

- **강우항**: 계곡 최근접(풀버전은 상류) 우량관측소의 60분 누적 강우
- **수위항**: 최근접 수위관측소의 현재 수위를 경보수위(ALMWL) 대비 정규화
- **경사항**: 하류 관측소보다 영점표고(GDT)가 높은 최근접 관측소로 종단경사 산출

| DHRI | 등급 | 화면 표기 |
| --- | --- | --- |
| < 0.25 | 안전 | 양호 |
| < 0.50 | 주의 | 보통 |
| < 0.75 | 위험 | 위험 |
| ≥ 0.75 · 홍수예보 발령 | 매우 위험 | 위험 |

> 등급 표기는 예보성 어휘를 배제해 기상법 제17조(예보 독점)에 저촉되지 않도록 했습니다.

## 데이터 소스

| 출처 | 용도 |
| --- | --- |
| 한국관광공사 TourAPI | 경상북도 계곡 목록·주소·이미지 |
| 행정안전부 물놀이관리지역 | 물놀이 구역 참고 수심 |
| 기상청 단기예보 · API Hub | 계곡별 실황·예보 (격자 변환 포함) |
| 한강홍수통제소 수문 API | 수위·우량 관측소 실시간 자료, 홍수예보 발령 현황 |
| Google Gemini Interactions API | 계곡 데이터 원문 기반 챗봇 |

서로 독립인 API 조회는 `async let`으로 동시에 던져 로딩 시간을 가장 느린 하나로 줄이고,
관측소 제원처럼 공유되는 자료는 캐시를 먼저 채워 중복 호출을 막습니다.

## 아키텍처

SwiftUI + MVVM, 외부 의존성 없이 순수 Swift로 구성했습니다. (Swift 6 Concurrency 대응)

```text
ValleyRisk
├── App/            앱 진입점
├── Core/           디자인 시스템, 네트워크 클라이언트, 위치, 이미지 캐시, 유틸
├── Data/
│   ├── API/        TourAPI · KMA · Hydrology · WaterPlay · Gemini 엔드포인트/DTO
│   └── DB/         AppStorage 키
├── Domain/         RiskSnapshot (계산 계층이 확정한 계곡 안전 정보)
└── Features/
    ├── Main/       탭·스플래시, 요약 수집 파이프라인 (ContentViewModel)
    ├── Dashboard/  위험 카드·게이지·트렌드, DHRI 계산기, 스냅샷 저장소
    ├── Search/     계곡 검색·필터·상세
    └── Chatbot/    Gemini 챗봇
```

핵심 데이터 흐름:

```text
공공 API 병렬 수집 → RiskSnapshot 확정 → Dashboard 표시 모델 매핑
                                      └→ Chatbot (계곡별 출력 원문을 Gemini에 그대로 전달)
```

대시보드와 챗봇이 **같은 `RiskSnapshot`을 공유**하므로 화면과 챗봇 답변의 데이터가 어긋나지 않습니다.

## 시작하기

### 요구 사항

- Xcode 26+ / iOS 26.2+

### 설정

1. 저장소를 클론합니다.

   ```bash
   git clone https://github.com/HyeonjinBack/Junction2026-team15-junCook.git
   ```

2. API 키를 설정합니다. (`Config/Secrets.xcconfig`는 Git에서 제외됩니다)

   ```bash
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   ```

   ```text
   TOUR_API_SERVICE_KEY     = 한국관광공사 TourAPI 서비스키 (디코딩된 값)
   KMA_FORECAST_SERVICE_KEY = 기상청 단기예보 서비스키
   KMA_API_HUB_AUTH_KEY     = 기상청 API Hub 인증키
   HYDROLOGY_SERVICE_KEY    = 한강홍수통제소 수문 API 키
   GEMINI_API_KEY           = Google Gemini API 키
   ```

3. `ValleyRisk.xcodeproj`를 열고 빌드합니다.

### 테스트

DHRI 계산, DTO 디코딩, 매퍼, 캐시 등 핵심 로직은 실측 픽스처 기반 단위 테스트로 고정되어 있습니다.

```bash
xcodebuild test -project ValleyRisk.xcodeproj -scheme ValleyRisk \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Git Convention

### Branch

- `main`: 항상 배포 가능한 상태를 유지합니다.
- 작업은 `main`에서 만든 개인 브랜치(`<type>/<short-description>`)에서 진행하고, `main` 대상 PR로 병합합니다.

```text
feat/valley-list
fix/tour-api-decoding
refactor/network-client
```

### Commit Message

커밋 메시지는 `<type>: <subject>` 형식의 간결한 한글로 작성합니다.

| Type | 용도 |
| --- | --- |
| `feat` | 새로운 기능 추가 |
| `fix` | 버그 수정 |
| `refactor` | 동작 변경 없는 코드 구조 개선 |
| `test` | 테스트 추가 또는 수정 |
| `docs` | 문서 추가 또는 수정 |
| `build` | 빌드 설정, 의존성, 프로젝트 구성 변경 |
| `chore` | 코드 동작과 무관한 파일 정리 및 유지보수 |

- 제목 끝에 마침표를 붙이지 않고, 한 커밋에는 하나의 논리적 변경만 담습니다.
- API 키 등 인증정보는 커밋하지 않습니다. 로컬 인증정보는 `Config/Secrets.xcconfig`에서 관리합니다.

## Team junCook

Junction 2026 · Team 15

| [백현진](https://github.com/HyeonjinBack) | [김지원](https://github.com/G1G1E) | [조원경](https://github.com/Chowonkyeong) | [하진엽](https://github.com/JinyubHa) |
| --- | --- | --- | --- |
| iOS | iOS | 디자인 | 디자인 |
