import SwiftUI

// MARK: - 받은 돈 화면 (오른쪽 위 ↙︎ 아이콘 → 시트)
//
// 이번 달 들어온 돈(뱅크샐러드 입금 + 국민은행 입금 문자) 목록. 친구 몫까지 같이 계산하고 돌려받은 돈처럼
// 체크한 것만 '돌려받은 돈' 줄로 이번 달 지출에서 뺀다(2026-09-27 사용자 결정 — 원래 결제의 카테고리에서
// 빼지 않고 따로). 체크는 서버(POST /webhook/expense-marks)에 저장되고, 서버가 다시 계산한 요약을 돌려준다.
// preflight.html 의 renderDeposits()와 같은 구성.

struct DepositsScreen: View {
    @ObservedObject var model: ExpenseViewModel
    @Environment(\.dismiss) private var dismiss
    /// 서버에 저장 중인 입금 id — 그동안 체크 칸 자리에 도는 표시
    @State private var saving: Set<String> = []
    @State private var errorText: String?
    @State private var hiddenOpen = false

    private var deposits: [Deposit] { model.summary?.deposits ?? [] }
    /// 서버가 걸러낸 입금 — 맨 아래 접어서, 이유와 함께(규칙이 틀려도 조용히 사라지지 않게)
    private var hidden: [Deposit] { model.summary?.hiddenDeposits ?? [] }
    private var checked: [Deposit] { (deposits + hidden).filter(\.isReturned) }
    private var returnedTotal: Int { model.summary?.returnedTotal ?? checked.reduce(0) { $0 + $1.amount } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let errorText {
                        WarningBox(text: errorText, systemImage: "exclamationmark.icloud")
                    }
                    MonoCard(label: "받은 돈", tag: deposits.isEmpty ? nil : "이번 달 \(deposits.count)건") {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(returnedTotal > 0 ? "−\(Won.plain(returnedTotal))" : "0")
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(returnedTotal)))
                                .foregroundStyle(returnedTotal > 0 ? Color.green : Color.primary)
                            Text(returnedTotal > 0 ? "원 내 지출에서 뺌" : "원 뺌")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        VStack(spacing: 0) {
                            ForEach(deposits) { deposit in
                                row(deposit)
                                if deposit.id != deposits.last?.id { Divider() }
                            }
                            if deposits.isEmpty {
                                Text("이번 달 입금 내역이 없어요")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        if !hidden.isEmpty { hiddenSection }
                    } footer: {
                        HStack {
                            Text("체크 \(checked.count)건")
                            Spacer()
                            Text("내 지출 \(Won.plain(model.summary?.total ?? 0))원")
                        }
                    }
                }
                .padding(16)
            }
            .background(AppColor.background)
            .navigationTitle("받은 돈")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
            }
            .sensoryFeedback(.selection, trigger: returnedTotal)
            #if DEBUG
            // 개발용: `SIMCTL_CHILD_OPEN_SHEET=deposits SIMCTL_CHILD_OPEN_PICKER=1`로 숨긴 입금까지 펼친 채 연다
            .onAppear { if ProcessInfo.processInfo.environment["OPEN_PICKER"] == "1" { hiddenOpen = true } }
            #endif
        }
    }

    private var hiddenSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            Button {
                withAnimation(.snappy) { hiddenOpen.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .rotationEffect(.degrees(hiddenOpen ? 90 : 0))
                    Text("숨긴 입금 \(hidden.count)건")
                        .font(.caption.weight(.semibold))
                    Spacer()
                }
                .foregroundStyle(.secondary)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if hiddenOpen {
                ForEach(hidden) { deposit in
                    row(deposit)
                    if deposit.id != hidden.last?.id { Divider() }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func row(_ deposit: Deposit) -> some View {
        let isOn = deposit.isReturned
        let isHidden = deposit.reason != nil
        let meta = ["\(deposit.shortDate) \(deposit.time)", SourceName.display(deposit.source ?? "")]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        return Button {
            toggle(deposit)
        } label: {
            HStack(spacing: 12) {
                Group {
                    if saving.contains(deposit.id) {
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
                    Text(deposit.merchant)
                        .lineLimit(1)
                        .foregroundStyle(isHidden && !isOn ? Color.secondary : Color.primary)
                    HStack(spacing: 4) {
                        if let reason = deposit.reason { TagLabel(text: reason, tint: .secondary) }
                        Text(meta)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Text("+\(Won.plain(deposit.amount))")
                    .monospacedDigit()
                    .fontWeight(.medium)
                    .foregroundStyle(isOn ? Color.green : (isHidden ? Color.secondary : Color.primary))
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(saving.contains(deposit.id))
    }

    private func toggle(_ deposit: Deposit) {
        saving.insert(deposit.id)
        errorText = nil
        Task {
            defer { saving.remove(deposit.id) }
            do {
                try await model.saveMark { try await APIClient.shared.setReturned(deposit, on: !deposit.isReturned) }
            } catch {
                errorText = "저장하지 못했어요. \((error as? APIError)?.errorDescription ?? error.localizedDescription)"
            }
        }
    }
}
