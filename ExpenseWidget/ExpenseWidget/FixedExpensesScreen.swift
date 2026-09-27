import SwiftUI

// MARK: - 고정비 화면 (오른쪽 위 ☑︎ 아이콘 → 시트)
//
// 매달 반복되는 걸로 확인된 항목(worker/src/categories.js의 FIXED_EXPENSES)이
// 이번 달 안에서 이미 나갔는지(체크) 아직 날짜가 안 됐는지(예정)를 보여준다.
// 판정은 서버(aggregate.js)가 이번 달 전체 내역 기준으로 미리 계산해서 내려준다.
// 예정 항목의 금액은 지난달 같은 항목의 실제 결제액(없으면 미리 정해 둔 값).
//
// 「＋ 지출 내역에서 고르기」로 이번 달 결제를 체크하면 그 가게가 고정비에 「직접 추가」로 들어가고,
// 다음 달부터도 같은 가게 결제가 자동으로 고정비가 된다(2026-09-27 사용자 결정 "매달 반복").
// 저장은 서버(POST /webhook/expense-marks, marks.js). preflight.html 의 renderFixedPicker()와 같은 구성.

struct FixedExpensesScreen: View {
    @ObservedObject var model: ExpenseViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var pickerOpen = false
    /// 서버에 저장 중인 가게(merchantKey) — 그동안 체크 칸 자리에 도는 표시
    @State private var saving: Set<String> = []
    @State private var errorText: String?

    private var items: [FixedExpenseStatus] { model.summary?.fixedExpenses ?? [] }
    /// 서버가 미리 계산해 보내는 합계(실제 결제 + 예정 항목의 예상 금액). 없으면
    /// items 에서 직접 더해 폴백(옛 서버 응답 대비).
    private var expectedTotal: Int? { model.summary?.fixedExpensesTotal }
    /// 옛 서버(직접 추가 저장소가 없음)면 고르기 버튼을 숨긴다 — deposits가 같이 추가된 필드라 그걸로 판단
    private var canPick: Bool { model.summary?.deposits != nil }

    private var paidCount: Int { items.filter(\.isPaid).count }
    private var paidTotal: Int { items.filter(\.isPaid).reduce(0) { $0 + ($1.amount ?? 0) } }
    private var fallbackTotal: Int { items.reduce(0) { $0 + ($1.amount ?? 0) } }
    private var displayExpectedTotal: Int { expectedTotal ?? fallbackTotal }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let errorText {
                        WarningBox(text: errorText, systemImage: "exclamationmark.icloud")
                    }
                    MonoCard(label: "고정비", tag: "\(paidCount)/\(items.count) 완료") {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Won.plain(paidTotal))
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                            Text("원 나감")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        // 진행 막대 — 나간 건수만큼 채운다(amicro Mono Charts의 Pill 막대 참고)
                        HStack(spacing: 5) {
                            ForEach(0..<items.count, id: \.self) { index in
                                let done = index < paidCount
                                Capsule()
                                    .fill(done ? Color.green : Color.clear)
                                    .overlay(
                                        Capsule().strokeBorder(done ? Color.clear : Color.secondary.opacity(0.5),
                                                               style: StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
                                    )
                                    .frame(height: 10)
                            }
                        }
                        .stage(padding: 12)

                        VStack(spacing: 0) {
                            ForEach(items) { item in
                                row(item)
                                if item.id != items.last?.id { Divider() }
                            }
                        }
                    } footer: {
                        HStack {
                            Text("예상 합계 \(Won.plain(displayExpectedTotal))원")
                            Spacer()
                            Text("남은 예정 \(Won.plain(max(0, displayExpectedTotal - paidTotal)))원")
                        }
                    }

                    if canPick { picker }
                }
                .padding(16)
            }
            .background(AppColor.background)
            .navigationTitle("고정비")
            .navigationBarTitleDisplayMode(.inline)
            #if DEBUG
            // 개발용: `SIMCTL_CHILD_OPEN_SHEET=fixed SIMCTL_CHILD_OPEN_PICKER=1`로 고르기 목록을 펼친 채 연다
            .onAppear { if ProcessInfo.processInfo.environment["OPEN_PICKER"] == "1" { pickerOpen = true } }
            #endif
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    private func row(_ item: FixedExpenseStatus) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.isPaid ? "checkmark.circle.fill" : "circle.dashed")
                .font(.title3)
                .foregroundStyle(item.isPaid ? .green : .secondary)
                .contentTransition(.symbolEffect(.replace))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(item.name).lineLimit(1)
                    if item.isManual { TagLabel(text: "직접 추가", tint: .accentColor) }
                }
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
                        Text(item.expectedFrom == "lastMonth" ? "지난달 기준" : "예상")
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
        .padding(.vertical, 8)
        .contextMenu {
            if item.isManual, let merchant = item.merchant {
                Button("고정비에서 빼기", systemImage: "minus.circle", role: .destructive) {
                    setFixed(merchant: merchant, amount: item.amount ?? 0, on: false)
                }
            }
        }
    }

    // MARK: 지출 내역에서 고르기

    /// 이번 달 결제(취소·돌려받은 돈 제외) 중 이미 목록의 고정비(categories.js)로 잡힌 결제는 뺀다
    private var candidates: [Transaction] {
        let presetPaid = items.filter { !$0.isManual && $0.isPaid }
        return (model.summary?.transactions ?? model.summary?.recent ?? []).filter { tx in
            tx.amount > 0 && !tx.isReturned
                && !presetPaid.contains { $0.date == tx.date && $0.amount == tx.amount && $0.merchant == tx.merchant }
        }
    }

    /// 직접 추가한 가게들 — 서버(marks.js merchantKey)와 같은 규칙으로 비교
    private var manualKeys: Set<String> {
        Set(items.filter(\.isManual).compactMap { $0.merchant.map(merchantKey) })
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) { pickerOpen.toggle() }
            } label: {
                Label(pickerOpen ? "닫기" : "지출 내역에서 고르기", systemImage: pickerOpen ? "chevron.up" : "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            if pickerOpen {
                MonoCard(label: "이번 달 지출", tag: "\(candidates.count)건") {
                    VStack(spacing: 0) {
                        ForEach(candidates) { tx in
                            pickRow(tx)
                            if tx.id != candidates.last?.id { Divider() }
                        }
                        if candidates.isEmpty {
                            Text("이번 달 지출 내역이 없어요")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func pickRow(_ tx: Transaction) -> some View {
        let key = merchantKey(tx.merchant)
        let isOn = manualKeys.contains(key)
        return Button {
            setFixed(merchant: tx.merchant, amount: tx.amount, on: !isOn)
        } label: {
            HStack(spacing: 12) {
                Group {
                    if saving.contains(key) {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isOn ? Color.green : Color.secondary)
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(tx.merchant).lineLimit(1)
                    Text(["\(tx.shortDate) \(tx.time)", SourceName.display(tx.source)].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(Won.plain(tx.amount))
                    .monospacedDigit()
                    .fontWeight(.medium)
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(saving.contains(key))
    }

    private func setFixed(merchant: String, amount: Int, on: Bool) {
        let key = merchantKey(merchant)
        saving.insert(key)
        errorText = nil
        Task {
            defer { saving.remove(key) }
            do {
                try await model.saveMark { try await APIClient.shared.setFixed(merchant: merchant, amount: amount, on: on) }
            } catch {
                errorText = "저장하지 못했어요. \((error as? APIError)?.errorDescription ?? error.localizedDescription)"
            }
        }
    }
}

/// 가게 이름 비교용 — 서버 aggregate.js merchantKey와 같은 규칙(전각·공백·기호 무시, 대문자)
private func merchantKey(_ s: String) -> String {
    String(s.precomposedStringWithCompatibilityMapping.uppercased().unicodeScalars.filter { scalar in
        ("0"..."9").contains(scalar) || ("A"..."Z").contains(scalar) || ("가"..."힣").contains(scalar)
    }.map(Character.init))
}
