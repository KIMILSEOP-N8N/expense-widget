# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

**김일섭 개인의 지출 확인 위젯** — 아이폰 앱·위젯 + n8n 백엔드. 업무 프로젝트(QMS·LMS)와 무관한 개인 유틸리티다. 이 폴더 전체가 git 저장소다(GitHub 비공개 `KIMILSEOP-N8N/expense-widget`, 2026-11-25부터 — 그전엔 `ExpenseWidget/`만 git이었다).

데이터 흐름 전체 그림과 명령어(테스트·n8n 동기화·`xcodebuild`)는 상위 워크스페이스의 `~/Desktop/expensewidget/CLAUDE.md`에 있다(이 폴더에서 작업하면 같이 로드된다). 이 파일은 **코드를 고칠 때 필요한 모듈별 규칙과 사용자 결정**을 다룬다. 현재 상태는 `HANDOFF.md`, 날짜별 작업 기록은 `HISTORY.md`.

## 작업 방식 (사용자 선호)

- 새 화면·기능은 **`preflight.html` 목업으로 먼저 보여주고**, 사용자가 확정하면 Swift로 옮긴 뒤 **여러 건을 모아서 배포**한다(2026-09-13 사용자 요청). `preflight.html`은 서버 주소·토큰을 넣으면 실제 요약 데이터로 위젯 세 크기와 앱 화면을 그리는 단일 HTML이고, 아이폰 사파리에서 바로 열 수 있는 완전한 문서다.
- 사용자는 개발이 처음이다. 안내는 클릭 단위로 하고, 비용이 드는 것은 미리 말하고, 못 하는 것·불확실한 것은 분명히 구분해서 말한다.
- 계산 규칙을 고쳤다면 `worker/src` 수정 → `npm test` → n8n 동기화 → 라이브 응답 확인까지 해야 끝난 것이다. 로컬만 고치면 실제 앱에는 아무것도 안 바뀐다.

## 사용자가 정한 규칙 — 코드에 박혀 있으니 "버그"로 보고 되돌리지 말 것

- 페이코로 결제한 **구내식당(내용에 "대웅제약점")은 회사 복지포인트라 지출에서 뺀다**(`banksalad.js`의 `BANKSALAD_EXCLUDES`). 같은 페이코라도 다른 가게는 지출이다.
- **네이버페이 포인트 결제는 지출로 센다.**
- **해외결제도 반영**하고, 원화 금액이 없으면 **당일 환율**로 환산한 추정액을 쓴다.
- **Railway(이 프로젝트의 n8n 호스팅비)도 고정비로 센다.**
- 위젯 숫자(`widgetTotal`)는 주거/공과금(월세·관리비)을 뺀 값이고, 앱의 `total`은 전체다(`aggregate.js`의 `WIDGET_EXCLUDE_CATEGORIES`).
- **예산은 사용자가 앱 설정 화면에서 매달 정하고, 매달 1일(KST)에 자동으로 초기화된다**(2026-09-25 "앱에서 설정, 매달 자동 리셋"). 앱 → `POST /webhook/expense-budget` → `budgetConfigFromApp`이 보낸 달을 `budgetMonth`로 붙여 원장에 저장 → `budgetFor`가 다른 달엔 0. 예산이 없는 달엔 요약 카드에 「이번 달 예산 설정」 버튼이 뜬다. Claude가 달마다 물어볼 필요는 없다. 상한 1억원(`BUDGET_MAX`, 앱 `SettingsScreen.budgetMax`와 같게).
- 카카오페이 머니 **송금**('이체/송금')은 지금처럼 지출로 센다 — 뺄지 사용자가 아직 정하지 않았다.
- **친구 몫까지 계산하고 돌려받은 돈은, 앱 「받은 돈」(↙︎)에서 사용자가 체크한 입금만 지출에서 뺀다**(2026-09-27). 자동으로 빼지 않는다 — 환불 같은 입금도 목록에 같이 뜨기 때문. 단 **월급(보낸 사람에 '페이지원', 주식회사 페이지원)은 목록에서 아예 뺀다**(`aggregate.js` `DEPOSIT_EXCLUDES`, 2026-09-27 사용자 요청) — 돌려받은 돈일 수 없는 정기 입금이 더 생기면 여기에 추가. 뺀 돈은 원래 결제의 카테고리가 아니라 **`'돌려받은 돈'` 카테고리 줄로 따로**(`RETURNED_CATEGORY`, 음수 내역) — 사용자가 고른 방식.
- **지출이 아닌 결제는 사용자가 직접 뺀다**(2026-11-25 "애매한 건들은 수동으로 뺄 수 있게"): 거래 한 줄을 길게 눌러 「지출에서 빼기」 → `POST /webhook/expense-marks` `{"type":"excluded","tx":{date,time,amount,merchant},"on"}` → 원장 `excludedMarks`(400일, 500건까지). `aggregate.js` `matchExcluded`가 금액 같고 ±1일인 결제 하나를 합계·카테고리·캘린더·고정비에서 빼고 요약의 `excluded`·`excludedTotal`로 따로 보낸다(앱 최근 내역 맨 아래 「지출에서 뺀 내역」에서 되돌리기). 내 다른 계좌로 옮긴 돈·빌려준 돈처럼 규칙으로 가르기 애매한 출금용 — 자동 규칙을 늘리기보다 이걸 쓴다.
- **계좌 출금 문자 중 지출이 아닌 것은 자동으로 거른다**(2026-11-26): 뱅크샐러드의 출금 이체(카드대금·내 계좌끼리·다른 계좌로 보낸 돈 → `ledger.transfersOut`, 70일)와 금액 같고 ±1일, 또는 카드대금 안내 문자(`sms.js` `cardBill` → `ledger.cardBills`)와 금액 같고 ±31일이면 `merge.js` `dropNonSpending`이 뺀다. 계좌 출금 문자는 받는 쪽 이름 없이 "출금"으로만 오기도 해서(KB 카드대금) 이름으로는 못 가른다.
- **카테고리는 사용자가 직접 바꿀 수 있다**(2026-11-26): 거래 길게 누르기 → 「카테고리 바꾸기」 → `POST /webhook/expense-marks` `{"type":"category","merchant","category","on"}` → 원장 `categoryRules`(300곳까지). `aggregate.js`가 `merchantKey`가 같은 결제를 규칙·뱅크샐러드 분류보다 먼저 그 카테고리로(`categoryByUser: true`), 지난 달·앞으로도. 고를 수 있는 이름은 `categories.js` `CATEGORY_OPTIONS`(요약 `categoryOptions`로 앱에 보냄). 특정 가게 하나는 이걸로, 같은 종류 가게들 전체는 `CATEGORY_RULES` 키워드로.
- **이번 달 계획**(2026-12-01, `worker/src/plan.js` `buildPlan` → 이번 달 요약의 `plan`, 앱 오른쪽 위 📅 `PlanScreen`): 지난 끝난 달(최대 6개월)의 패턴으로 예산을 날짜별·항목별로 나눈다. 예산 없으면 최근 3개월 평균 90%를 제안, 고정비는 지난달 나간 날에, 큰 결제(상위 5%·최소 10만원)와 주거비는 하루 계획 대신 예비비(지난 달들 큰 지출 월평균, 남는 돈의 10~35%), 나머지는 요일×시기(1–10/11–20/21–말) 가중치로 날짜에, 하루 항목은 그 요일에 네 번 중 한 번 이상 쓴 카테고리의 중간 금액·자주 간 가게. 매 요청마다 어제까지 쓴 생활비를 빼고 오늘~말일을 다시 나눈다(`planned`; 처음 계획은 `base`). **정한 예산에 정확히 맞춘다**(사용자 요청): 고정비 + 예비비 + `base` 합 = 예산, `planned` 합 = 남은 생활비, 하루 `items` 합 = 그날 계획(`splitExact` — 반올림 차이는 가장 큰 몫에). 예산 < 고정비 등은 `warnings`로 앱에 띄운다. 큰 결제의 환불도 예비비 쪽(생활비 아님), 예정일 지난 안 나간 고정비는 오늘 카드로(`overdue`), `daily`(계획·평소·남은 날 하루)는 앱의 "37% 줄이기"와 메인 「오늘 쓸 돈」에 쓰인다. 예산을 안 정했으면 계획 화면 버튼으로 제안 금액을 그대로 예산으로 저장할 수 있다. **결제 직후 알림**(2026-12-01): `POST /webhook/expense-sms` 응답의 `notice`(`plan.js` `paymentNotice` — "가게 금액 · 오늘 N 남음/넘음 · 이번 달 생활비 N 남음 또는 내일부터 하루 N", 큰 결제는 예비비, 고정비는 이름, 계획이 없으면 예산·합계; 입금은 `depositNotice`)를 아이폰 단축어가 「사전 값 가져오기 notice → 만약 값이 있음 → 알림 보기」로 띄운다. `[테스트]` 문자 응답에도 `notice`가 붙는다. 계산이 실패해도 요약은 나가게 try. 상수(비율)는 사용자가 "기본값은 네가 정해"라고 해서 Claude가 정함.
- **데이터 점검**(2026-11-26): 요약에 `health`(`merge.js` `checkHealth` — 수집함에선 읽혔는데 기록에 없는 문자 `lostSms`, 최근 35일 가게 이름 못 읽은 문자 `oddMerchants`, `issues` 문구) — 어댑터가 `summarizeLedger(…, { inbox: sd.smsInbox })`로 넘길 때만. 앱 메인에 「점검: …」. 같은 줄 합치기는 문자에만(뱅크샐러드의 같은 줄 두 개는 두 번 결제), 결제 한 건은 고정비 한 항목에만(`claimed`), 카테고리 규칙은 가게 이름 + 바꾼 그 결제(`tx`)로.
- **지출 기록 백업**(2026-11-26): 맥 LaunchAgent `com.kimilseop.expense-backup`이 매일 21:00 `backup/backup_ledger.py`(실행용 사본 `~/.local/share/expense-backup/`)로 라이브 staticData의 `ledger`·`smsInbox`를 읽어 비공개 GitHub `KIMILSEOP-N8N/expense-widget-backup`(로컬 `~/expense-widget-backup`)에 바뀐 날만 커밋·푸시. 스크립트를 고치면 `backup/install_launchagent.sh`를 다시 돌려 사본을 갱신. 로그 `~/Library/Logs/expense-backup.log`. 서버 기록이 비면 덮어쓰지 않고 멈춘다.
- 뱅크샐러드가 '이체'로 준 계좌 출금 중 **받는 쪽이 고정비 키워드(집주인·관리비)에 걸리면 지출로 센다**(`banksalad.js` `isFixedTransfer`, 2026-11-25 — 10월 월세·관리비가 뱅크샐러드 기록에서 빠져 있었음).
- **고정비는 앱 「지출 내역에서 고르기」로 직접 추가할 수 있고, 가게 이름으로 매달 반복된다**(2026-09-27 "매달 반복"). `FIXED_EXPENSES`에 이미 걸리는 결제는 추가를 거절한다(두 번 세지 않게).

## 모듈별 규칙 (`worker/src`)

### `banksalad.js` — 뱅크샐러드 엑셀 → 레코드

- 열: `날짜`(엑셀 일련번호)·`시간`(하루 분수)·`타입`(지출/이체)·`대분류`·`소분류`·`내용`·`금액`·`화폐`·`결제수단`. 금액은 **지출이 음수, 취소·환불이 양수**로 온다 → 뒤집어서 지출은 양수, 취소는 음수 레코드로 만든다.
- **계좌에서 내 지갑으로 옮긴 충전은 `지출`이어도 뺀다**(`BANK_CHARGE` = 내용에 '트래블월렛'·'트래블로그'·'페이/머니/포인트 충전', 결제수단이 계좌일 때만 — `skipped.charge`. 처음엔 '충전' 전체로 걸었다가 하이패스 충전까지 빠질 수 있어 같은 날 좁힘). 토스페이 충전은 그 돈으로 산 것이 '토스 간편결제'로 따로 와서 두 번 세게 되고, 트래블월렛은 외화 충전(환전)이다. 2026-09-27 사용자가 "7월이 600 넘을 리 없다"고 해서 확인 → 7월 6,596,721 → 5,348,947원. 트래블월렛 돈으로 해외에서 쓴 건 뱅크샐러드에 따로 안 잡혀서 결과적으로 안 세진다(사용자 판단: 7월이 600을 넘으면 안 됨). 카드로 산 충전(스타벅스_충전)·계좌의 '티머니'·하이패스 충전은 지출로 남긴다.
- `kind`는 결제수단으로 정한다: '카드' → `card`, '통장·예금·계좌' → `bank`, 그 외 `pay`. ⚠ `aggregate.js`는 `card`가 아니면 전부 `bankTotal`에 넣으므로 `pay`가 은행 합계에 섞인다.
- `categorize()`가 '기타'를 주면 뱅크샐러드 `대분류`로 대신한다(겹치는 이름은 `BANKSALAD_CATEGORY_MAP`으로 맞춤).
- 지출이 아닌 행 중 들어온 돈은 `deposits`로 따로 돌려준다(`depositOf`): `타입=수입`·`타입=이체`의 양수 행. 돌려받은 돈일 수 없는 것은 **버리지 않고 `excludeReason`을 붙인다** — '충전'(내용에 충전, 또는 페이 결제수단의 '내계좌이체' = 계좌→페이 충전의 페이 쪽 "김*섭"), '내 계좌끼리'(계좌의 '내계좌이체'), '자산 등록'(내용 '자산 추가', 보증금 같은 자산 등록). 요약에서 `hiddenDeposits`로 가서 앱 받은 돈 화면 맨 아래 「숨긴 입금」에 이유와 함께 접혀 보인다 — **규칙이 틀려도 조용히 사라지지 않게**(2026-09-27 카카오페이 송금이 조용히 사라진 뒤 사용자와 정함). 새 제외 규칙도 버리지 말고 이유를 붙일 것. 예외는 월급(`aggregate.js` `DEPOSIT_EXCLUDES`)과 **월급을 내 다른 계좌로 옮긴 것**(같은 금액의 '내 계좌끼리', 월급 날~3일 뒤 — `isMovedSalary`)뿐 — 사용자가 숨긴 입금에도 안 보이게 해 달라고 함. **친구가 카카오페이로 보낸 돈은 `이체 · 대분류 이체 · 카카오페이 머니 · 이*규`로 온다** — 그래서 페이 쪽 이체도 남긴다(처음엔 "페이 쪽 이체=충전"으로 보고 뺐다가 2026-09-27 실제 파일을 보고 고침). 실제 파일 모양은 불러오기 실행 기록(`GET /api/v1/executions/<id>?includeData=true`의 `엑셀 읽기` 출력)에서 볼 수 있다.
- 조회 기간은 첨부 파일명(`김일섭님_시작일~종료일.zip`)에서, 내보낸 시각은 메일 제목에서 읽는다 — 뱅크샐러드가 이름 형식을 바꾸면 여기부터 깨진다.

### `sms.js` — 결제 문자 → 레코드

- 줄 번호가 아니라 **줄 모양**(금액·날짜·이름 꼴)으로 읽는다. 현대카드는 2026년에만 양식을 세 번 바꿨고 날짜 없는 양식도 있다 — 그럴 땐 수신 시각을 쓰고 `timeEstimated: true`.
- 누적·잔액·잔여한도 줄을 결제액으로 읽지 않는다. 취소는 음수, 연말 문자가 연초에 오면 작년 날짜로 본다.
- **발신처 조건**: 카드 문자는 `현대|국민|KB`, 은행 문자는 `[KB]|KB|국민`이 없으면 버린다(다른 회사 이름으로 "승인"을 흉내 낸 스팸 차단). **새 카드사·은행을 쓰게 되면 이 조건부터 넓혀야** 그 문자가 반영된다.
- 광고·안내(인증번호·결제예정·명세서·이벤트·대출·배송 등)는 버린다. 버린 문자도 원문은 `staticData.smsInbox`(최근 200개)에 이유와 함께 남는다 — "문자가 반영 안 됐다"는 조사의 출발점.
- 국민은행 **입금** 문자는 `{kind:'deposit', record}`로 돌려준다(지출 아님 → `ledger.smsDeposits`). 줄이 정확히 "입금" 또는 "입금 50,000원"일 때만 — "무통장 입금 안내" 같은 문구는 버린다. 설정한 본인 이름(`smsBankExcludes`)으로 들어온 입금은 `excludeReason: '내 계좌끼리'`(숨긴 입금). AI 보완은 입금을 다루지 않는다.
- 원화 없는 해외승인은 `{kind:'needsFx'}`를 돌려주고, n8n 쪽(`n8n/banksalad/sms-common.js`)이 당일 환율을 받아(`open.er-api.com`, 실패 시 `api.frankfurter.dev`, 하루 단위 캐시) 추정 원화 레코드(`estimated`)를 만든다.
- 규칙이 형식을 못 알아본 문자(`retryable: true`)만 OpenAI(`gpt-4o-mini`)로 보낸다. 결과는 `applyAiResult`가 검증한다: 금액이 원문 숫자에 실제로 있어야 인정(지어내기 방지), 2천만원 초과 거부, 가맹점이 원문에 없으면 "가맹점 미상", 카드/은행 구분과 본인이체 제외는 코드가 정한다. **AI가 없는 지출을 만들어내지 못하게 막는 장치이니 이 검증을 약하게 만들지 말 것.**

### `merge.js` — 뱅크샐러드 원장 + 문자 원장

기본 규칙(내보내기 기간 안은 뱅크샐러드 우선, 금액·날짜±1일로 짝짓기, 24시간 동기화 지연 허용)은 상위 CLAUDE.md 참고. 그 밖에:

- 해외결제 추정액은 ±10일 안에서 가게 이름이 겹치거나 금액이 5% 이내면 짝으로 본다(카드사 매입 지연·환율 차).
- 내보낸 시각 이전의 은행 문자 중 페이 충전(`카카오페이|네이버페이|토스|페이코|충전`)은 짝이 없어도 버린다 — 뱅크샐러드는 충전을 이체로 빼고 결제를 따로 보여줘서 금액이 안 맞는다(예: 충전 64,290원 vs 결제 69,000원).
- `dedupeCardBankSms`: 같은 금액·같은 날·5분 안의 카드 문자와 은행 문자는 은행 쪽을 버린다(체크카드 이중 수신 대비).
- `mergeDeposits`: 들어온 돈도 같은 규칙(기간 안은 뱅크샐러드 입금 우선, 금액·날짜±1일로 문자 입금과 짝짓기, 24시간 지연 허용).
- `stale`은 뱅크샐러드 내보내기가 **7일 넘게 없을 때** true가 되어 위젯에 ⚠가 뜬다 — 문자가 매일 채워주므로 기준을 넉넉히 뒀다.

### `categories.js` · `aggregate.js`

분류 우선순위(`PRIORITY_RULES`)·PG 이름 처리·고정비 매칭과 예상 금액(지난달 실제 결제액)은 상위 CLAUDE.md 참고. IoT 요금(ktIOT자동이체)은 '자동이체' 키워드 때문에 '이체/송금'으로 가던 것을 PRIORITY_RULES에서 '통신'으로 잡는다. 다른 가게까지 삼키는 이름(예: '대웅제약' → '투썸플레이스대웅제약사옥점'·구내식당 '대웅제약점')은 키워드가 아니라 **정확히 같은 이름 규칙** `EXACT_MERCHANT_RULES`(NFKC·공백 제거·대문자 비교)에 넣는다 — 이건 `aggregate.js`가 요약 계산 때도 적용해서(`exactCategory`) 이미 저장된 뱅크샐러드 기록의 옛 카테고리보다 앞선다(키워드 규칙은 저장 때만 적용되어 다시 불러와야 바뀜). 고정비 목록(`FIXED_EXPENSES`)은 사용자와 실제 결제내역을 보며 한 항목씩 확인해 넣은 것이므로, 목록을 바꿀 때는 먼저 사용자에게 확인한다. 키워드가 결제수단 이름뿐인 항목(예: 카카오페이로 내는 핸드폰 요금)은 `amountMin`/`amountMax`로 금액 범위를 걸어 다른 결제와 구분한다.

- 받은 돈: `buildSummary`의 `opts.deposits`(이번 달만 목록에) + `opts.returnedMarks` → `matchReturned`가 표시 하나를 입금 하나에 붙인다(금액 같고 날짜 ±1일, 같은 날·같은 이름 우선). 체크된 입금은 `kind:'returned'`·`origin:'returned'` 음수 내역으로 `transactions`·`byCategory`·`byDay`·`total`·`widgetTotal`에 들어가고, `bySource`·`cardTotal`·`bankTotal`·`transactionCount`에는 안 들어간다. 요약에 `deposits`(id·returned 포함)·`hiddenDeposits`(+`reason`)·`returnedTotal`이 붙는다. 숨긴 입금도 체크할 수 있다(같은 `matchReturned`).
- 직접 추가한 고정비: `opts.fixedRules`([{merchant, amount}]) — `merchantKey`(NFKC·대문자·기호 제거)가 **같은** 결제만(포함 관계 아님 — '쿠팡'을 골라도 '쿠팡이츠'는 안 잡힘). 항목에 `manual: true`, 결제된 항목은 `merchant`(그 결제의 가게 이름, 앱 고르기 목록에서 이미 잡힌 결제를 빼는 데 씀).

- 월별(2026-09-27): `summarizeLedger(ledger, {month})` — 달마다 `buildSummary`를 그 달 말 시점(`monthEnd`)으로 돌려 `monthlyTotals`를 만든다(1년치 1,560건에서 18ms). 지난 달 요약은 예산 0(`budgetFor`가 다른 달이면 0), `pastMonth: true`. **이달 예상(`projectedMonth`)** 은 (합계 − 나간 고정비) ÷ 지난 날수 × 이달 날수 + 고정비 전체.

### `marks.js` — 앱에서 체크한 표시 저장

`applyMark(ledger, body)`: `{"type":"returned","deposit":{date,time,amount,merchant},"on"}` / `{"type":"fixed","merchant","amount","on"}`를 검사해 `ledger.returnedMarks`·`ledger.fixedRules`를 고친다. 받은 돈 해제는 똑같은 표시가 없으면 금액 같고 ±1일인 표시 하나를 푼다(문자→뱅크샐러드로 입금 정보가 바뀐 경우). 표시는 원장과 같은 400일(`MARK_KEEP_DAYS`), 고정비 규칙은 30개까지.

## n8n 쪽에서 알아둘 것

- **뱅크샐러드는 앱 버튼으로만 읽는다**(2026-09-27): `불러오기 웹훅`(POST `expense-import`) → `설정값 (불러오기)`[apiToken] → `불러오기 인증 확인` → 기존 `설정값` → 메일 검색 … → `원장 갱신 · 집계` → `앱에서 불렀나?`(IF `$json.viaApp`) → `불러오기 응답`. `ledger-adapter.js`가 `$('불러오기 웹훅')`을 try로 읽어 앱에서 시작했는지(`viaApp`) 알아낸다 — 스케줄로 돌았을 때 응답 노드를 타지 않게. 메일 검색은 `maxResults=1`이라 새 메일이 아직 없으면 지난 파일을 다시 읽고 `importResult.changed:false`를 돌려준다. 중간 노드가 실패(Gmail 토큰 만료·zip 비밀번호)하면 응답 노드까지 못 가서 n8n이 500을 돌려준다 — 앱엔 "불러오지 못했어요 …"로 뜬다.
- 노드 코드는 생성물이다. 계산과 무관한 n8n 전용 입출력만 `n8n/banksalad/`에 있다: `zip-decrypt.js`, `attachment-info.js`, `ledger-adapter.js`, `sms-adapter.js`, `ai-adapter.js`, `budget-adapter.js`, `marks-adapter.js`, `summary-adapter.js`(요약 GET — 원장에서 다시 계산), 공통 `sms-common.js`.
- Gmail은 기본 Gmail 노드가 아니라 **HTTP Request 노드로 Gmail API를 직접 호출**한다(기본 노드는 쓰기 권한까지 요구 — 자격증명 scope는 `gmail.readonly`만). 구글 OAuth 앱은 7일 만료를 피하려고 프로덕션 게시 상태이며, 그 브랜딩 안내 페이지를 서빙하는 워크플로우 `MSozFceWznlysCNY`는 **켜 둬야 한다**.
- 암호 zip은 ZipCrypto라 Code 노드에서 순수 JS로 풀고 **암호 없는 zip으로 다시 싸서** Compression → Extract From File(xlsx)로 넘긴다. xlsx를 Compression 노드에 바로 넣으면 zip으로 인식하지 못해 빈 출력이 나온다.
- 원장·캐시는 `$getWorkflowStaticData('global')`에 있다: `ledger`(`records`=뱅크샐러드, `smsRecords`=문자, `lastFile`·`lastRange`·`exportedAt`, `budgetConfig`=앱에서 정한 예산 `{budget, budgetMonth, setAt, source:"app"}` — `예산 저장` 노드만 쓰고, 불러오기·문자 노드는 읽기만 한다, `deposits`=뱅크샐러드 입금·`smsDeposits`=입금 문자(「받은 돈」 목록), `returnedMarks`·`fixedRules`=앱에서 체크한 표시 — `표시 저장` 노드만 쓴다), `cachedSummary`(이제 요약 GET은 이걸 안 읽고 원장에서 다시 계산한다 — 쓰는 곳만 남음), `smsInbox`, `fxCache`. 예산·표시 저장이 불러오기 실행과 겹치면 staticData 경합으로 예산 변경이 되돌려질 수 있다(아래 경합과 같은 한계 — 그러면 앱에서 다시 저장). staticData는 **프로덕션 실행(웹훅·스케줄)에서만 저장**된다 — 에디터에서 수동 실행하면 남지 않는다.
- 불러오기 실행(1~2초) 도중 문자가 오면 둘이 staticData를 덮어쓸 수 있어 그 문자 기록을 잃을 수 있다. **다음 불러오기가 복구해주지 않는다**(뱅크샐러드 파일만 다시 읽는다) — 잃은 문자는 **다음 수동 내보내기 때** 뱅크샐러드 쪽으로 메워진다. 확률이 낮아 감수 중(HANDOFF §7).
- 비밀값 위치(값은 문서·채팅에 적지 않는다): zip 비밀번호는 `설정값` 노드의 `zipPassword`, OpenAI는 n8n 자격증명 `OpenAI API`(사용자가 업무용 키를 쓰기로 함), Gmail은 자격증명 `Google account`.

## 비밀값·개인정보

- **비밀값(zip 비밀번호, API 토큰, 금융 비밀번호)을 채팅에 붙여넣게 하지 말 것.** 세션 기록(`~/.claude/projects/**/*.jsonl`)에 평문으로 남는다. 사용자가 n8n 화면이나 터미널에서 직접 넣도록 안내한다.
- n8n 실행 데이터(`includeData=true`)와 staticData에는 실거래 내역·집주인 이름·계좌 정보가 들어 있다. 조회 결과를 출력할 땐 필요한 필드만 뽑고 번호류는 가린다.

## CODEF 시절 코드·기록

일섭 쪽은 2026-09-24부터 CODEF를 쓰지 않는다(정식 서비스가 월 80만원이라 사용자가 중단). CODEF 코드(Worker 진입점 `index.js`·`codef.js`·`wrangler.toml`, `setup/`, 옛 워크플로우 JSON, CODEF 테스트)는 `_archive/codef/`에 보관했다 — 보관본 CODEF 테스트는 그 폴더 안에서 `node --test`로 따로 돈다. 보관본이나 **아직 CODEF 세대 코드인 한빈 사본**을 다룰 때의 규약·함정 — URL 인코딩, 단건 응답은 객체, `resCancelYN` 코드값, 현대카드 카드비번·3회 오류 잠김, `businessType`/`loginType`, TLS 가로채기, 대화형 셋업 스크립트, 자격증명 저장 방식 — 은 `HANDOFF.md` §7 "Windows PC 시절"·"CODEF 규약"에 모아 두었다.

## 문서 상태

- `README.md`·`SETUP.md`·`BUILD-LOG.html`은 CODEF 시절 사용자용 문서로 갱신되지 않았다. **`SETUP.md` 5장도 그대로 따르면 안 된다** — 낡은 `ios/` 템플릿(Config.swift에 토큰 직접 기록, Secrets.swift 분리 이전 구조)을 기준으로 새 프로젝트를 만들라고 안내해서, 그대로 하면 토큰이 git 추적 파일에 들어가고 실제 프로젝트(`ExpenseWidget/`)와도 어긋난다. Xcode 조작법(타깃 추가 등) 자체는 참고할 만하나 파일 목록·Config.swift 안내는 무시할 것.
- `dashboard.html`은 꺼 둔 n8n 분류 대시보드(`hwLsHmrKpngMdkSw`)의 원본이다.
