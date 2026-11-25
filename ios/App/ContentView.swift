import SwiftUI
import WidgetKit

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
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsScreen(model: model)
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
