# n8n 배포 가이드 — 지출 확인 위젯 백엔드

`expense-widget-workflow.json`을 라이브 n8n(Railway)에 올리는 절차.
**주의**: 이 세션(device_bash)은 Railway(`n8n-production-66d8.up.railway.app`)로 나가는 네트워크 경로가 없다
(테스트 결과: `Tunnel connection failed: 403`, CODEF 때와 동일한 제약). 그래서 아래 단계는
전부 본인 PC(브라우저 / PowerShell)에서 직접 진행해야 한다.

## 1. CODEF Basic Auth Credential 만들기 (최초 1회)

1. n8n 웹 UI(`https://n8n-production-66d8.up.railway.app`) 접속
2. **Credentials → Add Credential → Basic Auth**
3. Username = CODEF `client_id`(데모/상품 여부에 맞는 것), Password = CODEF `client_secret`
4. 이름은 아무거나 상관없음 (예: `CODEF Basic Auth`) — import 후 5번 단계에서 직접 연결하므로 이름은 안 맞아도 됨

## 2. 워크플로우 Import

1. n8n UI → **Workflows → Import from File**
2. `expense-widget-workflow.json` 선택해서 import

## 3. "CODEF 토큰 발급" 노드에 Credential 연결

- import 직후에는 이 노드의 Credential이 비어 있거나 깨져 보임 (내 쪽에서 실제 credential ID를 알 수 없어서 채우지 못했음)
- 노드를 열어서 **Credential for Basic Auth** 드롭다운에서 1번에서 만든 credential을 선택

## 4. "설정값" 노드 채우기 (스케줄 브랜치, CODEF 계정 정보)

`.env`에 이미 저장돼 있는 값을 그대로 옮기면 됨:

| 노드 필드 | 값 | 어디서 가져오나 |
|---|---|---|
| `connectedId` | 현대카드 connectedId | `.env`의 `CONNECTED_ID_0302` |
| `organization` | `0302` | (고정값, 이미 채워져 있음) |
| `loginCardNo` | 카드번호 16자리 | 본인이 알고 있는 카드번호 |
| `cardPasswordEnc` | RSA 암호화된 카드 비밀번호 | `.env`의 `CARD_PASSWORD_ENC_0302` |
| `codefDomain` | `https://development.codef.io` | 지금까지 써온 데모 도메인 (그대로 두면 됨) |
| `budget` | 이번 달 예산(원) | 원하는 숫자로, 0이면 예산 기능 꺼짐 |

## 5. "설정값 (웹훅)" 노드 채우기 (웹훅 브랜치, 대시보드 인증용)

- `apiToken` — 웹 대시보드가 `/expense-summary` 호출할 때 쓸 Bearer 토큰. 아무 임의의 긴 문자열이나 직접 정해서 넣으면 됨
  (예: 비밀번호 생성기로 만든 32자리 랜덤 문자열). CODEF와는 무관한, 순전히 내 워크플로우 보호용 토큰.

## 6. 워크플로우 활성화(Active 토글)

- 우측 상단 **Active** 스위치 On
- 활성화하는 순간 "스케줄 (매시간)"이 매시 정각에 자동 실행 시작, 웹훅 두 개(GET/OPTIONS)도 라이브 URL 발급됨

## 7. 첫 실행 확인

- 활성화 후 다음 정각까지 기다리거나, 워크플로우 화면에서 **Execute workflow**로 스케줄 브랜치를 한 번 수동 실행
- "캐시에 저장" 노드 출력이 `ok: true`면 성공. `ok: false`면 `error.code`/`error.message`를 확인
  (지금까지 겪은 CF-04009/CF-12401 계열이면 이미 익숙한 것들)

## 8. 웹훅으로 확인 (PowerShell에서, 본인 PC)

```powershell
curl.exe -H "Authorization: Bearer <5번에서 정한 토큰>" `
  https://n8n-production-66d8.up.railway.app/webhook/expense-summary
```

- 200 + JSON 요약이 오면 끝. 토큰 없이 호출하면 401이 와야 정상.
- Import 직후 처음 이 URL을 부르면, n8n이 워크플로우가 **활성화된 상태**여야만 프로덕션 웹훅(`/webhook/...`)이 응답한다.
  (비활성 상태에서는 `/webhook-test/...` 테스트 URL만 동작 — 6번에서 Active를 켜야 하는 이유)

## 참고 — 이 워크플로우가 하는 일

- **스케줄 (매시간)**: 정각마다 CODEF에서 토큰 발급 → 이번 달 현대카드 승인내역 조회 → 취소/거절 제외, 부분취소 차감,
  가맹점 키워드로 카테고리 분류, 일별/카테고리별 합계 계산 → 워크플로우 static data(`$getWorkflowStaticData`)에 캐시
- **웹훅 GET `/expense-summary`**: Bearer 토큰 확인 후 캐시된 요약을 즉시 반환 (CODEF를 그 자리에서 부르지 않음 — 느려서)
- **웹훅 OPTIONS `/expense-summary`**: 브라우저 CORS preflight 응답용
- 조회가 실패해도 기존 캐시를 덮어쓰지 않음 (대시보드가 갑자기 0원으로 보이는 것 방지, `stale`/`hasSourceError` 플래그로 표시)
- 기존 Cloudflare Worker(`worker/src/*.js`)와 동일한 계산 로직을 n8n 네이티브 노드(Schedule Trigger, HTTP Request, IF, Webhook,
  Respond to Webhook) + 각 단계별 소형 Code 노드 조합으로 새로 구성한 것. Worker 코드를 그대로 옮긴 게 아님.
- 원본 로직(정규화/집계/카테고리 규칙)은 `worker/src/normalize.js`, `aggregate.js`, `categories.js` 기준으로 새로 작성 —
  코드 자체는 로컬에서 실제 CODEF 유사 데이터로 시뮬레이션 검증 완료 (취소/부분취소 처리, 카테고리 분류, 합계 계산 정상 확인).

## 아직 안 한 것 / 다음 단계

- 웹 대시보드(preflight.html을 이 웹훅에 연결하는 버전)는 아직 안 만듦 — 이 배포가 확인되면 다음 단계로 진행
- KB카드/국민은행 계정 추가는 명시적으로 보류 중 (현대카드만 우선)
- 네이티브 앱 여부는 미정 (웹서비스 먼저)
