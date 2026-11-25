# 지출 위젯

매월 1일부터 현재까지 등록된 카드·계좌에서 나간 돈을 한 화면에 보여줍니다.
데이터는 CODEF API로 카드사·은행에서 직접 가져옵니다.

## 지금 돌아가고 있습니다

**대시보드 → https://n8n-production-66d8.up.railway.app/webhook/expense-page**

아이폰 Safari로 열고 **공유 → 홈 화면에 추가** 하면 앱처럼 씁니다.
서버 주소는 채워져 있고 **API 토큰만 한 번 입력**하면 브라우저에 저장됩니다.
(토큰은 n8n의 `설정값 (웹훅)` 노드에 있습니다.)

현재 **현대카드 한 장만** 연동돼 있고 매시간 정각에 갱신됩니다.

- 전체 구축 과정 도식 → `BUILD-LOG.html` (브라우저로 바로 열림)
- 세션 간 상세 기록·함정 → `HANDOFF.md`
- 작업 규칙 → `CLAUDE.md`

---

## 구조

```
CODEF ──(매시간 cron)──► n8n 워크플로우 ──► static data 캐시
  10~30초                                        │
                              GET /expense-summary (0.47초)
                                                 ▼
                                    아이폰 Safari / iOS 위젯
```

느린 작업(CODEF 스크래핑, 10~30초)과 빠른 작업(화면 렌더)을 분리한 게 설계의 핵심입니다.
화면이 CODEF를 직접 부르면 수십 초를 기다려야 하고, 위젯이라면 실행 시간 예산을 넘겨 빈 화면이 됩니다.

또 하나: 카드사 로그인 정보가 폰에도 서버에도 평문으로 남지 않습니다.
비밀번호는 최초 커넥티드아이디 발급 때 RSA로 암호화되어 CODEF에만 전달되고,
그 뒤로는 `connectedId` 라는 증표만 씁니다.

### 백엔드가 두 벌입니다

| | 상태 | 비고 |
|---|---|---|
| **`n8n/`** | **배포·가동 중** | Railway n8n. 워크플로우 2개(데이터 / 페이지 서빙) |
| `worker/` | 코드·테스트만, 미배포 | Cloudflare Worker. 같은 입력에 같은 숫자를 내는 것까지 확인됨 |

> ⚠️ 집계·카테고리·취소처리 로직을 고치면 **`worker/src/*.js` 와 n8n `정규화 · 집계` 노드 양쪽**을
> 고쳐야 합니다. 지금은 두 구현의 출력이 실데이터로 일치함이 확인된 상태입니다.

---

## 폴더

```
setup/     최초 1회만 돌리는 스크립트 (반드시 npm run 으로 — 아래 참조)
  1-create-connected-id.mjs   커넥티드아이디 발급 (RSA 암호화)
  2-test-fetch.mjs            내역이 제대로 오는지 확인 (--raw 로 원본 필드 확인)
  3-make-secrets.mjs          Worker에 넣을 ACCOUNTS/API_TOKEN 생성
  set-card-password.mjs       카드번호+카드비번 등록 (현대카드 필수)
  probe-account-create.mjs    계정등록 파라미터 진단용 (가짜 자격증명 사용)

n8n/       실제 배포된 백엔드
  expense-widget-workflow.json  워크플로우 (배포본에서 역동기화, 비밀값은 플레이스홀더)
  DEPLOY.md                     수동 import 절차

worker/    Cloudflare Worker (미배포)
  src/codef.js       CODEF 통신 (URL 인코딩 규약 포함)
  src/normalize.js   카드사마다 다른 응답 필드를 하나로 정규화
  src/categories.js  가맹점명 → 카테고리 분류 규칙
  src/aggregate.js   이번 달 집계 (KST 기준)
  src/index.js       cron + HTTP 엔드포인트
  test/              단위 테스트 35개

ios/       Xcode에 넣을 Swift 파일 (컴파일 미검증 — 맥+Xcode 필요)
  Shared/    앱·위젯 양쪽 타깃에 포함
  App/       앱 타깃에만
  Widget/    위젯 타깃에만

preflight.html   대시보드 화면. n8n이 이 파일을 서빙합니다
```

---

## 실행

**반드시 `npm run` 으로 실행하세요.** 이 PC의 망이 HTTPS를 복호화 검사해서
(루트 CA `CN=Daewoong`), Node를 그냥 부르면 `SELF_SIGNED_CERT_IN_CHAIN` 으로 죽습니다.
npm 스크립트에 `--use-system-ca` 가 박혀 있습니다.

```bash
cd setup
npm run step1            # connectedId 발급 (기관별 1회)
npm run step2            # 이번 달 내역 조회·정규화 확인
npm run step2 -- 0302    # 기관 지정 조회
npm run step2:raw        # 원본 필드명까지 덤프
npm run set-card-pw      # 카드번호+카드비번 등록
```

> `NODE_TLS_REJECT_UNAUTHORIZED=0` 은 **쓰지 마세요.** 검증을 통째로 끄는 것이고
> 금융 통신에서는 특히 위험합니다.

기관코드: 현대카드 `0302` · KB국민카드 `0301` · 국민은행 `0004`
(KB국민카드 하나로 쿠팡와우카드까지 같이 잡힙니다 — 발급사가 KB입니다.)

---

## 자주 하는 수정

**카테고리 분류 고치기** → `worker/src/categories.js` 의 `CATEGORY_RULES` **와**
n8n `정규화 · 집계` 노드. 위에 있는 규칙이 먼저 적용됩니다.

**조회 주기 바꾸기** → n8n `스케줄 (매시간)` 노드의 cron.
CODEF는 건당 과금이므로 주기가 곧 비용입니다.

**월 예산 설정** → n8n `설정값` 노드의 `budget`. 0이면 예산 표시를 끕니다.

**응답 필드가 안 맞을 때** → `npm run step2:raw` 로 실제 필드 이름을 확인하고
`worker/src/normalize.js` 상단 배열에 추가

**대시보드 화면 고치기** → `preflight.html` 을 수정한 뒤 배포본에 반영해야 합니다.
이 파일은 Artifact 본문 조각이라 `doctype`·`viewport` 가 없어서, 서빙할 때
껍데기를 씌워야 합니다(안 그러면 아이폰에서 축소돼 보입니다).

---

## 서버 API

**n8n (가동 중)** — `Authorization: Bearer <apiToken>` 필요

| 경로 | 설명 |
|---|---|
| `GET /webhook/expense-summary` | 캐시된 요약 반환 (0.47초) |
| `GET /webhook/expense-page` | 대시보드 HTML (인증 없음) |

```bash
curl -H "Authorization: Bearer $API_TOKEN" \
  https://n8n-production-66d8.up.railway.app/webhook/expense-summary
```

즉시 재조회 경로는 **없습니다.** 매시간 정각 스케줄이 유일한 갱신 수단입니다.

**Worker (미배포)** — `/summary`, `/refresh`, `/health`

---

## 테스트

```bash
cd worker && npm test                            # 전체 35개
node --test test/aggregate.test.mjs              # 파일 단위
node --test --test-name-pattern "부분취소"        # 단일 테스트
```

집계 로직, 날짜/금액 파싱, KST 경계, 중복 제거, 취소/거절/부분취소 처리, 카테고리 분류를 검증합니다.
`fetch` 를 목으로 갈아끼우므로 CODEF 없이 돕니다. **CODEF 응답 처리를 바꿨다면 먼저 돌려보세요.**

---

## 한계

- **실시간이 아닙니다.** cron 주기(1시간)만큼 지연됩니다. 승인 즉시 반영을 원하면
  카드 승인 문자를 iOS 단축어로 파싱해 `POST /ingest` 로 쏘는 방식을 얹어야 합니다.
  (단, 문자 방식은 소급 조회와 누락 복구가 안 됩니다 — `BUILD-LOG.html` 참조)
- **현금 지출은 안 잡힙니다.** 카드와 계좌 출금만 봅니다.
- **현대카드 한 장만 연동돼 있습니다.** 총액이 실제 지출보다 적습니다.
  KB·국민은행 추가는 `npm run step1` 을 각각 돌리면 되고, **둘 다 카드비밀번호는 불필요**합니다.
- **카테고리 분류가 부실합니다.** `기타` 가 28건으로 1위입니다. 총액만 보면 된다는 판단으로 의도적으로 두었습니다.
- **카드대금 계좌 출금은 자동 제외**됩니다 (카드 승인내역과 중복이므로).
  적요에 "카드"가 들어간 출금을 거르는 방식이라, 놓치거나 과하게 거를 수 있습니다.
  `ACCOUNTS` 의 `excludePatterns` 로 조정하세요.
- **iOS 네이티브 위젯은 아직 없습니다.** Swift 코드는 있으나 컴파일 미검증입니다.

---

## 참고

`SETUP.md` 는 **맥 기준**으로 쓰였습니다(`open -e`, `~/Downloads`, `node` 직접 실행).
이 PC는 윈도우이고 `npm run` 방식이라 명령이 다릅니다 — 위 **실행** 절을 따르세요.
설치 단계의 개념 설명(Xcode 타깃 구성, Apple ID 제약 등)은 여전히 유효합니다.
