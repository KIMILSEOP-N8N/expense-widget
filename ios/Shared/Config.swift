import Foundation

/// 앱과 위젯이 공유하는 설정값.
///
/// ⚠️ 왜 여기에 하드코딩하나요?
/// 원래는 앱 설정 화면에서 입력한 값을 App Group으로 위젯에 넘기는 게 정석입니다.
/// 그런데 App Group은 **유료 Apple 개발자 계정($99/년)이 있어야** 쓸 수 있습니다.
/// 무료 Apple ID로도 위젯이 동작하도록, 기본값을 이 파일에 두었습니다.
///
/// 이 파일은 두 타깃(앱 + 위젯) 모두에 포함시키세요.
/// 그리고 이 값이 들어간 채로 공개 저장소(GitHub 등)에 올리지 마세요.
enum Config {

    /// 백엔드는 두 종류가 될 수 있습니다 (APIClient.resolvedURL 이 자동 판별합니다):
    ///  · Worker — 오리진만: "https://expense-widget.myname.workers.dev"
    ///  · n8n    — 완전한 웹훅 URL: "https://…/webhook/expense-summary" (경로까지 포함, 끝에 / 없이)
    ///
    /// 지금은 n8n(Railway)이 라이브라 그 주소를 기본값으로 채워뒀습니다.
    /// 나중에 n8n 웹훅 경로를 바꾸거나 Worker로 옮기면 여기만 고치면 됩니다.
    static let defaultBaseURL = "https://n8n-production-66d8.up.railway.app/webhook/expense-summary"

    /// n8n 「설정값 (웹훅)」 노드의 apiToken 값과 동일해야 합니다.
    static let defaultAPIToken = "YOUR_API_TOKEN"  // 실제 값은 저장소에 올리지 않는다(지금 앱은 ExpenseWidget/ExpenseWidget/Secrets.swift)

    /// App Group을 쓸 수 있는 경우(유료 계정)에만 의미가 있습니다.
    /// 무료 계정이면 이 값은 무시되고 각 타깃의 개별 저장소를 씁니다.
    static let appGroupIdentifier = "group.com.example.expensewidget"
}
