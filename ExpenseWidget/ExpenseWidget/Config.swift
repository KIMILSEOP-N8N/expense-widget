import Foundation

/// 앱과 위젯이 공유하는 설정값.
///
/// ⚠️ 왜 여기에 하드코딩하나요?
/// 원래는 앱 설정 화면에서 입력한 값을 App Group으로 위젯에 넘기는 게 정석입니다.
/// App Group은 유료 Apple 개발자 계정이 있어야 켤 수 있어서, 처음엔 무료 계정으로도 위젯이
/// 동작하도록 기본값을 이 파일에 두었습니다. 2026-08-28에 유료 계정에 가입했으니 이제 App Group을
/// 켤 수 있지만(HANDOFF §2), 켜기 전까지는 위젯이 이 기본값을 씁니다.
///
/// 이 파일은 두 타깃(앱 + 위젯) 모두에 포함시키세요.
/// 토큰은 Secrets.swift(git 제외)로 분리돼 있다 — 이 파일에는 비밀값을 넣지 말 것.
enum Config {

    /// n8n 요약 웹훅의 전체 주소(경로까지, 끝에 / 없이). 웹훅 경로를 바꾸면 여기만 고치면 됩니다.
    static let defaultBaseURL = "https://n8n-production-66d8.up.railway.app/webhook/expense-summary"

    /// 이번 달 예산을 저장하는 n8n 웹훅 — 요약 주소와 같은 자리의 마지막 경로만 다르다(…/webhook/expense-budget)
    static let budgetWebhookPath = "expense-budget"

    /// 받은 돈 체크·고정비 직접 추가를 저장하는 n8n 웹훅(…/webhook/expense-marks)
    static let marksWebhookPath = "expense-marks"

    /// 뱅크샐러드 내보내기 메일을 그 자리에서 읽어 반영하는 n8n 웹훅(…/webhook/expense-import) — 정기 확인 대신
    static let importWebhookPath = "expense-import"

    /// n8n 「설정값 (웹훅)」 노드의 apiToken 값과 동일해야 합니다.
    /// 값 자체는 git에 안 올라가는 Secrets.swift에 있다.
    static let defaultAPIToken = Secrets.apiToken

    /// App Group을 쓸 수 있는 경우(유료 계정)에만 의미가 있습니다.
    /// 무료 계정이면 이 값은 무시되고 각 타깃의 개별 저장소를 씁니다.
    static let appGroupIdentifier = "group.com.example.expensewidget"
}
