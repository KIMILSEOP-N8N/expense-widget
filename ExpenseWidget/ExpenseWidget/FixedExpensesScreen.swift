import SwiftUI

// MARK: - 고정비 화면 (오른쪽 위 ☑︎ 아이콘 → 시트)
//
// 매달 반복되는 걸로 확인된 항목(worker/src/categories.js의 FIXED_EXPENSES)이
// 이번 달 안에서 이미 나갔는지(체크) 아직 날짜가 안 됐는지(예정)를 보여준다.
// 판정은 서버(aggregate.js)가 이번 달 전체 내역 기준으로 미리 계산해서 내려준다.
// 예정 항목의 금액은 지난달 같은 항목의 실제 결제액(없으면 미리 정해 둔 값).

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
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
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

                    Text("매달 반복되는 걸로 확인된 항목입니다. 아직 안 나간 항목의 금액은 지난달 같은 항목의 실제 결제액이고, 지난달 기록이 없으면 미리 정해 둔 금액이에요.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(16)
            }
            .background(AppColor.background)
            .navigationTitle("고정비")
            .navigationBarTitleDisplayMode(.inline)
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
    }
}
