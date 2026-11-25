# CODEF 시절 코드 보관본

2026-09-24 CODEF를 중단하면서(정식 서비스 월 80만원) 더 이상 쓰지 않는 코드를 여기로 옮겼다. **삭제가 아니라 참고용 보관**이다.

| 경로 | 원래 역할 |
|---|---|
| `worker/src/index.js`·`codef.js`, `worker/wrangler.toml` | Cloudflare Worker 진입점·CODEF 통신 (배포된 적 없음) |
| `worker/src/normalize.js` | CODEF 응답 정규화까지 들어 있던 원본 (살아 있는 쪽은 날짜·시각 파서만 남김) |
| `worker/test/worker.test.mjs` | Worker 경로 테스트 — 8월로 고정된 데이터에 현재 시각을 써서 2026-09-01부터 실패(날짜 시한폭탄). 여기선 돌리지 말 것 |
| `worker/test/codef.test.mjs` | CODEF 정규화·디코딩 단위 테스트 9개 — 이 폴더에서 `cd worker && node --test test/codef.test.mjs`로 돈다 |
| `worker/package.json`·`package-lock.json` | wrangler 의존성이 있던 원본 |
| `setup/` | CODEF 커넥티드아이디 발급 등 대화형 셋업 스크립트 |
| `n8n/expense-widget-workflow.json`, `n8n/DEPLOY.md` | CODEF 시절 n8n 워크플로우 사본과 배포 안내 |

CODEF 규약·함정은 `../../HANDOFF.md` §7, 당시 구성·절차는 `../../HISTORY.md`의 "CODEF 시절 참고 자료". 한빈 사본(`expense_widget(한빈)/`)은 아직 이 세대의 코드를 쓴다.
