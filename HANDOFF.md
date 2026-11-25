# 인수인계 — 지출 위젯 프로젝트

> 다른 세션이 이 문서만 읽고 이어서 작업할 수 있도록 **현재 상태**를 정리한 문서입니다.
> 날짜별 작업 기록·과거 결정의 경위는 [`HISTORY.md`](HISTORY.md)에 있습니다(최신이 위).
> **세션을 마칠 때 이 문서의 §1·§2를 갱신하고, 한 일은 HISTORY.md 맨 위에 추가하세요.**
> 마지막 갱신: 2026-09-28 (세션 16 끝 — 계좌→내 지갑 충전을 지출에서 빼기(`BANK_CHARGE`, 7월 659만→535만), **발표자료 정리판 33장**(로컬, 게시본은 Version 20에서 멈춤 — [`presentation/README.md`](presentation/README.md)). 다음 세션은 §2 맨 위부터)

---

## 0. 사용자가 원한 것

김일섭 님(kimilseop1@gmail.com)의 개인 지출을 확인하는 도구.

| 항목 | 확정 사항 |
|---|---|
| 데이터 경로 | **뱅크샐러드 엑셀 내보내기(정합성) + 카드·은행 결제 문자(실시간)**. 2026-09-24 CODEF 중단(정식 서비스 월 80만원)과 함께 바뀜 — 처음엔 "CODEF만, 문자 파싱·수동입력 거부"였으나 이때 사용자가 번복 |
| 형태 | 아이폰 앱 + 홈 화면 위젯. 위젯은 **총액만**, 앱 메인은 요약 → 캘린더 → 최근 내역, 카테고리·고정비·설정은 오른쪽 위 아이콘 메뉴(2026-09-25) |
| 위젯 스타일 | **투명 배경 + 숫자만** (라벨·단위·예산바 없음) |
| 환경 | 이 맥(Xcode 26.6)에서 작업, `xcodebuild`로 실컴파일 가능. 세션 1~6은 Windows 컨테이너였음 |
| 로그인 | 불필요 — 혼자 쓰는 도구. API 토큰이 사실상의 비밀번호 |
| 작업 방식 | 새 화면·기능은 `preflight.html` 목업으로 먼저 보여주고, 확정 후 Swift로 옮겨 여러 건을 모아서 배포(2026-09-13 사용자 요청) |

"개발 처음"이라 단계마다 스크립트가 대신 하고, 안내는 클릭 단위로. 비용이 드는 것(문자 알림 월정액, OpenAI 호출 등)은 미리 말한다. **못 하는 것·불확실한 것은 명확히 구분해서 말할 것.**

---

## 1. 지금 상태 (2026-09-28 기준)

**2026-11-25**: 프로젝트 폴더 전체를 git 저장소로 묶어 GitHub 비공개 `KIMILSEOP-N8N/expense-widget`에 올렸다(앱 기록은 `ExpenseWidget/` 아래로 이어 붙임, 옛 `.git`은 `../_git-backup-ExpenseWidget-20261125`). 11/26 고도화: 카테고리 직접 바꾸기·올해 합계 카드·매일 백업(비공개 `expense-widget-backup`, LaunchAgent 21:00) — 앱은 새로 Xcode Run 필요. 11/26 앱 새 빌드 폰 설치·불러오기 확인(사용자) → **옛 정기 확인 스케줄 노드 끔**(`disabled: true`, 그 노드만 바뀐 것·웹훅 정상 확인). 11/26 라이브 반영: 계좌 출금 문자 중 카드대금(안내 문자 금액)·뱅크샐러드 출금 이체와 같은 돈은 지출에서 뺌(`ledger.transfersOut`·`cardBills`), 현대카드 한 줄 취소 양식 규칙으로 읽기, 불러오기 때 문자 수집함 다시 읽기(`recoverFromInbox`). 11/25 라이브 반영: 9월 중복 집계 수정(`merge.js` 불러온 기간 전체로 문자 맞추기), 현대카드 새 양식 가게 이름(`sms.js`), 이체로 온 월세·관리비 세기(`banksalad.js` `isFixedTransfer`), **「지출에서 빼기」**(거래 길게 누르기 → `excludedMarks`). ⚠ 10월은 월세·관리비가 빠진 2,097,145원으로 보인다 — **사용자가 10월이 들어간 기간을 뱅크샐러드에서 다시 내보내 불러와야** 함. 앱 새 빌드는 Xcode Run 대기.

**한 줄 요약 (2026-09-28 세션 16 끝)**: 라이브는 뱅크샐러드 내보내기(앱 「불러오기」 버튼) + 결제 문자로 돈다. 서버 변경은 전부 라이브 반영·저장소와 일치(9/28 확인: `build_banksalad_node.py` dry-run "바뀌는 노드: 없음", 테스트 91개 통과). 세션 16에서 계좌에서 내 지갑으로 옮긴 충전(토스페이 충전·트래블월렛)을 지출에서 빼서(`banksalad.js` `BANK_CHARGE`) 7월이 6,596,721 → 5,348,947원, 1년치 지출 기록은 1,849건. 앱 변경은 전부 커밋(`c86ff1c`가 최신, 미커밋 없음) — **폰 설치(Xcode Run)만 사용자 대기**. 옛 정기 확인 스케줄 노드는 **아직 켜져 있다**(폰에서 불러오기 확인 후 끄기). 발표자료는 로컬 정리판 34장(9/28 27번 '어디에 제일 많이 썼나' 추가)까지 만들었고, 공개 주소(n8n)와 claude.ai 게시본 모두 9/28 최신판(게시본은 새 주소 https://claude.ai/artifact/1sEFWSe6PcEqT2zobxRByH — 로그인 계정이 바뀌어 옛 주소를 읽을 수 없었음) — 상태·다음 할 일은 [`presentation/README.md`](presentation/README.md)(§2-1).

### 데이터 흐름

```
[정합성] 뱅크샐러드 "엑셀 내보내기"(사용자가 수동) → Gmail로 암호 zip
  앱 「뱅크샐러드 불러오기」 → POST /webhook/expense-import → Gmail API로 최신 메일 1통 → 첨부 → zip 풀기(ZipCrypto)
  → 압축 해제 → 엑셀("가계부 내역" 시트) → 원장 갱신 · 집계
[실시간] 카드·은행 결제 문자 → 아이폰 단축어 → POST /webhook/expense-sms
  → 문자 반영(규칙 파싱) → 못 읽은 것만 AI 해석(OpenAI) → AI 결과 반영
        ↓
  원장($getWorkflowStaticData) → GET /webhook/expense-summary(요청마다 다시 계산) → iOS 앱·위젯
```

- **원장**: 불러오기마다 최신 내보내기 파일 하나를 다시 읽어, 그 파일 기간 안은 통째 교체하고 밖은 유지한다(뱅크샐러드 기록·입금·표시 13개월(400일), 문자 70일 보관). 불러오기 전에 두 번 내보내면 앞 파일은 건너뛰므로 **내보내기 기간은 매달 1일부터**로 하는 걸 권장.
- **정기 확인 없음(2026-09-27)**: 사용자 "버튼으로만 하고 싶어, 시간마다 확인은 불필요". 뱅크샐러드는 앱 버튼으로만 읽는다(1~2초). 새 메일이 아직 안 왔으면(메일 검색은 최신 1통) 지난 파일을 다시 읽고 `importResult.changed:false` → 앱이 "새 내보내기 메일이 아직 없어요".
- **요약**은 GET 요청마다 원장에서 다시 계산한다(자정·월초가 제때 맞음 — 예전엔 스케줄·문자 때만 계산해서 0~9시에 어제 요약이 보였다). `cachedSummary`는 쓰기만 남았다. `stale`(위젯 ⚠)은 뱅크샐러드 내보내기가 7일 넘게 없을 때 true.
- 모듈별 규칙·코드에 박힌 사용자 결정은 안쪽 `CLAUDE.md`, 전체 그림·명령어는 상위 `~/Desktop/expensewidget/CLAUDE.md`.

### 라이브 구성 (n8n `n8n-production-66d8.up.railway.app`, Railway 프로젝트 `alert-harmony`)

| 무엇 | 위치 | 상태 |
|---|---|---|
| 데이터 워크플로우 | `sF4JFPmt1xsTkSEE` (노드 45개) | ✅ ACTIVE |
| 요약 API | `GET /webhook/expense-summary` (Bearer 토큰) | ✅ |
| 문자 수신 | `POST /webhook/expense-sms` (Bearer 토큰, 본문 `{"text": 문자 원문}`) | ✅ |
| 이번 달 예산 저장 | `POST /webhook/expense-budget` (Bearer 토큰, 본문 `{"budget": 원}`, 응답 = 새 요약 전체, 형식 오류 400) | ✅ 2026-09-25 |
| 뱅크샐러드 불러오기 | `POST /webhook/expense-import` (Bearer 토큰, 본문 `{}`, 응답 = 새 요약 + `importResult{file, exportedAt, changed}`, 1~2초) | ✅ 2026-09-27 |
| 받은 돈 체크·고정비 직접 추가 | `POST /webhook/expense-marks` (Bearer 토큰, 본문은 §1 "받은 돈·고정비 직접 추가", 응답 = 새 요약 전체, 형식 오류 400) | ✅ 2026-09-27 |
| 구글 OAuth 브랜딩 안내 페이지 | `MSozFceWznlysCNY` (`/webhook/expense-widget-home`·`privacy`·`terms`) | ✅ **켜 둘 것** |
| 분류 대시보드 | `hwLsHmrKpngMdkSw` (`/webhook/expense-app`) | ⏸ 의도적으로 꺼 둠 |
| 위젯 미리보기 페이지 | `de8rO0Jy2djS7Kdp` (`/webhook/expense-page`) | ⏸ 의도적으로 꺼 둠 |

n8n 자격증명: Gmail `Google account`(`hebKjtCsjc3s6foa`, scope `gmail.readonly`만), OpenAI `OpenAI API`(`Y2Vzv3e3fjI3zZcC`, 사용자가 업무용 키를 쓰기로 함). CODEF 자격증명 `lqRuKhvhQrQdJ4tA`는 안 쓰지만 아직 남아 있다.

**비밀값 위치** (값은 문서에 적지 않는다):
- 앱 API 토큰 — n8n `설정값 (웹훅)`·`설정값 (문자)`·`설정값 (예산)`·`설정값 (표시)`·`설정값 (불러오기)` 노드의 `apiToken`, iOS `ExpenseWidget/ExpenseWidget/Secrets.swift`(git 제외), 아이폰 단축어의 헤더. **일곱 군데가 같아야 한다** — 바꿀 땐 전부.
- zip 비밀번호 — n8n `설정값` 노드의 `zipPassword`.
- n8n 관리자 API 키 — `~/.claude.json` → `projects."/Users/green/Documents/my-project".mcpServers.n8n-mcp.env.N8N_API_KEY`. 업무 자동화까지 제어하는 키라 출력 금지, 쓸 때마다 워크플로우 ID 확인.
- Railway 토큰 — `~/.config/railway/token`. **Railway는 `alert-harmony` 하나만 쓴다(새 프로젝트·새 n8n 금지, n8n 서비스 이미지·환경변수도 건드리지 않음).**

### 문자 쪽 설정 (사용자 기기·카드사)

- 문자 알림 신청(2026-09-24): 현대카드(월 300원), KB국민카드(월 300원, 쿠팡와우카드 포함 여부 확인 필요), 국민은행 입출금통지(월정액 900원 또는 건당 20원). ⚠ **국민은행은 KB스타뱅킹 앱에서 같은 계좌 푸시 알림을 켜면 문자 통지가 자동 해지된다** — 앱 알림 설정을 건드리지 말 것.
- 아이폰 단축어 자동화: 트리거 "메시지 — 내용에 `[Web발신]` 포함", 즉시 실행, 동작 "URL의 콘텐츠 가져오기" — POST, 헤더 `Authorization: Bearer <토큰>`, JSON 본문 `text=단축어 입력`. 앱 푸시·카카오 알림톡은 단축어가 못 읽으므로 반드시 문자여야 한다.
- 실제 문자로 검증된 건 현대카드(해외승인 포함)뿐이다. KB국민카드·국민은행은 공개 예시 양식 기준이라 첫 실제 문자가 오면 확인이 필요하다(§2).

### iOS 앱 (`ExpenseWidget/` — 2026-11-25부터 git은 이 프로젝트 폴더 전체, GitHub `KIMILSEOP-N8N/expense-widget`)

- **화면 구성(2026-09-25, 세션 13)**: 메인은 스크롤 한 장 — **요약 카드**(합계·예산 한 단어·누적 지출 곡선+예산 목표선·건수/하루 평균/이달 예상 같은 너비 세 칸·예산 막대·데이터 신선도) → **캘린더 카드**(오늘 금액·히트맵·날짜 누르면 그날 전체 내역·최다/무지출 꼬리말) → **최근 내역 카드**. 오른쪽 위 아이콘 **◔ 카테고리**(도넛 — 큰 것 7개+그 외, 누르면 그 카테고리 내역 펼침) · **↙︎ 받은 돈**(입금 체크 목록, 2026-09-27) · **☑︎ 고정비**(진행 막대·목록·아래 「지출 내역에서 고르기」) · **⚙︎ 설정**. 📅 캘린더 시트는 없앴다. 디자인은 amicro(https://amicro.vercel.app) Mono Charts 참고 카드(작은 제목+알약 태그·큰 숫자·안쪽 차트 칸·고정폭 꼬리말), 숫자 굴러가기·아이콘 움직임·날짜 탭 햅틱·불러오는 동안 스켈레톤. 목업 `preflight.html` 3번 섹션과 같은 구성.
- **파일**: `ContentView`(뷰모델·툴바·시트·불러오기 실패 화면) · `SummaryScreen`(요약·최근 내역) · `CalendarCard` · `CategoryScreen` · `DepositsScreen` · `FixedExpensesScreen` · `SettingsScreen` · `Components`(카드·태그·거래 한 줄) · `Freshness`(신선도·「뱅크샐러드 불러오기」 버튼) · `RefreshWidgetsIntent`(단축어 동작). 앱 전용 파일은 동기화 폴더라 pbxproj를 안 건드려도 되고, 위젯과 같이 쓰는 파일(`Models`·`Formatters`·`SharedViews`·`APIClient`·`SharedStore`·`Config`·`Secrets`)만 멤버십 예외 목록에 있다.
- **뱅크샐러드·문자 대응**: 취소·환불(음수)은 [취소]+초록, 해외결제 추정액은 원래 금액·환율 한 줄(`foreignCurrency`·`foreignAmount`·`fxRate`), 날짜 없는 문자는 "(문자 받은 시각)", 결제수단 이름은 `SourceName.display`로 정리(문자 "현대카드" ↔ 뱅크샐러드 "네이버 현대카드" 통일). 거래는 한 건씩 느슨하게 읽고(`Lossy`), 목록 구분자는 순번 포함(`seq`) — 날짜 없는 문자 중복이 와도 안 꼬임.
- **불러오기(2026-09-27)**: 요약 카드 맨 아래에 **「↻ 뱅크샐러드 불러오기」** 버튼만(마지막 갱신·내보낸 시각·문자 건수 표기는 사용자 요청으로 뺐다). 누르면 "불러오는 중" → 결과 한 줄(✓ 반영 초록 / 새 메일 없음 주황 / 실패 빨강, 몇 초 뒤 사라짐). `stale`이면 ⚠ 이유 설명. 옛 "다음 확인 N시"·"예정된 N시 확인이 반영되지 않았어요"·월초 안내는 없앴다(`KST.serverCheckHours` 삭제). 위젯은 1시간 간격 + 자정 직후에 새로 받는다(`KST.nextMidnight`).
- **위젯**: Small은 `widgetTotal`(주거/공과금 제외) 숫자만, Medium/Large는 `total`과 상세. ⚠는 데이터 문제(내보내기 7일 넘음)만, **서버를 못 불러온 경우는 구름(icloud.slash) 표시로 구분**. Medium/Large는 내보내기가 오래되면 "⚠ 뱅크샐러드 내보내기 N일 전" 한 줄. 서버 재확인 1시간 간격 + 자정 직후(2026-09-27부터, 예전 문서의 "30분"은 틀림).
- **위젯 즉시 갱신**: 단축어 동작 「지출 위젯 새로고침」(`RefreshWidgetsIntent`, 앱을 안 열고 뒤에서 요약을 받고 위젯을 다시 그림). **사용자가 결제 문자 자동화 단축어 맨 끝에 이 동작을 추가해야** 결제 직후 갱신된다(§2).
- ~~뱅크샐러드 내보내기 알림~~ — **2026-09-27 사용자 요청으로 없앴다**(`ExportReminder.swift` 삭제, 설정의 알림 칸 삭제). 예전 버전이 예약해 둔 알림은 새 앱을 처음 켤 때 `ContentView` init이 취소한다(요청 id `banksalad-export-reminder`).
- git: 2026-09-24 첫 정식 커밋 `87d264e`, 2026-09-25 세션 12·13 앱 변경 커밋 `58fdee2`, 세션 14 다듬기·예산 설정 커밋 `8de2c50`(`main`, 원격 없음). 토큰은 `Secrets.swift`(git 제외)로 분리 — 저장소를 새로 받으면 `Secrets.swift.example`을 복사해서 채울 것.
- **서버 주소·토큰 입력 칸은 2026-09-27에 설정 화면에서 없앴다**(사용자: "왜 표기해 두는 거야, 실제로 필요해?"). 앱·위젯 모두 `Config.swift`·`Secrets.swift` 값만 쓰고, 예전 버전이 폰 UserDefaults에 저장해 둔 값은 `SharedStore.clearLegacySettings()`가 앱 시작 때 지운다(앱이 불러올 때마다 입력 칸 값을 저장해서, 토큰을 바꿔 새로 빌드해도 폰은 옛 토큰을 쓰는 함정이 있었음). App Group이 설정돼 있지 않은 건 그대로(`Config.appGroupIdentifier`가 예시값). 사용자가 2026-08-28 유료 개발자 계정에 가입해서 이제 설정할 수 있다(§2).
- 아이폰 설치는 사용자가 Xcode에서 직접 Run. 시뮬레이터 확인은 §9.

### 고정비

`worker/src/categories.js`의 `FIXED_EXPENSES`(현재 8개: 월세·관리비·통신비·핸드폰 요금·IoT 자동이체·Railway 호스팅·쿠팡 와우 멤버십·컬리멤버십). 가맹점 키워드(+선택적 금액 범위)로 이번 달 전체 레코드와 대조해 서버가 체크/예정을 판정한다. 취소·환불(음수)은 '완료'로 안 친다. **예정 항목의 금액은 지난달 같은 항목의 실제 결제액**(원장에서 찾음, `expectedFrom: "lastMonth"`)이고, 지난달 기록이 없으면 `expectedAmount`(8월 실측 기본값, `"preset"`). 뱅크샐러드 원장은 2026-09-01부터라 10월부터 지난달 실제 금액이 쓰인다.

### 예산

**앱 설정 화면(⚙︎ → 맨 위 "N월 예산")에서 사용자가 정하고, 매달 1일(KST)에 자동으로 초기화된다**(2026-09-25 사용자: "만들어줘, 매달 자동 리셋으로"). 흐름: 앱 → `POST /webhook/expense-budget` `{"budget": 원}` → `예산 저장` 노드(`budget-adapter.js`)가 `budgetConfigFromApp`으로 검사(0~1억, 정수)해 원장 `ledger.budgetConfig = {budget, budgetMonth: 보낸 달, setAt, source:"app"}`로 저장하고 요약을 바로 다시 계산해 돌려준다 → 앱이 받은 요약으로 화면·위젯 갱신. 다른 달엔 `budgetFor()`가 0을 돌려줘서 예산 막대가 사라지고 요약 카드에 **「이번 달 예산 설정」** 버튼이 뜬다(누르면 설정 화면이 예산 칸에 커서를 둔 채 열림). 0을 저장하면 이번 달 예산 없음. n8n `설정값` 노드의 `budget`·`budgetMonth` 칸은 이때 지웠다(스케줄 실행은 원장의 설정을 읽기만 함). 현재 값: **9월 1,500,000원**(원래 `설정값`에 있던 값이 원장에 옮겨져 있음). 알려진 한계: 예산 저장이 스케줄 실행(몇 초)과 정확히 겹치면 staticData 경합으로 변경이 되돌려질 수 있다 — 그러면 앱에서 다시 저장.

### 받은 돈·고정비 직접 추가 (2026-09-27, 세션 15)

사용자: "친구꺼까지 같이 계산하고 돈을 받는 경우 … 입금내역 리스트에서 체크해서 내 지출에서 빼기, 고정비도 내 지출 내역에서 체크해서 이번달 고정비에 포함하기" → "매달 반복으로 하고, 돌려받은 돈은 따로 빼줘".

- **입금 모으기**: 뱅크샐러드 `타입=수입` 행과 **계좌** 결제수단의 `타입=이체` 양수 행(페이 쪽 이체=충전 반대편·'충전'·'내계좌'는 제외) → `ledger.deposits`(지출과 같은 기간 교체 규칙). 국민은행 **입금 문자** → `ledger.smsDeposits`(본인 이름 입금 제외). 둘은 `mergeDeposits`로 합친다(기간 안은 뱅크샐러드 우선, 금액·±1일 짝짓기). 13:01 불러오기 첫 실행에서 입금 3건이 들어왔다(국민 1원 테스트 입금, 우리은행 급여, 친구 송금 50,000원 — `수입`/`이체` 구분이 예상대로 동작). 사용자 요청으로 **월급(주식회사 페이지원)은 목록에서 뺐다**(`DEPOSIT_EXCLUDES`, 테스트 85개). 사용자가 폰에서 친구 송금 50,000원을 체크해 '돌려받은 돈'이 실제로 동작하는 것도 확인됨(합계 2,273,200 → 2,223,200). 이어서 **카카오페이로 받은 돈(이*규 75,000)이 "페이 쪽 이체 = 충전" 규칙에 조용히 걸러지던 것**을 고쳤고, 재발 방지로 **걸러낸 입금은 버리지 않고 「숨긴 입금 N건」(이유 태그: 충전·내 계좌끼리·자산 등록)으로 맨 아래에 접어서 보여준다**(체크 가능, 불러오기 결과에 "입금 N건 · 숨김 N건"). 월급만 숨긴 입금에도 안 나온다(사용자 요청). 9/27 기준 입금 3건·숨김 12건. 월급을 우리→국민으로 옮긴 "김일섭 2,654,970"(9/23)도 사용자 요청으로 숨김에서 뺐다(`isMovedSalary` — 월급과 같은 금액·3일 안의 '내 계좌끼리', 다음 달부터도 자동). 9/27 기준 입금 3건·숨김 11건.
- **받은 돈(↙︎)**: 이번 달 입금 목록에서 체크 → `POST /webhook/expense-marks` `{"type":"returned","deposit":{date,time,amount,merchant},"on":true|false}` → 원장 `returnedMarks`. 체크한 입금은 **`'돌려받은 돈'` 카테고리의 음수 내역**으로 `total`·`widgetTotal`·카테고리·캘린더에 반영(원래 결제의 카테고리에서 빼지 않음). 체크는 금액·날짜 ±1일로 입금과 짝지어서, 문자로 먼저 들어온 입금을 체크한 뒤 뱅크샐러드 행으로 바뀌어도 풀리지 않는다. 요약에 `deposits`·`returnedTotal`, 요약 카드에 "돌려받은 돈 −N원 반영" 한 줄.
- **고정비 직접 고르기(☑︎ 아래)**: 이번 달 지출(이미 목록 고정비로 잡힌 결제·취소·돌려받은 돈 제외)에서 체크 → `{"type":"fixed","merchant","amount","on"}` → 원장 `fixedRules`. **가게 이름(merchantKey 동일)으로 매달 반복**, 같은 달 여러 번이면 고를 때 금액과 가장 가까운 결제. 아직 안 나갔으면 지난달 실제 결제액(없으면 고를 때 금액)으로 예정 표시. 목록에 「직접 추가」 태그, 길게 눌러 「고정비에서 빼기」. `FIXED_EXPENSES`에 이미 걸리는 결제는 400("이미 고정비(통신비)로 잡혀 있어요").
- **라이브 구성**: `표시 웹훅`(POST expense-marks) → `설정값 (표시)`[apiToken] → `표시 인증 확인`(IF) → `표시 저장`(Code, `marks-adapter.js`) → `표시 응답`; 실패 → `표시 인증 실패`(401). 예산 가지를 그대로 복제했다.
- **검증**: 테스트 84개 통과, mock n8n 하니스로 생성 노드 7개 실행(입금 수집 → 입금 문자 → 체크 → 재내보내기 후에도 유지 → 고정비 추가 → 잘못된 요청 400 → 예산 노드), 라이브 401·400(형식·이미 있는 고정비)·200("연결테스트" 고정비 추가 후 바로 빼서 흔적 없음), `[테스트]` 입금 문자가 라이브에서 `deposit`으로 읽힘. 앱 `xcodebuild` 성공, 시뮬레이터에서 ↙︎ 시트(빈 상태)·고정비 고르기 목록(95건)·메인 아이콘 확인. **체크 동작 자체는 앱에서 실제로 눌러 본 적 없음**(실데이터를 바꾸므로) — 사용자가 폰에서 처음 쓸 때 확인.
- 알려진 한계: 표시 저장이 스케줄 실행과 정확히 겹치면 staticData 경합으로 체크가 되돌려질 수 있다(예산과 같은 한계 — 다시 체크). 아이폰 단축어 자동화가 `[Web발신]` 포함 문자를 전부 보내므로 입금 문자도 이미 들어온다(9월 수집함에 '입금' 1건 있었음).

### 코드 상태

- `worker/` 테스트 91개 전부 통과(2026-09-28). 요약 JSON에 `deposits`·`returnedTotal`, 고정비 항목에 `merchant`·`manual`이 추가됐다(2026-09-27). 요약 JSON에 `transactions`(이번 달 전체, 최신순)가 추가됐다(`recent`는 그 앞 20건). 고정비 예정 항목엔 `expectedFrom`.
- 분류(2026-09-25): 가맹점 자리의 **결제대행사(PG) 이름은 떼고 분류**(`토스페이먼츠 주식회사`가 간편결제로, `NHNKCP`가 뱅크샐러드 대분류 '금융'으로 가던 것 → '기타'), **IoT 자동이체는 '통신'**. '이체/송금'(카카오페이 머니 송금 등)은 지금처럼 지출로 센다 — 사용자가 따로 정하지 않음. 예전의 "기존 실패 5개"는 CODEF Worker 경로의 날짜 시한폭탄(8월로 고정된 테스트 데이터 + 현재 시각 사용)이었고, 그 경로를 보관하면서 사라졌다.
- CODEF 코드(`codef.js`·`index.js`·`wrangler.toml`·`setup/`·옛 워크플로우 JSON·CODEF 테스트)는 `_archive/codef/`에 보관했다(삭제 아님, 보관본 CODEF 테스트 9개는 그 폴더 안에서 따로 돈다). 한빈 사본은 자기 복사본이 있어 영향 없음.
- 저장소 코드와 라이브 n8n이 일치한다(`build_banksalad_node.py` dry-run "바뀌는 노드: 없음" 기준).

---

## 2. 다음에 할 일 (우선순위 순)

1. **발표자료 3판(2026-09-27)** — https://claude.ai/artifact/7Zkvd8bjvPgGcgFGpqJAYz (49장, 비공개). 2판(42장) 위에 `presentation/build_v3.py`로 더함: 콜드 오픈(결제 → 몇 초 뒤 위젯 숫자가 바뀌는 재현 장면), "세 번 막혔다"(벽·청구서·구멍 → 어떻게 넘었나, 단계로 공개), 막 구분 장마다 '지난 막에서 얻은 것' + 그때의 위젯 숫자, 문자 한 통의 여정(점이 7개 역을 지나가는 애니메이션 + 파싱 결과), 짝짓기(merge.js를 장면으로, 3단계), 이달 예상 슬라이더(9월 실제 데이터 — 예전 방식은 22일까지 70만원 넘게 낮게 보다 23일 +718,680원), 받은 돈 체크 → 합계·위젯 숫자(눌러 볼 수 있음), 숫자 하나가 거쳐 온 길(1,660,993 → 2,168,586 → 2,198,775 → 2,148,200). 엔진: 방향 전환 효과, 막 단위 진행 막대(누르면 이동), 레이저 L·가리기 B·다시 재생 R·단축키 ?. 원본은 `deck-v2.html`(2판) + `build_v3.py` → `deck.html`(생성물). 2판 URL(PRhb7…)은 3판 올릴 때 읽을 수 없어서 새 URL로 올림. (2판은 다른 세션이 만들며 HANDOFF·HISTORY를 갱신하지 않았음 — 메모리 기록 기준.) **→ 4판(같은 날, 같은 URL Version 2, 52장)**: 사용자 "처음 개요를 올해 월별 지출 쫙 보여주면서 '김일섭 가출한 경제 관념 되찾기 프로젝트' 테마로, 위젯으로 이번 달 지출을 눈으로 확인하며 위험의식을 느끼려고 만들었다는 흐름, 위젯은 귀엽게 바탕화면과 어울리게" → `build_v4.py`: 표지를 '찾습니다' 전단지(걸어가는 ₩ 동전, 마지막 목격 7월 6,596,721원)로, 가출 증거(2026년 1–9월 막대, 합계 35,343,460·1–8월 평균 4,149,408, 7월 강조), 왜 만들었나(명세서는 한 달 뒤·문자는 한 건씩·위젯은 폰 켤 때마다), 바탕화면과 어울리는 위젯(바탕화면 5종 자동 전환·누르면 바뀜, '보통 위젯이었다면' 비교, opacity 0.001 요령), 마무리 직전 '그래서 돌아왔나?'(9월 예상 2,428,703 vs 평균, −1,720,705, 2월 다음으로 낮은 페이스, '집 앞까지 옴' 도장). 옛 표지·요구사항 장은 뺌. 콜드 오픈은 5번째 장(동작 소개)으로. **→ 5판(같은 날, 같은 URL Version 3, 60장)**: 테마를 "박살난 경제 관념"으로(사용자), 표지는 떨어져서 박살 나는 ₩ 동전(파손 신고서는 사용자가 빼 달라 함), 마무리 '그래서 되찾았나?'는 같은 동전이 다시 붙고 '수리 중' 도장. `build_v5.py`: 메일 한 통의 여정(모양이 바뀌며 8개 역), AI가 금액을 지어내면?(AI 답 5가지를 고르면 applyAiResult와 같은 검사 — 부분 문자열 약점까지), 부록(질문 목록 + 비용·보안·왜 서버·문자 누락·Claude Code와 일한 방식 5장), 발표자 화면(P). 월별 숫자는 충전 제외로 고친 값, `shots/months.jpg`·`july.jpg`는 새 빌드로 다시 찍음. **→ 정리판(Version 4, 51장)**: 사용자 요청으로 9장(지금 돌아가는 것·느린 일/빠른 일·에러 없이 틀린 숫자·문서 세 개·n8n 코드 생성·입구 다섯·요약 JSON·이달 예상 2장)을 빼서 `deck-removed.html`로 보관(`build_v6.py`), 타임라인은 4막 첫 장으로, '원장'→'지출 기록', 4번 장은 사용자 실제 폰 캡처(₩ 154.8만 위젯 강조), CODEF를 고른 이유 = "아예 신경 쓰지 않고 관리하고 싶었다", 받은 돈 '감기오늘'(+1원) 줄 삭제(체험 장·캡처 모두). **→ 2차 정리(Version 6, 44장)**: 겹치는 장 합치기·목차 합치기·끝 순서·입말 대사(HISTORY 세션 16).
2. **[사용자] 폰에 설치(Xcode Run)** — 최신 커밋 `c86ff1c`. 설치 후 확인: ① 「뱅크샐러드 불러오기」 버튼 → **되면 3번**, ② 받은 돈 목록(입금 3·숨김 11), ③ 그래프 훑기(시뮬레이터에선 터치를 못 해 미확인), ④ 월별 지출·7월 보기, ⑤ 밝은 테마. 예전 버전이 폰에 저장해 둔 서버 주소·토큰과 예약된 내보내기 알림은 새 앱 첫 실행 때 자동으로 지워진다.
3. **[사용자 → Claude] 정기 확인 끄기**: 사용자가 폰에서 불러오기가 된다고 하면 라이브 `스케줄 (9·12·15·18·21·23시)` 노드를 **비활성화**(`disabled: true`, 삭제 아님) — PUT은 네 필드만, 전후 백업·diff. 꺼도 문자 웹훅·요약 GET·불러오기는 그대로.
4. ~~[사용자] 월별 합계 확인~~ **해결(2026-09-27)**: 사용자 "7월이 600 넘을 리 없다" → 계좌에서 내 지갑으로 옮긴 충전(토스페이충전·트래블월렛)이 `지출`로 세지고 있었음 → `banksalad.js` `BANK_CHARGE`로 제외, 테스트 91개, 라이브 반영·불러오기 다시 실행. 이제 7월 5,348,947 · 3월 5,204,537 · 8월 3,652,780 · 12월 2,514,913 · 1월 3,159,871 · 2월 2,130,550 · 4월 3,328,879(9월 2,148,200은 그대로), 월평균 357.8만.
5. **[사용자] 앱 이름** — 고민 중. 추천 후보: **이번달 · 얼마썼지**(추천 둘) / 지출노트 · 씀씀이 · 텅장방지 · 새는돈 · 월말 / Spent · Monthly. 정하면 앱 타깃 `INFOPLIST_KEY_CFBundleDisplayName`만 바꾼다(번들 ID `com.kimilseop.ExpenseWidget`는 그대로 — 새 앱으로 깔리지 않고 위젯·데이터 유지). 원하면 위젯 추가 화면의 위젯 이름도.
6. (10월 1일) 요약 카드의 「이번 달 예산 설정」 버튼이 뜨는지, 월별 지출에서 9월이 "진행 중"에서 완료로 바뀌는지 볼 것 — 요약 GET이 매번 다시 계산하므로 앱을 열면 바로 바뀌어야 정상.

**이전부터 남아 있던 것**

7. ~~[사용자] 결제 문자 단축어에 「지출 위젯 새로고침」 추가~~ — **2026-09-27 사용자가 설정 완료**, 그래서 설정 화면의 안내 칸도 뺐다. 원래 안내: 단축어 앱 → 자동화 → 결제 문자 자동화 → 맨 아래 동작 추가 → 「지출 위젯 새로고침」. 앱을 새 버전으로 설치한 뒤에 목록에 나타난다.
8. **[확인] 결제 문자 수신**: 9/24 21:31(RAILWAY) 이후 실제 결제 문자가 0건이다(9/25 11시 기준). 결제가 없었으면 정상, 있었다면 단축어 자동화·KB 문자 형식 확인(§9). KB국민카드·국민은행 첫 실제 문자도 아직 미검증 — `staticData.smsInbox`의 `result`로 확인.
9. ~~[10월 1일] 예산 다시 묻기~~ — 2026-09-25부터 사용자가 앱에서 직접 정한다(§1 "예산"). Claude가 물어볼 필요 없음.
10. **[사용자, 선택] 시뮬레이터 패널**: Claude Code의 iOS 시뮬레이터 도구를 쓰려면 `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` 한 번(비밀번호 필요). 그 전에도 `simctl`로 설치·스크린샷은 된다(§9).
11. (선택) **App Group 설정** — 유료 계정이 있으니 가능. 되면 위젯이 앱 설정(서버 주소·토큰)을 공유한다.
12. (선택) **토큰 일원화** — 두 웹훅 노드의 Header Auth 자격증명 하나로 합치면 `설정값`·`인증 확인`·`인증 실패` 노드가 필요 없어진다. 단 인증 실패 응답이 401→403으로 바뀌어 앱 오류 문구를 맞춰야 한다. (환경변수 방식은 Railway 방침상 불가.)
13. (선택) **문자 연동 상태 표시** — 서버가 '마지막 문자 받은 시각'을 요약에 넣으면 앱이 "문자 N일째 없음"을 보여줄 수 있다(사용자가 이번엔 보류).
14. (선택) `bankTotal`에 페이 결제가 섞이는 문제 — 앱이 이 값을 안 써서 급하지 않음. 핸드폰 요금의 `카카오페이` 키워드(60~8만원 범위)는 뱅크샐러드 전엔 은행 충전 문자로 잡히는 걸 고려해 남겨 둠.
15. (선택) Swift 단위 테스트 — JS와 같아야 하는 로직(금액 축약 `Won.compact`↔`compact`, 카테고리 색, `SourceName.display`↔`sourceLabel`)부터.
16. (선택) 정리: n8n의 안 쓰는 CODEF 자격증명 삭제, 작업 폴더의 낡은 사본(`Expense_widget(일섭)/ExpenseWidget/`, `expensewidget.zip`, 토큰 원문이 든 `ios/` 템플릿) 보관, README·BUILD-LOG 갱신 또는 보관, **`SETUP.md` 5장을 실제 프로젝트 구조(Secrets.swift 분리)에 맞게 고치거나 "따라 하지 말 것" 경고를 박기**(안쪽 CLAUDE.md엔 위험만 적어 뒀고 SETUP.md 본문은 아직 그대로).
17. (선택) `기타` 분류 정리, 지난달 대비 비교, 주간 보기, 위젯 탭 → 앱 딥링크, 분류 대시보드 재활성화, 위젯에도 카드 디자인 적용.
18. **(선택, 미검증) 전체 검토 워크플로우 원본 결과** — 8개 관점(문자·엑셀 파싱/병합·집계/n8n 운영/보안/iOS/죽은 코드/테스트/한 달 시나리오)을 병렬로 돌렸는데, **병합·반박 검증 단계 전에 세션이 끊겨 멈췄다**(run id `wf_1d3b25ed-ab1`, 8개 리뷰어 결과는 저장돼 있음 — `Workflow({scriptPath: 세션 로그의 workflows/scripts/expense-widget-full-review-v2-*.js, resumeFromRunId: "wf_1d3b25ed-ab1"})`로 이어서 돌리면 8개는 캐시로 건너뛰고 병합·검증만 실행됨). **검증 전 원본이라 오탐이 섞여 있을 수 있음** — 손대기 전에 재현부터. 여러 관점이 **독립적으로 같은 문제를 짚은 것**(교차 확인, 우선 볼 만함):
    - ~~**요약 캐시가 자정·월초에 재계산 안 됨**~~ — 2026-09-27 해결(요약 GET이 매번 다시 계산). 원래 지적(5개 관점 공통): 스케줄·문자 도착 때만 다시 계산해서, 매일 밤 0~9시엔 위젯 "오늘"이 전날 금액, 매달 1일 0~9시엔 지난달 합계가 그대로 보일 수 있음.
    - **뱅크샐러드를 부분 기간(예: "최근 7일")으로 내보내면 그 앞 기간 문자가 이중 집계**(4개 관점): 원장 병합이 `lastRange`(최신 파일 하나) 기준이라, 매달 1일부터 내보내라는 기존 권장(§1)을 안 지키면 생김.
    - **buildSummary 중복 제거 키가 분 단위**(4개 관점): 같은 분·같은 가게·같은 금액인 **서로 다른 실제 결제 두 건**이 한 건으로 합쳐질 수 있음(테스트가 이 동작을 의도한 것처럼 고정하고 있어 확인 필요).
    - **AI 금액 검증이 부분 문자열 비교**(`applyAiResult`, 2개 관점): "문자에 실제로 있는 숫자"만 확인해서 누적액·카드번호·날짜 숫자 안에 우연히 포함된 금액도 통과할 수 있음 — "AI가 없는 금액을 못 만들어낸다"는 CLAUDE.md의 전제가 이 부분만큼은 헐거울 수 있음.
    - **엑셀 열 이름/시트 변경 시 조용히 원장을 비움**(3개 관점): 검증 없이 `alwaysOutputData`라, 그 기간 원장이 지워지고 위젯엔 그냥 낮은 금액으로만 보임.
    - **n8n 스케줄 실패(Gmail 토큰 만료·zip 비밀번호 틀림 등) 알림 없음**(2개 관점): 최대 7일(`stale` 기준) 동안 조용히 묻힘.
    - 그 밖에(개별 확인 필요): 보안 관점의 스미싱형 위조 문자·실행 기록에 토큰/문자 원문 평문 보관, 파싱 관점의 은행 입금/출금 판정 순서, 병합 관점의 페이 충전 정규식·해외결제 짝짓기 헐거움·체크카드 자정 경계.

---

## 3. 아키텍처 — 왜 이렇게 생겼나

- **왜 서버를 끼웠나**: 위젯은 실행 예산이 짧아서 메일 읽기·zip 해제·엑셀 파싱·병합 같은 일을 못 한다. 서버가 미리 계산해 두고 위젯은 완성된 JSON만 받는다(0.5초 안팎). 부수 효과로 금융 정보·비밀번호가 폰에 안 남는다.
- **왜 두 층인가**: 결제 문자는 실시간이지만 소급이 안 되고 놓치면 복구가 안 된다. 뱅크샐러드 내보내기는 정확하지만 사람이 눌러야 한다. 그래서 내보내기 기간 안은 뱅크샐러드를 정답으로 쓰고, 그 뒤의(또는 아직 동기화 안 된) 결제만 문자로 메운다.
- **왜 뱅크샐러드인가**: 개인이 금융데이터를 API로 받을 길이 사실상 없고(오픈뱅킹·마이데이터는 법인·인가사업자 전용), 스크래핑 업체 CODEF는 정식 서비스가 월 80만원이었다. 뱅크샐러드 내보내기는 무료다.
- **왜 n8n인가**: 사용자가 자기 Railway n8n 인스턴스를 선택했다. 로직은 n8n에 직접 쓰지 않고 `worker/src`에서 생성한다(§6) — 원래 Cloudflare Worker로 설계했던 코드는 `_archive/codef/`에 있다.
- **원장 위치**: n8n 내부 저장(`$getWorkflowStaticData`) — 사용자 선택(Google Sheets 아님). 동시 실행 경합 같은 한계는 §7.

---

## 4. 파일 지도

```
expense-widget/
├── HANDOFF.md              이 문서(현재 상태)
├── HISTORY.md              날짜별 작업 기록·과거 결정의 경위(최신이 위)
├── CLAUDE.md               코드를 고칠 때의 모듈별 규칙·사용자 결정
├── worker/                 계산 로직 정본 (Node, 외부 의존성 없음)
│   ├── src/categories.js     가맹점 → 카테고리, PRIORITY_RULES, FIXED_EXPENSES
│   ├── src/normalize.js      날짜·시각 파서, 은행 적요 제외 목록
│   ├── src/banksalad.js      뱅크샐러드 엑셀 행 → 레코드
│   ├── src/sms.js            결제 문자 → 레코드 (+ AI 요청 만들기·결과 검증)
│   ├── src/merge.js          뱅크샐러드 원장 + 문자 원장 병합, summarizeLedger(월별·?month), coveredMonths
│   ├── src/marks.js          앱에서 체크한 표시(받은 돈·고정비 직접 추가) 저장
│   ├── src/aggregate.js      KST 이번 달 요약(buildSummary) — 앱이 받는 JSON
│   └── test/*.mjs            node --test (91개)
├── n8n/
│   ├── build_banksalad_node.py   worker/src + banksalad/*.js → 라이브 Code 노드 8개 (검사 후 반영)
│   └── banksalad/                n8n 전용 어댑터: zip-decrypt, attachment-info, ledger-adapter,
│                                 sms-adapter, ai-adapter, budget-adapter, marks-adapter, summary-adapter, sms-common
├── ExpenseWidget/          Xcode 프로젝트 (git은 이 폴더가 아니라 프로젝트 폴더 전체)
│   ├── ExpenseWidget.xcodeproj
│   ├── ExpenseWidget/            앱 코드 (공용 파일은 위젯 타깃에도 포함 — pbxproj 멤버십 예외 목록)
│   │   ├── ContentView.swift       뷰모델·툴바·시트·불러오기 실패 화면
│   │   ├── SummaryScreen · CalendarCard · CategoryScreen · DepositsScreen · FixedExpensesScreen · MonthsScreen · SettingsScreen   화면별
│   │   ├── Components · Freshness · RefreshWidgetsIntent                                          공통 부품·신선도·단축어
│   │   ├── Models.swift            요약 JSON 모델 (없는 필드·깨진 거래도 견디는 관대한 디코딩)
│   │   ├── Config.swift · Secrets.swift(git 제외)
│   │   └── APIClient · SharedStore · Formatters · SharedViews
│   ├── ExpenseWidgetExtension/   홈 화면 위젯
│   └── Secrets.swift.example
├── presentation/           발표자료(웹 슬라이드) — 인수인계는 presentation/README.md, deck.html은 생성물(deck-v2.html → build_v3~v6.py)
├── preflight.html          앱·위젯 목업(서버 주소·토큰을 넣으면 실제 데이터로 그림) — "목업 먼저" 작업용
├── dashboard.html          꺼 둔 분류 대시보드의 원본
├── ios/                    ⚠ 옛 원본 템플릿 — 실제 코드 아님, 토큰 원문 포함(§2 정리 대상)
├── README.md · SETUP.md · BUILD-LOG.html   CODEF 시절 사용자용 문서(갱신 안 됨, SETUP 5장만 유효)
└── _archive/codef/         CODEF 시절 코드·테스트·셋업 스크립트 보관(참고용)
```

---

## 5. n8n 운영 방법

REST API는 `X-N8N-API-KEY` 헤더(키 위치는 §1 "비밀값 위치"). 쓰기 전에 항상 워크플로우 ID를 확인할 것 — 같은 인스턴스에 업무 자동화가 있다.

- **계산 코드 반영**은 §6의 스크립트로만 한다.
- **노드 설정값을 직접 고칠 때**(예: `설정값` 노드): `GET /api/v1/workflows/{id}`로 전체를 받아 `nodes`에서 원하는 노드만 고친 뒤, **`name`/`nodes`/`connections`/`settings` 네 필드만** `PUT`한다(읽기 전용 필드를 같이 보내면 400이거나 의도치 않은 덮어쓰기). 적용 후 다시 GET해서 의도한 필드만 바뀌었는지 diff로 확인.
- **staticData는 프로덕션 실행(스케줄·웹훅)에서만 저장된다.** n8n 화면의 "Execute workflow" 수동 실행으로는 캐시가 안 채워진다.
- `설정값` 노드(Set 노드, `assignments`): `zipPassword`·`gmailQuery`. 예산 칸(`budget`·`budgetMonth`)은 2026-09-25에 지웠다 — 예산은 앱이 `/webhook/expense-budget`로 정해 원장 `budgetConfig`에 저장한다(§1 "예산").
- 워크플로우 이름은 2026-09-25에 `지출 확인 위젯 백엔드 (뱅크샐러드·문자 -> 요약 캐시 -> 웹훅)`로 바꿨다(ID는 그대로).

> **2026-09-27부터 이 트릭은 필요 없다** — 뱅크샐러드 반영은 `POST /webhook/expense-import`(앱 버튼과 같음)로 바로 된다. 아래는 기록용.

**수동 실행 엔드포인트가 없다**(`/run`·`/execute` 전부 405). 스케줄을 즉시 돌려 캐시를 채우려면(2026-09-13·15·24에 실제로 해봄):
1. **라이브에서 현재 cron 표현식을 먼저 읽어 기록해둘 것**(`GET /api/v1/workflows/{id}`의 스케줄 노드). 문서에 적힌 값을 그대로 믿지 말 것 — 스케줄은 바뀐 적이 있다(9/24 전까지 `0 6,9,12,15,18,21 * * *`). **2026-09-24 확인값: `0 9,12,15,18,21,23 * * *`(Asia/Seoul, 노드명 `스케줄 (9·12·15·18·21·23시)`).** 되돌릴 값을 모른 채 시작하지 말 것.
2. `POST /api/v1/workflows/{id}/deactivate`
3. cron을 `* * * * *`로 바꿔 `PUT /api/v1/workflows/{id}`(네 필드만)
4. `POST /api/v1/workflows/{id}/activate`
5. 1분 이상 기다려 실행 이력 확인(`GET /api/v1/executions?workflowId=...`) — mode가 `trigger`인 새 실행이 뜨면 성공
6. **매분 실행되며 실행 기록이 쌓이니 확인되면 바로**: 2~4를 반복하되 이번엔 1번에서 기록해둔 **원래 표현식**으로 PUT
7. 마지막으로 다시 GET해서, 트릭 시작 전에 받아둔 원본과 `nodes` 전체를 `json.dumps(..., sort_keys=True)`로 비교해 **완전히 동일한지 확인**

언제 필요한가: 집계 코드를 `--apply`로 반영한 뒤 다음 스케줄이나 다음 문자를 기다리지 않고 바로 확인하고 싶을 때만. 문자 쪽 코드는 `[테스트]` 문자로 바로 확인할 수 있다(§9).

**더 가벼운 방법(요약 모양만 바뀐 경우, 2026-09-25 사용)**: 이미 원장에 저장된 문자 하나를 `/webhook/expense-sms`로 **그대로 다시 보내면** 중복이라 레코드는 안 늘고 `문자 반영` 노드가 요약을 다시 계산해 캐시한다(합계 불변 확인). 뱅크샐러드 원장을 다시 읽지는 않으므로, 엑셀 파싱·원장 교체 규칙을 바꿨을 땐 위의 cron 트릭을 쓸 것. 수집함(`smsInbox`)에 같은 원문이 한 줄 더 남는다.

CODEF 시절 기록(참고):
- `httpBasicAuth` 자격증명을 API로 만들 때 `allowedHttpRequestDomains`를 생략하면 스키마의 `if`절이 공허하게 참이 되어 `allowedDomains` 필수 오류(400)가 난다 — `allowedHttpRequestDomains: "domains"` + `allowedDomains`를 명시할 것.
- CODEF 응답은 HTTP Request 노드에서 `Converting circular structure to JSON (TLSSocket)`으로 죽어서 Code 노드의 `this.helpers.httpRequest({json:false})`로 불렀다. (지금 Gmail·OpenAI 호출은 HTTP Request 노드로 문제없이 돈다.)

---

## 6. 로직 정본은 worker — n8n은 거기서 생성 (반드시 지킬 것)

두 곳에 같은 계산 로직을 따로 두면 반드시 갈라진다(카테고리 규칙을 n8n에 손으로 복제했다가 어긋난 적이 실제로 있다). 그래서 `n8n/build_banksalad_node.py`가 `worker/src`의 `categories → normalize → banksalad → sms → aggregate → merge → marks`(의존 순서)를 `import`/`export`만 벗겨 이어 붙이고, `n8n/banksalad/*.js` 어댑터를 붙여 라이브 Code 노드 7개(`원장 갱신 · 집계`, `문자 반영`, `AI 결과 반영`, `예산 저장`, `표시 저장`, `zip 풀기`, `첨부 정보`)를 만든다. **n8n 노드 코드를 직접 고치면 다음 반영 때 덮어써진다.**

```
1. worker/src/*.js 수정
2. cd worker && npm test                           ← 전부 통과 확인
3. python3 n8n/build_banksalad_node.py             ← 검사 + 바뀔 노드 확인 (dry-run, 라이브는 읽기만)
4. python3 n8n/build_banksalad_node.py --apply     ← 라이브 반영 (반영 후 다시 읽어 일치 확인)
5. 라이브 확인: 문자 쪽은 [테스트] 문자(저장 안 함), 뱅크샐러드 쪽은 `POST /webhook/expense-import`(최신 메일을 다시 읽을 뿐이라 여러 번 불러도 안전), 요약은 GET
```

- 스크립트는 라이브에 접속하기 **전에** 생성 코드를 검사하고, 문제가 있으면 멈춘다: 벗기지 못한 `import`/`export`(한 줄짜리 import와 `export const|function|let|class`만 지원), 파일끼리 겹치는 최상위 이름(function은 문법 오류 없이 조용히 덮어써서 따로 검사), `node --check` 문법 오류.
- 검사가 **못 잡는 것**: 없어진 함수를 부르는 등 실행해야 드러나는 오류 → 5번 확인을 건너뛰지 말 것.
- `worker/src`에 새 모듈을 만들면 스크립트의 `LIB_MODULES`(와 검사용 `NODE_SOURCES`)에 의존 순서대로 추가해야 n8n에 들어간다.
- 요약 JSON은 앱과의 계약이다 — 필드를 바꾸면 iOS `Models.swift`도 같이 고친다(새 필드는 옵셔널로).

---

## 7. 함정 모음 (전부 실제로 겪은 것)

### Windows PC 시절 (세션 1~6) — 이 맥엔 해당 없음

**TLS 가로채기** — 이 PC의 망이 HTTPS를 복호화 검사한다(루트 CA `CN=Daewoong`, 자체 서명). Node는 윈도우 인증서 저장소를 안 봐서 `SELF_SIGNED_CERT_IN_CHAIN`으로 죽는다. → `node --use-system-ca`(Node 22.15+, 이 PC는 v24.15.0). `setup/package.json`의 스크립트에 이미 박아뒀으니 **`npm run step1`처럼 npm으로만 실행**할 것, `node xxx.mjs` 직접 실행 금지. **`NODE_TLS_REJECT_UNAUTHORIZED=0`은 절대 쓰지 말 것**(검증을 통째로 끄는 것, 금융 통신에 특히 위험).

> 에이전트 세션엔 `NODE_USE_SYSTEM_CA=1`이 Process 범위로 이미 들어와 있어 **에이전트가 테스트하면 성공하고 사용자 터미널에서는 실패한다.** 재현하려면 `$env:NODE_USE_SYSTEM_CA=$null`로 지우고 테스트.

**윈도우 경로** — `new URL('./.env', import.meta.url).pathname`은 윈도우에서 `/C:/...`(앞 슬래시)를 반환해 파일을 못 찾는다. 반드시 `fileURLToPath`. (셋업 스크립트 3개가 전부 이걸로 죽었던 적 있음, 지금은 수정됨.)

**Windows 컨테이너엔 Swift 컴파일러가 없다.** iOS 코드는 항상 정적 검토(중괄호 짝 등)만 가능. 실제 검증은 맥에서.

### CODEF 규약 (코드는 `_archive/codef/`, 한빈 사본은 아직 CODEF 세대 코드)

- **요청/응답 모두 URL 인코딩.** JSON을 `encodeURIComponent`해서 raw body로, 응답은 `+`→공백 치환 후 디코딩.
- **RSA는 PKCS#1 v1.5**(OAEP 아님).
- **단건이면 배열이 아니라 객체로 온다.** `toRows()`가 `res`로 시작하는 키를 가진 객체를 `[data]`로 감싼다(안 그러면 1건짜리 응답이 "0건"으로 잘못 보고됨).
- **`resCancelYN`은 코드값**: `0`정상/`1`취소/`2`부분취소/`3`거절. `3`을 지출로 잘못 셌던 버그가 있었음(수정됨). `2`는 `resCancelAmount` 차감.
- **`inquiryType`**: `0`=카드별(cardNo 필수), `1`=전체조회. 한 로그인에 카드가 여러 장이면(KB+쿠팡와우) 반드시 `1`.
- **`businessType`/`loginType` — 확정됨(가짜 자격증명으로 실측, 2026-08-27)**:
  `businessType`은 `CD`/`BK`/`ST`/`IS`(카드/은행/증권/보험), `card`/`bank` 같은 영단어는 무효(`CF-04033`).
  `loginType`은 `1`=아이디/패스워드, `0`=인증서(반대로 보내면 `CF-04009` 암호화 오류).
  `1-create-connected-id.mjs`는 이미 올바르게 변환해서 보낸다. `.env`의 `BUSINESS_TYPE_0302=card`는 **표시용 라벨**일 뿐 전송값이 아님 — 헷갈리지 말 것.
- **현대카드는 카드번호+카드비번 4자리 필수**(2025-10-30부터, 없으면 `CF-12401`). KB는 '카드소지확인' 뜰 때만 필요(`CF-12108`, 비번 **앞 2자리**). ⚠️ 카드비번 3회 오류 시 계정 잠김(`CF-12834`).
- **`CF-12800` = 아이디 오류**(비번 오류 아님, 시도 횟수 안 깎임). KB국민카드 아이디는 국민은행 아이디와 다르다 — 헷갈려서 겪음.
- 조회 가능 기간: 현대 최근 3개월, 국민 최근 12개월. 로그인 실패 제한: 국민은행 5회, 현대·KB는 분리 안 됨.
- 기관코드: 카드 KB`0301`/현대`0302`/삼성`0303`/NH`0304`/BC`0305`/신한`0306`/씨티`0307`/우리`0309`/롯데`0311`/하나`0313`. 은행 국민`0004`/기업`0003`/우리`0020`/하나`0081`/신한`0088`. 전체 표는 `developer.codef.io/products/{card,bank}/overview`(JS 렌더링이라 브라우저로 열어야 읽힘).
- **셋업 스크립트(`setup/`)는 대화형이라 자동 테스트가 안 된다.** `readline/promises`는 파이프 입력에서 **두 번째 질문부터 멈춘다**(순수 readline도 동일, 코드 문제 아님). 비밀번호 마스킹을 넣으려다 실제 터미널에서 입력이 아예 막혀 되돌린 이력이 있다 — `rl.output`을 갈아끼우면 TTY에서 키 입력을 못 받는다. **입력 경로는 손대지 말 것.** 대신 입력이 끝나면 `\x1b[2J\x1b[3J\x1b[H`로 화면·스크롤백을 지운다.
- **CODEF 자격증명 저장 방식**: 카드비번은 RSA 암호문만 `setup/.env`(`.gitignore` 적용)에 남고 평문은 안 남는다. 기관을 여러 개 등록하면 `CONNECTED_ID=`가 계속 쌓이고 파서는 마지막 것만 잡으므로 `CONNECTED_ID_<기관코드>`/`BUSINESS_TYPE_<기관코드>`를 같이 쓴다(env 파서 정규식은 숫자 허용 `[A-Z0-9_]+`). 셋업 단계의 CODEF 통신은 (Windows PC 시절) 회사 검사 장비를 통과했다 — 카드비번은 RSA로 보호되지만 connectedId·토큰·거래내역은 평문으로 보인다.
  (위 두 항목은 2026-09-24 안쪽 `CLAUDE.md`를 뱅크샐러드 기준으로 다시 쓰면서 이쪽으로 옮김 — 한빈 사본은 아직 CODEF 세대 코드라 여전히 해당될 수 있음.)

### 계좌 데이터 특유 (카드와 다름)

> 지금은 **은행 문자**에 `DEFAULT_BANK_EXCLUDES` + n8n `설정값 (문자)`의 `smsBankExcludes`(본인 이름 등)를 적용한다(`sms.js`). 아래의 `.env` `BANK_EXCLUDE_<기관코드>`·`apply_multisource.py`는 CODEF 시절 방식이고, 교훈(출금 대부분은 지출이 아님)은 그대로 유효하다.

**계좌 출금을 그대로 지출로 합치면 안 된다.** 국민은행 실측 시 출금 9,016,627원 중 **85.7%가 지출이 아니었음**: 카드대금(카드 내역과 중복, 50.3%), 본인 계좌 간 이체(35.4%), 선불 충전(1.2%). 실제 지출은 13.1%뿐. `DEFAULT_BANK_EXCLUDES`(카드 관련)는 코드 기본값이지만 **본인 이체는 자동으로 안 걸러진다** — `.env`의 `BANK_EXCLUDE_<기관코드>`(예: 본인 이름, "충전" 등)로 계좌마다 추가해야 함. `apply_multisource.py`가 이 값을 읽어 `excludePatterns`로 넘김.

계좌 적요는 가맹점명이 아니라 은행/집주인 이름 등이라 카드용 카테고리 규칙이 안 먹는다. `categories.js`에 `간편결제`(카카오페이 등, 무엇을 샀는지 적요에 안 나옴), 사람 이름 직접 매칭(예: 월세 집주인) 같은 계좌 전용 규칙이 필요했음.

### 2026-09-02 발견

> **2026-09-24 이후 아래 첫 두 항목은 해당 없음.** 스케줄은 `0 9,12,15,18,21,23 * * *`이고 노드명도 `스케줄 (9·12·15·18·21·23시)`로 맞춰졌다. 게다가 이제는 결제 문자가 들어오는 즉시 웹훅이 요약을 다시 계산하므로, "방금 쓴 돈이 안 보인다"면 스케줄 지연보다 **문자 누락·파싱 실패**(`staticData.smsInbox`의 `result`/`ignored: 이유` 확인)나 **카드·은행 문자가 안 오는 결제**(페이 머니·포인트 결제 등 — 다음 뱅크샐러드 내보내기 때 반영)를 먼저 의심할 것. 아래는 CODEF 시절 기록.

**cron 노드명·문서와 실제 스케줄이 다르다.** 노드명은 `스케줄 (매시간)`이고 `CLAUDE.md`/`dashboard.html` 푸터도 "매시간"이라 적혀 있지만, 실제 cron expression은 `0 6,9,12,15,18,21 * * *`(Asia/Seoul) — **하루 6회, 3시간 간격**(야간 21시~06시는 9시간 공백)이다. "방금 쓴 돈이 위젯에 안 보인다"는 문의가 오면 버그가 아니라 이 지연일 가능성이 가장 높다 — **마지막 실행 시각(n8n executions)과 실제 결제 시각을 대조**해서 3시간(야간 9시간) 이내면 정상.

**0건 응답도 `sourceStatus: 'ok'`다.** CODEF가 "이번 기간 거래 없음"으로 정상 응답하면 빈 배열이 오는데, 이건 진짜 API 에러(`error`)와 구분 없이 `ok`로 기록된다. 그래서 한 기관이 실제로는 뭔가 잘못돼서 0건인 건지, 정말 안 썼는지 `sourceStatus`만으론 못 가른다 — **의심되면 그 기관만 CODEF에 직접 재조회**(§9 참고)하거나 카드사 앱과 대조할 것.

**계좌 `excludePatterns`는 부분 문자열 매칭이라 의도 밖까지 잘라먹을 수 있다.** `merchant.includes(p)`(CODEF 시절 `normalizeBankRows`, 지금은 `sms.js`의 은행 문자 제외도 같은 방식)는 적요에 그 문자열이 "포함"되기만 하면 걸러낸다. 국민은행 계좌에 카드대금·본인이체 제외용으로 넣어둔 `"충전"`이, `categories.js`가 원래 지출로 잡으려 했던 "하이패스 충전"까지 같이 걸러내고 있었을 가능성이 있었다(2026-09-02 발견, `"충전"` 제거로 해소). **패턴을 추가할 땐 그 문자열이 다른 정상 거래 적요에도 우연히 들어갈 수 있는지 한 번 더 생각할 것.**

**이 맥(Mac)엔 `.n8n_creds.json`이 없다.** Windows PC 시절엔 프로젝트 루트의 `.n8n_creds.json`에 있었지만 이 맥엔 그 파일이 없다. 대신 **다른 프로젝트(`~/Documents/my-project`)의 n8n-mcp MCP 서버 설정**(`~/.claude.json` → `projects."/Users/green/Documents/my-project".mcpServers.n8n-mcp.env.N8N_API_KEY`)에 유효한 관리자 API 키가 있다(2026-09-02에 사용자가 직접 확인해줌). **이 키는 이 프로젝트 전용이 아니라 n8n 인스턴스 전체(LMS/QMS/JSM 업무 자동화 포함) 관리자 권한**이므로 다루는 김에 실수로 다른 워크플로우를 건드리지 않도록 워크플로우 ID를 매번 확인할 것.

### 2026-09-13 발견

**Claude Code 자동 모드 분류기가 n8n workflow PUT류 작업을 그때그때 막는다.** 매번 같은 종류의 작업(로컬에서 payload json 준비하는 순수 파이썬 스크립트, 네트워크 호출도 없는 것 포함)인데도 확률적으로 막힌다 — 한 번 승인받았다고 계속 허용되는 게 아니라 **막힐 때마다 사용자에게 다시 물어봐야 함**(우회 시도 금지, 문서 지침). 사용자는 이 세션에서 매번 즉시 "다시 해, 권한도 허용해줄게"로 승인해줬다. 다음 세션에서도 이 패턴을 예상하고, 막히면 뭘 하려는지 짧게 설명하고 재승인을 구할 것.

**`xcodebuild`가 이 맥에서 실제로 된다 — 다음 세션은 이걸로 검증할 것.** 이전 세션 기록들의 "컴파일 미검증" 경고는 Windows 컨테이너 얘기였다. 명령은 아래 §9 참고. Swift를 고칠 때마다 반드시 빌드해서 에러/경고 0 확인 후 사용자에게 알릴 것 — 정적 검토(중괄호 짝 등)로 넘어가지 말 것.

### 2026-09-24 발견 (세션 11)

**staticData 동시 실행 경합으로 문자 기록을 잃을 수 있다.** 스케줄 실행과 문자 웹훅 실행은 각자 시작할 때 staticData를 읽고 끝날 때 통째로 저장한다 → 스케줄이 도는 몇 초 사이에 문자가 오면 늦게 끝난 쪽이 덮어써서 그 문자 기록이 사라질 수 있다. 예전 기록엔 "다음 스케줄이 복구한다"고 적었지만 **틀렸다** — 다음 스케줄은 뱅크샐러드 파일만 다시 읽으므로, 잃은 문자는 **다음 수동 내보내기 때** 뱅크샐러드 쪽으로 메워진다. 확률이 낮아 감수 중.

**날짜 없는 현대카드 문자는 두 번 전달되면 두 번 센다.** 이 양식은 수신 시각을 시각으로 쓰기 때문에 같은 문자가 다시 오면(수동 재전송 등) 중복 판정 키가 달라진다. 다음 내보내기 때 뱅크샐러드와 짝지어지며 정리된다. 테스트로 문자를 보낼 땐 반드시 `[테스트]`를 넣을 것.

**테스트는 현재 시각에 기대면 안 된다.** worker 테스트 5개가 9월 1일부터 깨진 원인은 로직이 아니라, 8월로 고정된 테스트 데이터를 현재 시각 기준 "이번 달"로 거르는 코드였다(CODEF 경로, 지금은 보관). 살아 있는 테스트는 시계를 연말·연초로 돌려도 통과하는 것을 확인했다 — 새 테스트도 `now`/`receivedAt`을 넘길 것.

**반영 스크립트 검사는 실행 오류까지는 못 잡는다.** 문법·중복·import 잔여는 잡지만, 없어진 함수를 부르는 것처럼 실행해야 드러나는 오류는 못 잡는다. `--apply` 뒤엔 `[테스트]` 문자와 다음 스케줄 결과로 확인할 것.

**staticData에 옛 스케줄 노드 이름의 키(`node:스케줄 (매시간)`)가 남아 있다.** 노드 이름을 바꿀 때 남은 찌꺼기로 해는 없다.

### 2026-09-25 발견 (세션 13)

- **카테고리 색 충돌**: 색이 8개뿐인데 해시로만 고르면 큰 카테고리끼리 같은 색이 나온다(도넛에서 주거/공과금·쇼핑이 둘 다 빨강). 자주 나오는 8개는 `CategoryPalette.fixed`(Swift)·`FIXED_CAT_COLORS`(preflight.html)로 고정 — 둘을 같이 고칠 것.
- **PG 이름 가맹점**: 뱅크샐러드는 간편결제 일부를 가맹점 대신 결제대행사 이름으로 준다("NHNKCP", "토스페이먼츠 주식회사", "KCP_결제"). `categorize()`는 PG 이름을 떼고 보고, 뱅크샐러드 대분류가 '금융'·'간편결제'일 때만 '기타'로 둔다 — "KCP_결제" 환불은 대분류 '쇼핑'이 맞아서 그대로 둔다(바꾸면 원래 구매와 환불이 다른 카테고리로 갈라짐).
- **'자동이체' 키워드**: IoT 요금(ktIOT자동이체)이 '이체/송금' 규칙에 먼저 걸렸다 → PRIORITY_RULES에서 '통신'으로.
- **뱅크샐러드 외화 행은 건너뛴다**(`banksalad.js`, 9/1~24 파일엔 0건). 해외결제는 문자 추정액이 남고(`merge.js` — 짝 없는 추정액은 유지), 뱅크샐러드가 원화 행을 주면 ±10일·이름 겹침/금액 5%로 짝지어 추정액을 뺀다. 금액만 5% 이내로 맞는 다른 결제와 짝이 될 수 있으니 첫 해외결제가 뱅크샐러드에 반영될 때 합계를 한 번 볼 것.
- **예산이 0이면 새 디자인의 예산 요소(막대·목표선·"여유" 한 단어)가 전부 숨는다** — 9/25 전까지 라이브 예산은 0이었다.
- **시뮬레이터 도구**: `xcode-select -p`가 Xcode를 가리켜도 명시 선택(`/var/db/xcode_select_link`)이 없으면 Claude Code iOS 시뮬레이터 도구가 거부한다 — `sudo xcode-select -s …` 필요. 그 전에도 `simctl`로는 된다(§9).

### 웹 서빙 관련

**Artifact로는 게시할 수 없다.** Artifact CSP가 외부 호스트 `fetch`를 차단(Google Fonts만 예외) — 게시하면 데모 화면만 보이는 껍데기가 됨. 그래서 n8n이 페이지까지 서빙.

**`preflight.html`은 원래 Artifact 본문 조각이었다**(`doctype`·`viewport` 없음) — 그대로 열면 아이폰에서 980px 기준으로 축소되고 글자가 깨져 보였다. 2026-09-13에 완전한 HTML 문서로 고쳐서 지금은 파일째 아이폰 사파리로 열면 된다(예전 서빙용 `update_page.py`는 필요 없고 남아 있지도 않다). `dashboard.html`은 처음부터 완전한 문서.

---

## 8. 검토했지만 채택 안 한 대안 (재검토 불필요)

- **오픈뱅킹/마이데이터 정식 API** — 이용기관 등록이 법인/인가사업자 전용. 개인 불가.
- **네이버페이/토스 등 마이데이터 앱** — 소비자로서 조회는 되지만 데이터를 앱 밖으로 못 꺼냄. 위젯에 못 씀.
- ~~**카드 승인 문자 iOS 단축어 파싱**~~ → **2026-09-24 채택으로 번복**(약점인 소급 불가·누락 복구 불가를 뱅크샐러드 내보내기가 메운다). 당시 판단: 자격증명이 전혀 안 필요하다는 장점은 있으나, **소급 조회 불가**(설정한 날부터 0원 시작) + **놓치면 복구 불가**(흘러가는 스트림)가 치명적. "실시간이 아니다"라는 불만이 나오면 이게 답이지만, 하이브리드(카드 하나는 문자, 나머지는 CODEF)로 가는 게 나음. 서버에 `POST /ingest` 추가하는 구조로 설계는 돼 있으나 미구현.
- **Cloudflare Worker 정식 배포** — 사용자가 n8n(자기 Railway 인스턴스)을 선택함. Worker 진입점·설정은 `_archive/codef/`에 보관, `worker/src`는 로직 정본으로 계속 쓴다.
- **로그인/회원가입 화면** — 혼자 쓰는 도구라 불필요하고, 제대로 만들려면 과합니다. API 토큰이 이미 그 역할.
- **App Group(iOS)** — 유료 Apple 개발자 계정($99/년)에서만 가능(사용자가 2026-08-28 가입 → 이제 가능, 미적용 — §2). 무료 계정 대응을 위해 `Config.swift`에 기본값을 두는 방식으로 우회(`SharedStore`가 App Group 있으면 쓰고 없으면 각자 저장+Config 기본값).
- **Vercel Hobby** — cron이 하루 1회 제한이라 탈락, Cloudflare Workers/n8n 채택 이유 중 하나.
- **Google Sheets 원장** — 사용자가 n8n 내부 저장(`$getWorkflowStaticData`)을 선택(2026-09-24).
- **zip 해제용 보조 서비스(Railway)** — ZipCrypto를 Code 노드에서 순수 JS로 풀 수 있어 불필요(2026-09-24). Railway 방침상 새 서비스·새 n8n은 만들지 않는다.
- **n8n 기본 Gmail 노드** — 쓰기 권한까지 요구해서 HTTP Request 노드로 Gmail API를 직접 호출(scope `gmail.readonly`만).

---

## 9. 다음 세션 시작하는 법

```bash
cd worker && npm test                        # 91개 전부 통과가 정상
python3 n8n/build_banksalad_node.py          # 검사 통과 + "바뀌는 노드: 없음"이면 저장소 = 라이브
```

Swift를 고쳤으면 반드시 실제로 컴파일한다(`Secrets.swift`가 있어야 빌드됨 — 없으면 `Secrets.swift.example` 복사):
```bash
cd ExpenseWidget
xcodebuild build -project ExpenseWidget.xcodeproj -scheme ExpenseWidget \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO 2>&1 | tail -5
```
`** BUILD SUCCEEDED **`만 보면 된다.

시뮬레이터에서 실제 데이터로 화면 보기(`simctl`만으로 됨 — Claude Code 시뮬레이터 패널은 `sudo xcode-select -s …`가 먼저 필요):
```bash
DEV=$(xcrun simctl list devices available | awk -F'[()]' '/iPhone 17 Pro \(/{print $2; exit}')   # iOS 26.5 기기
xcrun simctl boot $DEV
xcodebuild build -project ExpenseWidget.xcodeproj -scheme ExpenseWidget -destination "platform=iOS Simulator,id=$DEV" -derivedDataPath /tmp/ew-dd
xcrun simctl install $DEV /tmp/ew-dd/Build/Products/Debug-iphonesimulator/ExpenseWidget.app
# (내보내기 알림은 없앴으니 알림 허용 창은 더 안 뜬다) SIMCTL_CHILD_OPEN_SHEET=categories|deposits|fixed|settings|budget: 시트를 바로 열기, SIMCTL_CHILD_OPEN_PICKER=1: 고정비 고르기 목록까지 펼침(DEBUG 빌드 전용)
SIMCTL_CHILD_OPEN_SHEET=categories xcrun simctl launch --terminate-running-process $DEV com.kimilseop.ExpenseWidget
xcrun simctl io $DEV screenshot shot.png        # 다크 모드: xcrun simctl ui $DEV appearance dark
```

라이브 확인(토큰은 파일에서 읽어 쓰고 화면에 찍지 않는다):
```bash
TOKEN=$(sed -n 's/.*apiToken = "\(.*\)".*/\1/p' ExpenseWidget/ExpenseWidget/Secrets.swift)
curl -H "Authorization: Bearer $TOKEN" https://n8n-production-66d8.up.railway.app/webhook/expense-summary

# 문자 파싱 확인 — [테스트]가 들어 있으면 저장하지 않고 결과(totalIfSaved 포함)만 돌려준다.
# 규칙으로 못 읽는 양식이면 AI 호출(유료)이 생기니 실제 양식을 쓸 것.
curl -X POST -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  --data '{"text":"[Web발신]\n[테스트]\n[현대카드] 승인\n1234 김*섭님\n09/24 22:41\n14,000원 일시불\n루나아시아"}' \
  https://n8n-production-66d8.up.railway.app/webhook/expense-sms
```

### "안 보인다·이상하다" 류 문의 진단하는 법

1. **요약부터**: `exportedAt`(마지막 뱅크샐러드 내보내기)·`stale`·`sourceStatus`·`updatedAtKst`.
2. **실행 이력**: `GET /api/v1/executions?workflowId=sF4JFPmt1xsTkSEE&limit=50` — mode `trigger`=스케줄, `webhook`=요약·문자. 실패한 실행이 있으면 `GET /api/v1/executions/<id>?includeData=true`로 노드별 오류 확인.
3. **원장·문자 수집함**: `GET /api/v1/workflows/sF4JFPmt1xsTkSEE`의 `staticData.global` — `ledger`(`records`=뱅크샐러드, `smsRecords`=문자, `lastFile`·`lastRange`·`exportedAt`), `smsInbox`(최근 200개 원문과 `result`: parsed / parsed-ai / ignored: 이유), `cachedSummary`, `fxCache`.
4. **특정 문자 양식**은 위의 `[테스트]` 문자로 파싱 결과를 본다.

실거래 내역·집주인 이름·계좌 정보가 섞여 있으니 조회 결과는 필요한 필드만 뽑아 보고, 번호류는 가릴 것(2026-09-02 세션에 카드번호를 그대로 출력한 적이 있다).

작업을 마치면 이 문서의 **§1(지금 상태)**과 **§2(다음에 할 일)**를 갱신하고, 한 일은 `HISTORY.md` 맨 위에 적는다.
