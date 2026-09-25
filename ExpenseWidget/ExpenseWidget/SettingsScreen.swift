import SwiftUI

// MARK: - 설정 화면 (오른쪽 위 ⚙︎ 아이콘 → 시트)

struct SettingsScreen: View {
    @ObservedObject var model: ExpenseViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var reminderOn = ExportReminder.isEnabled

    var body: some View {
        NavigationStack {
            Form {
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
                            Task { await ExportReminder.reschedule(exportedAt: KST.parse(model.summary?.exportedAt)) }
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
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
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
