import SwiftUI
import WidgetKit
import Combine

@MainActor
final class ExpenseViewModel: ObservableObject {
    @Published var summary: Summary?
    @Published var isLoading = false
    @Published var errorText: String?
    @Published var baseURL: String = SharedStore.shared.baseURL
    @Published var apiToken: String = SharedStore.shared.apiToken

    init() {
        summary = SharedStore.shared.cachedSummary
    }

    func saveSettings() {
        SharedStore.shared.baseURL = baseURL
        SharedStore.shared.apiToken = apiToken
    }

    /// 서버에 저장된 요약 가져오기 (빠름)
    func load() async {
        await run { try await APIClient.shared.fetchSummary() }
    }

    /// CODEF를 다시 긁어오게 하기 (느림, 조회 비용 발생)
    func forceRefresh() async {
        await run { try await APIClient.shared.forceRefresh() }
    }

    private func run(_ operation: @escaping () async throws -> Summary) async {
        saveSettings()
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            summary = try await operation()
            // 위젯도 새 값으로 다시 그리게 합니다
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            errorText = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }
}

struct ContentView: View {
    @StateObject private var model = ExpenseViewModel()
    @State private var showSettings = false
    @State private var showCalendar = false
    @State private var showFixedExpenses = false

    private var hasFixedExpenses: Bool {
        !(model.summary?.fixedExpenses ?? []).isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                if let summary = model.summary {
                    SummaryScreen(summary: summary, model: model)
                } else {
                    UnconfiguredScreen(model: model, showSettings: $showSettings)
                }
            }
            .navigationTitle("이번 달 지출")
            .toolbar {
                if hasFixedExpenses {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showFixedExpenses = true } label: {
                            Image(systemName: "checklist")
                        }
                    }
                }
                if model.summary != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showCalendar = true } label: {
                            Image(systemName: "calendar")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsScreen(model: model)
            }
            .sheet(isPresented: $showCalendar) {
                if let summary = model.summary {
                    CalendarScreen(summary: summary)
                }
            }
            .sheet(isPresented: $showFixedExpenses) {
                if let items = model.summary?.fixedExpenses {
                    FixedExpensesScreen(items: items, expectedTotal: model.summary?.fixedExpensesTotal)
                }
            }
            .task {
                if SharedStore.shared.isConfigured { await model.load() }
            }
            .refreshable { await model.load() }
        }
    }
}

// MARK: - 요약 화면

struct SummaryScreen: View {
    let summary: Summary
    @ObservedObject var model: ExpenseViewModel

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(summary.periodStart) ~ \(summary.periodEnd)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Won.text(summary.total))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    HStack(spacing: 12) {
                        Stat(label: "건수", value: "\(summary.transactionCount)")
                        Stat(label: "하루 평균", value: Won.compact(summary.dailyAverage))
                        Stat(label: "이달 예상", value: Won.compact(summary.projectedMonth))
                    }
                    if summary.budget > 0 {
                        BudgetBar(summary: summary).padding(.top, 4)
                    }
                }
                .padding(.vertical, 4)
            }

            if let errorText = model.errorText {
                Section {
                    Label(errorText, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }

            if let statuses = summary.sourceStatus, statuses.contains(where: { !$0.isOK }) {
                Section("연동 상태") {
                    ForEach(statuses) { status in
                        HStack(alignment: .top) {
                            Image(systemName: status.isOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(status.isOK ? .green : .red)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(status.name)
                                if let error = status.error {
                                    Text(error).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }

            if !summary.byCategory.isEmpty {
                Section("카테고리") {
                    ForEach(summary.byCategory) { cat in
                        HStack {
                            Circle().fill(color(for: cat.name)).frame(width: 8, height: 8)
                            Text(cat.name)
                            Spacer()
                            Text("\(cat.count)건").font(.caption).foregroundStyle(.tertiary)
                            Text(Won.plain(cat.amount))
                                .monospacedDigit()
                                .fontWeight(.medium)
                        }
                    }
                }
            }

            if !summary.recent.isEmpty {
                Section("최근 내역") {
                    ForEach(summary.recent) { tx in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tx.merchant).lineLimit(1)
                                Text("\(tx.shortDate) \(tx.time) · \(tx.source)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Won.plain(tx.amount))
                                .monospacedDigit()
                                .fontWeight(.medium)
                        }
                    }
                }
            }

            Section {
                Button {
                    Task { await model.forceRefresh() }
                } label: {
                    HStack {
                        if model.isLoading { ProgressView().padding(.trailing, 4) }
                        Text("카드사에서 지금 다시 가져오기")
                    }
                }
                .disabled(model.isLoading)
                Text("이 버튼은 CODEF를 직접 호출합니다. 10~30초 걸리고 조회 비용이 발생합니다. 평소에는 서버가 매시간 알아서 갱신합니다.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } footer: {
                Text("마지막 갱신: \(summary.updatedAtKst)")
            }
        }
    }
}

struct Stat: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.subheadline).fontWeight(.semibold).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 캘린더 화면
//
// preflight.html의 "캘린더 · 일별 지출" 목업을 그대로 이식한 것.
// 색 램프·만원 단위 압축(Won.compact)·"최근 20건 밖" 안내까지 동일한 규칙을 씁니다.
// 목업을 고치면 여기도 같이 고쳐야 갈라지지 않습니다.

struct CalendarScreen: View {
    let summary: Summary
    @Environment(\.dismiss) private var dismiss
    @State private var selectedDate: String?

    private var byDayMap: [String: Int] {
        Dictionary(uniqueKeysWithValues: summary.byDay.map { ($0.date, $0.amount) })
    }
    private var maxAmount: Int {
        max(1, summary.byDay.map(\.amount).max() ?? 1)
    }
    private var year: Int { Int(summary.periodStart.prefix(4)) ?? 0 }
    private var month: Int { Int(summary.periodStart.dropFirst(5).prefix(2)) ?? 0 }

    /// 그 달 1일의 요일. 0=일요일 … 6=토요일 (JS의 Date.getDay()와 동일한 기준)
    private var firstWeekday: Int {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = 1
        let cal = Calendar(identifier: .gregorian)
        guard year > 0, month > 0, let date = cal.date(from: comps) else { return 0 }
        return cal.component(.weekday, from: date) - 1
    }

    private let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if year > 0 {
                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { idx, sym in
                                Text(sym)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(idx == 0 ? .red : (idx == 6 ? .accentColor : .secondary))
                                    .frame(maxWidth: .infinity)
                            }
                            ForEach(0..<firstWeekday, id: \.self) { _ in
                                Color.clear
                            }
                            ForEach(1...max(1, summary.daysInMonth), id: \.self) { day in
                                dayCell(day)
                            }
                        }

                        if let selectedDate {
                            DayDetail(date: selectedDate, amount: byDayMap[selectedDate] ?? 0, recent: summary.recent)
                        }
                    } else {
                        Text("표시할 날짜가 없습니다.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .navigationTitle("캘린더")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func dayCell(_ day: Int) -> some View {
        let ds = String(format: "%04d-%02d-%02d", year, month, day)
        if let amount = byDayMap[ds] {
            let ratio = Double(amount) / Double(maxAmount)
            let isToday = ds == summary.periodEnd
            let isSelected = ds == selectedDate
            Button {
                selectedDate = (selectedDate == ds) ? nil : ds
            } label: {
                // Color.clear를 기준 도형으로 삼아 aspectRatio를 겁니다 — VStack(글자)에
                // 직접 걸면 글자의 실제 높이가 먼저 잡혀서 정사각형이 아니라 납작하게 나옵니다.
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .background(cellColor(ratio: ratio, amount: amount))
                    .overlay {
                        VStack(spacing: 2) {
                            Text("\(day)")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            Text(amount > 0 ? Won.compact(amount) : "-")
                                .font(.system(size: 8, design: .monospaced))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .opacity(0.8)
                        }
                        .foregroundStyle(amount > 0 && ratio > 0.55 ? .white : .primary)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(
                                isSelected ? Color.primary : (isToday ? Color.accentColor : .clear),
                                lineWidth: isSelected ? 2 : 1.5
                            )
                    }
            }
            .buttonStyle(.plain)
        } else {
            // 아직 지나지 않은 날 — 데이터가 없음
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Text("\(day)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
        }
    }

    /// preflight.html 의 --ramp-lo(#cde2fb) ↔ --ramp-hi(#1c5cab) 보간과 같은 계산
    private func cellColor(ratio: Double, amount: Int) -> Color {
        guard amount > 0 else { return Color(.tertiarySystemFill) }
        let t = min(1, max(0, 0.25 + 0.75 * ratio))
        let lo = (r: 0.804, g: 0.886, b: 0.984)
        let hi = (r: 0.110, g: 0.361, b: 0.671)
        return Color(
            red: lo.r + (hi.r - lo.r) * t,
            green: lo.g + (hi.g - lo.g) * t,
            blue: lo.b + (hi.b - lo.b) * t
        )
    }
}

/// 날짜를 탭하면 캘린더 아래 나오는 상세 패널.
/// 총액은 서버가 이번 달 전체 기준으로 항상 정확히 주지만, 개별 내역(recent)은
/// 서버가 "최근 20건"까지만 내려주므로 오래된 날짜는 총액만 보일 수 있습니다
/// (preflight.html 목업과 동일한 제약 — worker/n8n 쪽에서 늘리기 전까지는 그대로).
struct DayDetail: View {
    let date: String
    let amount: Int
    let recent: [Transaction]
    @Environment(\.colorScheme) private var colorScheme

    private var items: [Transaction] { recent.filter { $0.date == date } }

    private var label: String {
        let parts = date.split(separator: "-")
        guard parts.count == 3 else { return date }
        return "\(Int(parts[1]) ?? 0)월 \(Int(parts[2]) ?? 0)일"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(.subheadline).fontWeight(.semibold)
                Spacer()
                Text(Won.text(amount))
                    .font(.system(.body, design: .monospaced))
                    .fontWeight(.bold)
            }

            if amount == 0 {
                Text("이 날은 지출이 없었습니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if items.isEmpty {
                Text("⚠ 개별 내역은 서버가 \"최근 20건\"까지만 내려줘서 이 날짜는 아직 목록에 없습니다. 총액만 확인할 수 있습니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(items) { tx in
                    HStack(spacing: 10) {
                        Circle().fill(color(for: tx.category ?? "기타")).frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tx.merchant).lineLimit(1)
                            Text("\(tx.time) · \(tx.source)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Won.plain(tx.amount))
                            .monospacedDigit()
                            .fontWeight(.medium)
                    }
                }
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - 고정비 화면
//
// 매달 반복되는 걸로 확인된 항목(worker/src/categories.js의 FIXED_EXPENSES)이
// 이번 달 안에서 이미 나갔는지(체크) 아직 날짜가 안 됐는지(예정)를 보여준다.
// 판정은 서버(aggregate.js)가 이번 달 전체 내역 기준으로 미리 계산해서 내려준다.

struct FixedExpensesScreen: View {
    let items: [FixedExpenseStatus]
    /// 서버가 미리 계산해 보내는 합계(실제 결제 + 예정 항목의 예상 금액). 없으면
    /// items 에서 직접 더해 폴백(옛 서버 응답 대비).
    var expectedTotal: Int?
    @Environment(\.dismiss) private var dismiss

    private var paidCount: Int { items.filter(\.isPaid).count }
    private var paidTotal: Int { items.filter(\.isPaid).reduce(0) { $0 + ($1.amount ?? 0) } }
    private var fallbackTotal: Int { items.reduce(0) { $0 + ($1.amount ?? 0) } }
    private var displayExpectedTotal: Int { expectedTotal ?? fallbackTotal }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(items) { item in
                        HStack(spacing: 12) {
                            Image(systemName: item.isPaid ? "checkmark.circle.fill" : "circle.dashed")
                                .font(.title3)
                                .foregroundStyle(item.isPaid ? .green : .secondary)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                Text(item.isPaid ? "\(item.shortDate ?? "") 완료" : "예정")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if let amount = item.amount {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Won.plain(amount))
                                        .monospacedDigit()
                                        .fontWeight(item.isPaid ? .medium : .regular)
                                        .foregroundStyle(item.isPaid ? .primary : .secondary)
                                    if item.isEstimated == true {
                                        Text("예상")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                            } else {
                                Text("예정")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Text("이번 달 \(paidCount)/\(items.count)건 완료 · \(Won.plain(paidTotal))원")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("이번 달 예상 합계 \(Won.plain(displayExpectedTotal))원 (완료 + 예정 예상치)")
                            .foregroundStyle(.secondary)
                        Text("매달 반복되는 걸로 확인된 항목입니다. \"예상\"은 지난달 실측 금액이라 실제 결제와 다를 수 있습니다.")
                    }
                }
            }
            .navigationTitle("고정비")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 미설정 화면

struct UnconfiguredScreen: View {
    @ObservedObject var model: ExpenseViewModel
    @Binding var showSettings: Bool

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wonsign.circle")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("아직 서버에 연결되지 않았습니다")
                .font(.headline)
            Text("셋업 가이드 3단계에서 배포한 서버 주소와 API 토큰을 입력하세요.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            if let errorText = model.errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            Button("설정 열기") { showSettings = true }
                .buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - 설정 화면

struct SettingsScreen: View {
    @ObservedObject var model: ExpenseViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("서버 주소") {
                    TextField("https://…/webhook/expense-summary", text: $model.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Text("n8n이면 웹훅 전체 주소를, Worker면 오리진만 입력하세요.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Section("API 토큰") {
                    SecureField("n8n 「설정값 (웹훅)」 노드의 apiToken", text: $model.apiToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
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

                if !SharedStore.shared.usingAppGroup {
                    Section {
                        Label {
                            Text("무료 개발자 계정이라 앱과 위젯이 저장소를 공유하지 못합니다. 여기서 바꾼 값은 **앱에만** 적용되니, 위젯에도 반영하려면 Config.swift 의 defaultBaseURL / defaultAPIToken 을 같은 값으로 고치고 다시 빌드하세요.")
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
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
