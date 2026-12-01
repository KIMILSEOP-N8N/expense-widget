import SwiftUI

// MARK: - 이번 달 계획 (오른쪽 위 📅 → 시트)
//
// 서버(worker/src/plan.js)가 지난 달들의 패턴으로 이번 달 예산을 날짜별·항목별로 나눠 보낸다.
// 맨 위 요약(예산 = 고정비 + 큰 지출 예비비 + 하루하루 생활비), 그 아래 날짜별 카드 — 오늘 카드로 바로 내려간다.
// 2026-12-01 사용자: "일별로 그냥 이거 이거 계획을 다 세워줬으면".

struct PlanScreen: View {
    let plan: MonthPlan
    /// 제안 예산을 그대로 이번 달 예산으로 정하기(설정 화면과 같은 저장) — 저장되면 서버가 다시 짠 계획이 바로 들어온다
    var onAdoptBudget: ((Int) async throws -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var adopting = false
    @State private var adoptError: String?

    private var monthNumber: Int { Int(plan.month.suffix(2)) ?? 0 }
    private var todayDate: String? { plan.days.first { $0.state == "today" }?.date }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 12) {
                        summaryCard
                        ForEach(plan.days) { day in
                            PlanDayCard(day: day)
                                .id(day.date)
                        }
                    }
                    .padding(16)
                }
                .background(AppColor.background)
                .task {
                    guard let todayDate else { return }
                    try? await Task.sleep(for: .milliseconds(250))
                    withAnimation(.snappy) { proxy.scrollTo(todayDate, anchor: .top) }
                }
            }
            .navigationTitle("\(monthNumber)월 계획")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("닫기") { dismiss() } }
            }
        }
    }

    /// 예산을 안 정했을 때: 제안 금액을 그대로 이번 달 예산으로 — 그래야 메인 화면의 예산·초과 페이스도 같은 기준이 된다
    private var adoptBudget: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let onAdoptBudget {
                Button {
                    adopting = true
                    adoptError = nil
                    Task {
                        do { try await onAdoptBudget(plan.budget) } catch { adoptError = error.localizedDescription }
                        adopting = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        if adopting { ProgressView().controlSize(.small) }
                        Text("\(Won.compact(plan.budget))으로 이번 달 예산 정하기")
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(adopting)
            }
            Text("다른 금액은 설정(⚙︎)에서 — 정한 예산에 맞춰 다시 짜요")
                .font(.caption2)
                .foregroundStyle(.secondary)
            if let adoptError {
                Text(adoptError).font(.caption2).foregroundStyle(.orange)
            }
        }
    }

    /// 하루 생활비: 계획 vs 평소(지난 달들) — 예산이 얼마나 빡빡한지 한눈에
    private func dailyCompare(_ daily: MonthPlan.Daily) -> some View {
        let diff = Double(daily.plan - daily.usual) / Double(daily.usual)
        let pct = Int((abs(diff) * 100).rounded())
        let tight = diff < -0.05
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text("하루 \(Won.compact(daily.plan))")
                    .fontWeight(.semibold)
                Text("· 평소 \(Won.compact(daily.usual))")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text(tight ? "\(pct)% 줄이기" : diff > 0.05 ? "\(pct)% 여유" : "평소만큼")
                    .fontWeight(.semibold)
                    .foregroundStyle(tight ? (pct >= 40 ? Color.orange : Color.accentColor) : Color.green)
            }
            .font(.caption)
            .monospacedDigit()
            if daily.left != daily.plan, plan.today != nil {
                Text("남은 날은 하루 \(Won.compact(daily.left))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    private var summaryCard: some View {
        MonoCard(label: "\(monthNumber)월 예산", tag: plan.budgetSuggested == true ? "제안 · 최근 3개월의 90%" : "내가 정한 예산") {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Won.plain(plan.budget))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("원").font(.callout).foregroundStyle(.secondary)
            }
            if plan.budgetSuggested == true {
                adoptBudget
            }
            ForEach(plan.warnings ?? [], id: \.self) { warning in
                WarningBox(text: warning, systemImage: "exclamationmark.triangle")
            }
            HStack(spacing: 0) {
                StatCell(label: "고정비", value: Won.compact(plan.fixedTotal))
                Divider().frame(height: 30)
                StatCell(label: "큰 지출 예비비", value: Won.compact(plan.reserve))
                Divider().frame(height: 30)
                StatCell(label: "하루하루 생활비", value: Won.compact(plan.life))
            }
            if let daily = plan.daily, daily.plan > 0, daily.usual > 0 {
                dailyCompare(daily)
            }
            if let spent = plan.spentLife {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("생활비 \(Won.compact(spent)) 씀")
                        Spacer()
                        Text("남은 \(Won.compact(plan.remaining ?? 0))").foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    .monospacedDigit()
                    ProgressView(value: Double(min(spent, plan.life)), total: Double(max(plan.life, 1)))
                        .tint(spent > plan.life ? .orange : .accentColor)
                    if let used = plan.reserveUsed, used > 0 {
                        Text("큰 지출 \(Won.compact(used)) · 예비비 \(Won.compact(max(0, plan.reserve - used))) 남음")
                            .font(.caption2)
                            .foregroundStyle(used > plan.reserve ? Color.orange : Color.secondary)
                    }
                }
            }
        }
    }
}

/// 날짜 하나 — 계획 금액, (지난 날은) 실제, 항목별 계획, 고정비·큰 지출
struct PlanDayCard: View {
    let day: MonthPlan.PlanDay

    private var isToday: Bool { day.state == "today" }
    private var isPast: Bool { day.state == "under" || day.state == "over" }
    private var tint: Color {
        switch day.state {
        case "over": return .orange
        case "under": return .green
        case "today": return .accentColor
        default: return .secondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(day.day)일 \(day.weekdayName)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(day.weekday == 0 ? Color.red : day.weekday == 6 ? Color.blue : Color.primary)
                if isToday { TagLabel(text: "오늘", tint: .accentColor) }
                Spacer()
                if let actual = day.actual, !day.state.isEmpty, day.state != "future" {
                    Text("\(Won.compact(actual)) / ")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(tint)
                }
                Text(Won.compact(isPast ? day.base : day.planned))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
            if !isPast {
                ForEach(day.items) { item in
                    HStack(spacing: 8) {
                        Circle().fill(color(for: item.category)).frame(width: 6, height: 6)
                        Text(item.category).font(.footnote)
                        if let times = item.times, times > 0 {
                            Text("\(times)번").font(.caption2).foregroundStyle(.secondary)
                        }
                        if let hint = item.hint, !hint.isEmpty {
                            Text(hint).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text(Won.plain(item.amount)).font(.footnote).monospacedDigit()
                    }
                }
            }
            ForEach(day.fixed ?? []) { f in
                HStack(spacing: 8) {
                    Image(systemName: f.paid == true ? "checkmark.circle.fill" : f.overdue == true ? "clock.badge.exclamationmark" : "pin")
                        .font(.caption2)
                        .foregroundStyle(f.paid == true ? Color.green : f.overdue == true ? Color.orange : Color.secondary)
                    Text(f.name).font(.footnote).lineLimit(1)
                    if f.overdue == true, let due = f.dueDay {
                        Text("\(due)일 예정 · 아직 안 나감").font(.caption2).foregroundStyle(.orange)
                    } else {
                        Text("고정비").font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 6)
                    Text(Won.plain(f.amount)).font(.footnote).monospacedDigit()
                }
            }
            ForEach(day.big ?? []) { b in
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle").font(.caption2).foregroundStyle(.orange)
                    Text(b.merchant).font(.footnote).lineLimit(1)
                    Text("큰 지출 · 예비비").font(.caption2).foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    Text(Won.plain(b.amount)).font(.footnote).monospacedDigit()
                }
            }
        }
        .padding(14)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            if isToday {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.accentColor, lineWidth: 1.5)
            }
        }
        .opacity(isPast ? 0.75 : 1)
    }
}
