# 지출 위젯 셋업 가이드

개발이 처음이어도 따라 할 수 있게 썼습니다. 순서대로만 하세요.
**터미널**은 맥에서 `Command + Space` → "터미널" 입력 → Enter 로 엽니다.

전체 소요 시간은 처음이면 2~3시간, 그중 대부분이 Xcode 설치 대기 시간입니다.

---

## 이 시스템이 어떻게 생겼는지 먼저

```
 ┌─────────────────┐   매시간 자동    ┌──────────────────┐
 │  CODEF (쿠콘)   │ ◄─────────────── │ Cloudflare Worker │
 │  카드사·은행 조회 │ ──────────────► │  = 내 작은 서버     │
 └─────────────────┘   승인/출금 내역  └──────────────────┘
                                              │
                                     완성된 요약 JSON (빠름)
                                              ▼
                                      ┌──────────────────┐
                                      │  아이폰 앱 + 위젯   │
                                      └──────────────────┘
```

**왜 서버를 중간에 두나요?** CODEF는 카드사 홈페이지에 대신 로그인해서 긁어오는
방식이라 응답에 10~30초가 걸립니다. 위젯은 그렇게 오래 기다릴 수 없습니다.
그래서 느린 일은 서버가 매시간 미리 해두고, 위젯은 완성된 결과만 0.2초 만에 받아갑니다.
덤으로 카드사 로그인 정보가 폰에 저장되지 않습니다.

---

## 먼저 웹에서 구경만 해보기 (선택)

설치를 시작하기 전에 위젯이 어떻게 생겼는지 보고 싶다면:

**→ [위젯 프리플라이트](https://claude.ai/code/artifact/5234f704-2bdd-4c21-891c-cb235bfcb143)**

아이폰 실제 크기로 위젯 세 종류를 보여주고, 예산 초과·연동 실패 같은 상황도
전환해 볼 수 있습니다. 4단계(서버 배포)를 마친 뒤에 다시 열어서 주소와 토큰을
넣으면 **진짜 내 지출**이 뜹니다. 그때가 이 페이지의 진짜 쓸모입니다 —
Xcode를 만지기 전에 서버가 제대로 도는지 확인할 수 있으니까요.

아이폰 사파리로 열고 공유 → 홈 화면에 추가 하면 앱처럼 아이콘으로도 열립니다.

---

## 준비물 체크

- [ ] 맥북 (있다고 하셨죠)
- [ ] 아이폰과 맥을 연결할 케이블
- [ ] Apple ID (무료로 충분합니다. 자세한 건 6단계 참고)
- [ ] CODEF 계정 — 2단계에서 만듭니다. **유료입니다** (조회 건당 과금)
- [ ] Cloudflare 계정 — 무료 요금제로 충분합니다

---

## 1단계. 맥에 개발 도구 설치

### 1-1. Node.js 설치

[nodejs.org](https://nodejs.org) 에서 **LTS** 버전을 받아 설치하세요.
설치가 끝나면 터미널에서 확인합니다.

```bash
node --version
```

`v20.x.x` 처럼 버전이 나오면 성공입니다. `command not found` 가 나오면
터미널을 껐다 켜고 다시 해보세요.

### 1-2. Xcode 설치

App Store에서 **Xcode**를 검색해 설치합니다.
용량이 10GB 넘어서 30분~2시간 걸립니다. **지금 시작해두고 다음 단계를 진행하세요.**

설치가 끝나면 Xcode를 한 번 실행해서 추가 구성요소 설치까지 마쳐 둡니다.

---

## 2단계. CODEF 가입하고 키 받기

1. [codef.io](https://codef.io) 에서 회원가입합니다.
2. 로그인 후 **마이페이지 → 키 관리** 로 갑니다.
3. 여기서 세 가지를 복사해 둡니다.
   - **클라이언트 아이디** (Client ID)
   - **클라이언트 시크릿** (Client Secret)
   - **퍼블릭 키** (Public Key) — 아주 긴 문자열입니다
4. **데모 서비스**와 **정식 서비스**의 키가 각각 따로 있습니다.
   처음에는 **데모**로 시작해서 동작을 확인한 뒤 정식으로 넘어가는 걸 권합니다.

### 기관코드 찾아두기

내가 쓰는 카드사의 4자리 코드가 필요합니다.
[developer.codef.io](https://developer.codef.io) → **공통 가이드 → 기관코드**
에서 카드사 이름 옆의 숫자를 메모해 두세요.

> 💡 코드가 틀리면 3단계에서 바로 오류가 나므로, 확실하지 않아도 일단 진행하고
> 오류가 나면 다시 확인하면 됩니다.

---

## 3단계. 커넥티드아이디 발급 + 내역 확인

`connectedId`는 "이 카드사 계정으로 내 내역을 긁어와도 된다"고 CODEF에 등록해 둔
증표입니다. 한 번 받아두면 계속 씁니다. **카드사 비밀번호를 다루는 건 이 단계뿐입니다.**

터미널에서:

```bash
cd ~/Downloads/expense-widget/setup
cp .env.example .env
open -e .env
```

열린 텍스트편집기에 2단계에서 복사한 값을 채웁니다.

```
CODEF_ENV=demo
CODEF_CLIENT_ID=여기에_클라이언트_아이디
CODEF_CLIENT_SECRET=여기에_클라이언트_시크릿
CODEF_PUBLIC_KEY=여기에_퍼블릭키_한줄로
```

> 퍼블릭 키는 줄바꿈 없이 **한 줄로** 붙여넣으세요.
> `-----BEGIN PUBLIC KEY-----` 같은 머리말은 빼고 가운데 문자열만 넣습니다.

저장하고 (`Command + S`) 닫은 뒤:

```bash
node 1-create-connected-id.mjs
```

물어보는 대로 기관코드, 카드사 홈페이지 아이디, 비밀번호를 입력합니다.
비밀번호는 RSA로 암호화되어 CODEF로만 전송되고, 파일에 저장되지 않습니다.

`✅ 발급 완료!` 가 나오면 성공입니다. `connectedId`가 `.env`에 자동 저장됩니다.

### 진짜 내역이 오는지 확인

```bash
node 2-test-fetch.mjs
```

이번 달 1일부터 오늘까지의 내역과, 위젯에 표시될 요약이 출력됩니다.

**여기서 반드시 확인하세요.** 금액과 가맹점이 실제와 맞나요?
카테고리 분류가 이상하면 `worker/src/categories.js` 의 키워드를 고치면 됩니다.

<details>
<summary>❗ "원본은 있는데 정규화가 0건입니다" 라고 나오면</summary>

카드사마다 응답 필드 이름이 달라서 생기는 문제입니다. 다음을 실행하세요.

```bash
node 2-test-fetch.mjs --raw
```

실제 필드 이름 목록이 출력됩니다. 그 이름을 `worker/src/normalize.js` 위쪽의
`CARD_DATE`, `CARD_AMOUNT` 같은 배열에 한 줄 추가하면 됩니다.
출력 결과를 저에게 그대로 보내주셔도 제가 맞춰 드립니다.
</details>

### 카드가 여러 장이면

`1-create-connected-id.mjs` 를 카드사마다 반복 실행하세요.
발급받은 `connectedId`를 따로 메모해 두면 4단계에서 전부 합칠 수 있습니다.

---

## 4단계. 서버 배포 (Cloudflare Worker)

무료 요금제로 충분합니다. 카드 등록도 필요 없습니다.

### 4-1. Cloudflare 로그인

```bash
cd ../worker
npm install
npx wrangler login
```

브라우저가 열리면 Cloudflare에 로그인하고 **Allow**를 누릅니다.

### 4-2. 데이터 저장소(KV) 만들기

```bash
npx wrangler kv namespace create EXPENSE_KV
```

출력에 이런 줄이 나옵니다.

```
id = "a1b2c3d4e5f6..."
```

이 `id` 값을 복사해서 `wrangler.toml` 의 해당 자리에 붙여넣습니다.

```bash
open -e wrangler.toml
```

```toml
[[kv_namespaces]]
binding = "EXPENSE_KV"
id = "a1b2c3d4e5f6..."   ← 여기
```

월 예산을 쓰고 싶으면 같은 파일에서 `BUDGET = "1800000"` 처럼 고치세요. (0이면 예산 표시 안 함)

### 4-3. 비밀값 넣기

```bash
cd ../setup
node 3-make-secrets.mjs
```

조회할 카드/계좌를 하나씩 등록하면, 마지막에 **실행할 명령 4개**를 알려줍니다.
그대로 복사해서 실행하세요. `API_TOKEN` 값은 6단계에서 또 쓰니 메모장에 복사해 두세요.

### 4-4. 배포

```bash
cd ../worker
npx wrangler deploy
```

```
Published expense-widget
  https://expense-widget.내계정.workers.dev
```

이 주소를 메모해 두세요. **이것과 API_TOKEN 두 개가 6단계에 필요합니다.**

### 4-5. 잘 돌아가는지 확인

```bash
curl -H "Authorization: Bearer 아까_그_API_TOKEN" \
  https://expense-widget.내계정.workers.dev/refresh
```

JSON 덩어리에 `"total": 1234500` 같은 게 보이면 서버 완성입니다.
이제부터 매시간 정각에 자동으로 갱신됩니다.

---

## 5단계. Xcode 프로젝트 만들기

Xcode 설치가 끝났다면 이제 앱을 만듭니다. **클릭 순서를 그대로 따라오세요.**

### 5-1. 새 프로젝트

1. Xcode 실행 → **Create New Project**
2. **iOS** 탭 → **App** 선택 → Next
3. 이렇게 채웁니다.
   - Product Name: `ExpenseWidget`
   - Team: 본인 Apple ID (없으면 **Add an Account**로 로그인)
   - Organization Identifier: `com.본인영문이름` (예: `com.ilseopkim`)
   - Interface: **SwiftUI**
   - Language: **Swift**
   - Storage: **None**
4. Next → 저장 위치는 아무 데나 (예: 서류 폴더) → Create

### 5-2. 위젯 타깃 추가

1. 상단 메뉴 **File → New → Target...**
2. **iOS** 탭 → **Widget Extension** 선택 → Next
3. Product Name: `ExpenseWidgetExtension`
4. **"Include Live Activity" 체크 해제**, **"Include Configuration App Intent" 체크 해제**
5. Finish → **"Activate" 를 누릅니다**

### 5-3. 제가 드린 Swift 파일 넣기

Xcode 왼쪽 파일 목록에서 작업합니다.

**(1) 기본 생성된 파일 지우기**

- `ExpenseWidget` 폴더의 `ContentView.swift`, `ExpenseWidgetApp.swift`
- `ExpenseWidgetExtension` 폴더의 `ExpenseWidgetExtension.swift`
  (또는 비슷한 이름의 위젯 파일)

이들을 선택 → 우클릭 → **Delete** → **Move to Trash**

**(2) 드린 파일 끌어다 놓기**

Finder에서 `expense-widget/ios` 폴더를 엽니다. 그리고 Xcode로 끌어다 놓는데,
**어느 타깃에 넣는지가 핵심입니다.**

| 파일 | App 타깃 | Widget 타깃 |
|---|:---:|:---:|
| `Shared/Config.swift` | ✅ | ✅ |
| `Shared/Models.swift` | ✅ | ✅ |
| `Shared/APIClient.swift` | ✅ | ✅ |
| `Shared/SharedStore.swift` | ✅ | ✅ |
| `Shared/Formatters.swift` | ✅ | ✅ |
| `Shared/SharedViews.swift` | ✅ | ✅ |
| `App/ExpenseWidgetApp.swift` | ✅ | ❌ |
| `App/ContentView.swift` | ✅ | ❌ |
| `Widget/ExpenseWidget.swift` | ❌ | ✅ |

끌어다 놓으면 뜨는 창에서:
- **Copy items if needed** 체크 ✅
- **Add to targets** 에서 위 표대로 체크박스를 맞춥니다

> 💡 나중에 바꾸려면: 파일 선택 → 오른쪽 패널 **Target Membership** 에서 체크

**(3) 서버 주소와 토큰 넣기**

`Config.swift` 를 열어 4단계에서 메모한 값을 넣습니다.

```swift
static let defaultBaseURL = "https://expense-widget.내계정.workers.dev"
static let defaultAPIToken = "3단계에서_받은_API_TOKEN"
```

### 5-4. iOS 버전 맞추기

프로젝트 이름(맨 위 파란 아이콘) 클릭 → **TARGETS** 에서 각각:
- `ExpenseWidget` → General → Minimum Deployments → **iOS 17.0**
- `ExpenseWidgetExtension` → 동일하게 **iOS 17.0**

---

## 6단계. 아이폰에 설치하기

### 무료 계정 vs 유료 계정

| | 무료 Apple ID | 유료 ($99/년) |
|---|---|---|
| 설치 | 됩니다 | 됩니다 |
| 유효기간 | **7일마다 재설치 필요** | 1년 |
| App Group | 못 씀 (그래서 Config.swift에 값을 넣는 것) | 씀 |

무료로 시작해보고, 7일마다 다시 꽂는 게 귀찮아지면 그때 결제해도 됩니다.

### 설치 순서

1. 아이폰을 맥에 케이블로 연결합니다. 폰에 "이 컴퓨터를 신뢰하시겠습니까?" → **신뢰**
2. Xcode 상단 가운데의 실행 대상(시뮬레이터 이름이 적힌 곳)을 클릭 → **본인 아이폰** 선택
3. **▶︎ (Run)** 버튼을 누릅니다
4. 처음에는 서명 오류가 날 수 있습니다:
   - 프로젝트 → TARGETS → **Signing & Capabilities**
   - **Automatically manage signing** 체크
   - Team에 본인 Apple ID 선택
   - **두 타깃 모두** 해줘야 합니다
5. 폰에 "신뢰할 수 없는 개발자" 경고가 뜨면:
   - 아이폰 **설정 → 일반 → VPN 및 기기 관리** → 본인 Apple ID → **신뢰**
6. 다시 ▶︎ 를 누르면 앱이 폰에서 실행됩니다

### 위젯 홈 화면에 올리기

1. 홈 화면 빈 곳을 **길게 누릅니다** (아이콘이 흔들릴 때까지)
2. 좌측 상단 **+** 버튼
3. 목록에서 **ExpenseWidget** 검색
4. 크기를 좌우로 넘겨 고르고 **위젯 추가**

| 크기 | 보이는 것 |
|---|---|
| 작게 | 이번 달 총액 + 예산 막대 |
| 중간 | 총액 + 건수 + 하루 평균 + 카테고리 top 4 |
| 크게 | 총액 + 일별 막대그래프 + 최근 5건 |

---

## 문제가 생기면

<details>
<summary>위젯에 "설정 필요" 만 뜹니다</summary>

`Config.swift` 의 `defaultBaseURL` / `defaultAPIToken` 이 비어 있거나,
그 파일이 **Widget 타깃에 포함되지 않은** 경우입니다.
파일 선택 → 오른쪽 패널 → Target Membership 에서 두 개 다 체크됐는지 확인하세요.
고친 뒤에는 위젯을 홈 화면에서 지웠다가 다시 추가하세요.
</details>

<details>
<summary>위젯 숫자가 안 바뀝니다</summary>

iOS는 배터리를 아끼려고 위젯 갱신 횟수를 제한합니다. 하루 40~70회 정도이고,
자주 보는 위젯일수록 자주 갱신됩니다. 지금 당장 확인하고 싶으면 앱을 열어
아래로 당겨 새로고침하세요. 앱이 위젯도 함께 갱신합니다.
</details>

<details>
<summary>"API 토큰이 서버와 다릅니다"</summary>

`Config.swift` 의 토큰과 `wrangler secret put API_TOKEN` 에 넣은 값이 다릅니다.
다시 넣으려면: `cd worker && npx wrangler secret put API_TOKEN`
</details>

<details>
<summary>서버가 CODEF 오류를 냅니다</summary>

```bash
cd worker && npx wrangler tail
```

를 켜두고 앱에서 "지금 다시 가져오기"를 누르면 실시간 로그가 보입니다.
`CF-`로 시작하는 오류 코드는 CODEF 개발가이드의 오류코드 표에서 찾을 수 있습니다.
자주 나오는 것:
- `CF-12100` 계열 → 로그인 정보 문제. `connectedId`를 다시 발급받으세요.
- `CF-03002` 계열 → 파라미터 문제. 기관코드나 생년월일을 확인하세요.
</details>

<details>
<summary>7일 지나서 앱이 안 열립니다</summary>

무료 계정의 제약입니다. 폰을 맥에 연결하고 Xcode에서 ▶︎ 를 다시 누르면 됩니다.
데이터는 서버에 있으므로 아무것도 잃지 않습니다.
</details>

<details>
<summary>카테고리 분류가 엉망입니다</summary>

`worker/src/categories.js` 를 열어 `CATEGORY_RULES` 에 키워드를 추가하세요.
위에 있는 규칙이 먼저 적용됩니다. 고친 뒤 `cd worker && npx wrangler deploy`.
</details>

---

## 비용 정리

| 항목 | 비용 |
|---|---|
| Cloudflare Workers + KV | **무료** (하루 10만 요청까지) |
| Apple 개발자 계정 | 무료 (7일 제한) 또는 $99/년 |
| CODEF | **유료 — 조회 건당 과금** |

CODEF가 유일한 실질 비용입니다. `wrangler.toml` 의 `crons` 를 조절해
조회 빈도를 바꿀 수 있습니다.

```toml
crons = ["0 * * * *"]        # 매시간 (기본) — 하루 24회
crons = ["0 */3 * * *"]      # 3시간마다 — 하루 8회
crons = ["0 9,13,18,22 * * *"] # 하루 4번 (UTC 기준이므로 한국시간 -9시간)
```

> ⚠️ cron 시각은 UTC입니다. 한국시간 오전 9시로 맞추려면 `0 0 * * *` 를 쓰세요.

카드가 여러 장이면 한 번의 cron에 카드 수만큼 조회가 나갑니다.
정식 서비스로 넘어가기 전에 CODEF 요금제를 꼭 확인하세요.
