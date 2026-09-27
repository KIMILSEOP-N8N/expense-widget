import SwiftUI

// MARK: - 설정 화면 (오른쪽 위 ⚙︎ 아이콘 → 시트)

struct SettingsScreen: View {
    @ObservedObject var model: ExpenseViewModel
    /// 요약 카드의 「이번 달 예산 설정」으로 열었을 때 — 예산 칸에 바로 커서
    var focusBudget = false
    @Environment(\.dismiss) private var dismiss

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
