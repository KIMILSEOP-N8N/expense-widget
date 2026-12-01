import SwiftUI

// MARK: - 이번 달 계획 (오른쪽 위 📅 → 시트)
//
// 서버(worker/src/plan.js)가 지난 달들의 패턴으로 이번 달 예산을 날짜별·항목별로 나눠 보낸다.
// 맨 위 요약(예산 = 고정비 + 큰 지출 예비비 + 하루하루 생활비), 그 아래 날짜별 카드 — 오늘 카드로 바로 내려간다.
// 2026-12-01 사용자: "일별로 그냥 이거 이거 계획을 다 세워줬으면".

struct PlanScreen: View {
    let plan: MonthPlan
    @Environment(\.dismiss) private var dismiss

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

    private var summaryCard: some View {
        MonoCard(label: "\(monthNumber)월 예산", tag: plan.budgetSuggested == true ? "제안 · 최근 3개월의 90%" : "내가 정한 예산") {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Won.plain(plan.budget))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("원").font(.callout).foregroundStyle(.secondary)
            }
            if plan.budgetSuggested == true {
                Text("설정(⚙︎)에서 이번 달 예산을 정하면 그 금액에 맞춰 다시 짜요")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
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
                    Image(systemName: f.paid == true ? "checkmark.circle.fill" : "pin")
                        .font(.caption2)
                        .foregroundStyle(f.paid == true ? Color.green : Color.secondary)
                    Text(f.name).font(.footnote)
                    Text("고정비").font(.caption2).foregroundStyle(.secondary)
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
