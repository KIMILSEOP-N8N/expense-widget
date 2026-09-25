import SwiftUI

// MARK: - 설정 화면 (오른쪽 위 ⚙︎ 아이콘 → 시트)

struct SettingsScreen: View {
    @ObservedObject var model: ExpenseViewModel
    /// 요약 카드의 「이번 달 예산 설정」으로 열었을 때 — 예산 칸에 바로 커서
    var focusBudget = false
    @Environment(\.dismiss) private var dismiss
    @State private var reminderOn = ExportReminder.isEnabled
    @State private var notificationsBlocked = false

    // 이번 달 예산 (서버 aggregate.js BUDGET_MAX와 같은 상한)
    private static let budgetMax = 100_000_000
    @State private var budgetText = ""
    @State private var budgetSaving = false
    @State private var budgetSaved = false
    @State private var budgetError: String?
    @FocusState private var budgetFocused: Bool

    private var thisMonth: Int { Int(KST.monthKey().suffix(2)) ?? 0 }
    /// 지금 적용 중인 이번 달 예산 — 요약이 지난달 것이면(매달 1일 첫 계산 전) 이미 초기화된 것으로 본다
    private var currentBudget: Int {
        guard let s = model.summary, String(s.periodStart.prefix(7)) == KST.monthKey() else { return 0 }
        return s.budget
    }
    private func parseBudget(_ text: String) -> Int { Int(text.filter(\.isNumber)) ?? 0 }
    private var enteredBudget: Int { parseBudget(budgetText) }
    private var budgetTooLarge: Bool { enteredBudget > Self.budgetMax }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 6) {
                        TextField("예산 없음", text: $budgetText)
                            .keyboardType(.numberPad)
                            .font(.title3.weight(.semibold))
                            .monospacedDigit()
                            .focused($budgetFocused)
                            .onChange(of: budgetText) { _, new in
                                // 숫자만 남기고 쉼표를 넣는다(1500000 → 1,500,000)
                                let digits = String(new.filter(\.isNumber).drop { $0 == "0" }.prefix(10))
                                let formatted = digits.isEmpty ? (new.contains("0") ? "0" : "") : Won.plain(Int(digits) ?? 0)
                                if formatted != new { budgetText = formatted }
                                if parseBudget(formatted) != currentBudget { budgetSaved = false }
                                budgetError = nil
                            }
                        Text("원").foregroundStyle(.secondary)
                    }
                    Button(action: saveBudget) {
                        HStack {
                            Text(enteredBudget == 0 && currentBudget > 0 ? "예산 없애기" : "저장")
                            Spacer()
                            if budgetSaving {
                                ProgressView()
                            } else if budgetSaved {
                                Image(systemName: "checkmark").foregroundStyle(.green)
                            }
                        }
                    }
                    .disabled(budgetSaving || budgetTooLarge || enteredBudget == currentBudget)
                    if budgetTooLarge {
                        Text("1억원까지 입력할 수 있어요.").font(.footnote).foregroundStyle(.red)
                    } else if let budgetError {
                        Text(budgetError).font(.footnote).foregroundStyle(.red)
                    }
                } header: {
                    Text("\(thisMonth)월 예산")
                } footer: {
                    Text("매달 1일에 초기화돼요.")
                }

                Section("서버 주소") {
                    TextField("https://…/webhook/expense-summary", text: $model.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Text("n8n 요약 웹훅의 전체 주소입니다. 보통은 바꿀 일이 없어요.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Section("API 토큰") {
                    SecureField("API 토큰", text: $model.apiToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("n8n 「설정값 (웹훅)」 노드의 apiToken과 같은 값입니다.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Button {
                        Task {
                            await model.load()
                            if model.errorText == nil { dismiss() }
                        }
                    } label: {
                        HStack {
                            if model.isLoading { ProgressView().padding(.trailing, 4) }
                            Text("연결 테스트하고 저장")
                        }
                    }
                    .disabled(model.isLoading || model.baseURL.isEmpty || model.apiToken.isEmpty)

                    if let errorText = model.errorText {
                        Text(errorText).font(.footnote).foregroundStyle(.red)
                    }
                }

                Section {
                    if let sources = model.summary?.sourceStatus, !sources.isEmpty {
                        ForEach(sources) { source in
                            HStack(alignment: .firstTextBaseline) {
                                Image(systemName: source.isOK ? "circle.fill" : "circle")
                                    .font(.system(size: 8))
                                    .foregroundStyle(source.isOK ? .green : .secondary)
                                Text(source.name)
                                Spacer()
                                Text(sourceDetail(source))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                    } else {
                        Text("서버 응답에 출처 정보가 없습니다.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("데이터 출처")
                } footer: {
                    Text("서버는 매일 9·12·15·18·21·23시에 뱅크샐러드 메일을 확인합니다. 결제 문자는 받는 즉시 반영돼요.")
                }

                Section {
                    Toggle("뱅크샐러드 내보내기 알림", isOn: $reminderOn)
                        .onChange(of: reminderOn) { _, on in
                            ExportReminder.isEnabled = on
                            Task {
                                await ExportReminder.reschedule(exportedAt: KST.parse(model.summary?.exportedAt))
                                notificationsBlocked = await ExportReminder.isBlocked()
                            }
                        }
                    if reminderOn && notificationsBlocked {
                        Label("아이폰 설정 → 앱 → ExpenseWidget → 알림이 꺼져 있어서 알림이 오지 않아요.",
                              systemImage: "bell.slash")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("알림")
                } footer: {
                    Text("마지막으로 내보낸 날로부터 6일째 저녁 8시에 알려 드려요. 7일이 넘으면 위젯에 ⚠가 떠요.")
                }

                Section {
                    Label("결제 문자 단축어에 「지출 위젯 새로고침」 추가", systemImage: "bolt.fill")
                    Text("단축어 앱 → 자동화 → 결제 문자 자동화를 열고, 맨 아래에 동작을 추가해 「지출 위젯 새로고침」을 검색해 넣으세요. 결제 문자가 서버에 반영된 직후 위젯이 바로 갱신돼요(안 넣으면 최대 30분쯤 걸려요).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("위젯 바로 갱신")
                }

                if !SharedStore.shared.usingAppGroup {
                    Section {
                        Label {
                            Text("위젯은 앱과 설정을 공유하지 않아서(App Group 설정 전) 앱에 빌드된 주소·토큰을 씁니다. 여기서 바꾼 값은 **앱에만** 적용돼요.")
                                .font(.caption)
                        } icon: {
                            Image(systemName: "info.circle")
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { budgetText = currentBudget > 0 ? Won.plain(currentBudget) : "" }
            .task {
                if focusBudget {
                    // 시트가 다 올라온 뒤에 커서를 줘야 키보드가 제대로 뜬다
                    try? await Task.sleep(for: .milliseconds(450))
                    budgetFocused = true
                }
                notificationsBlocked = await ExportReminder.isBlocked()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
                // 숫자 키패드엔 완료 키가 없어서
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("완료") { budgetFocused = false }
                }
            }
        }
    }

    private func saveBudget() {
        let amount = enteredBudget
        budgetSaving = true
        budgetError = nil
        budgetSaved = false
        Task {
            defer { budgetSaving = false }
            do {
                try await model.saveBudget(amount)
                budgetFocused = false
                budgetText = amount > 0 ? Won.plain(amount) : ""
                budgetSaved = true
            } catch {
                budgetError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    /// "41건 · 8/1~8/25 · 8/25 21:05 내보냄" / "반영 4건 · 받은 문자 7건"
    private func sourceDetail(_ s: SourceStatus) -> String {
        let md: (String) -> String = { ymd in
            let p = ymd.split(separator: "-")
            return p.count == 3 ? "\(Int(p[1]) ?? 0)/\(Int(p[2]) ?? 0)" : ymd
        }
        var text: String
        switch s.name {
        case "뱅크샐러드":
            if s.status == "missing" {
                text = "아직 내보낸 적 없음"
            } else {
                var parts = ["\(s.rows ?? 0)건"]
                if let r = s.range { parts.append("\(md(r.start))~\(md(r.end))") }
                if let d = KST.parse(s.exportedAt ?? model.summary?.exportedAt) { parts.append("\(KST.short(d)) 내보냄") }
                text = parts.joined(separator: " · ")
            }
        case "문자":
            text = "반영 \(s.rows ?? 0)건"
            if let received = s.received { text += " · 받은 문자 \(received)건" }
        default:
            text = s.rows.map { "\($0)건" } ?? ""
        }
        if let error = s.error, !error.isEmpty { text += "\n\(error)" }
        return text
    }
}
