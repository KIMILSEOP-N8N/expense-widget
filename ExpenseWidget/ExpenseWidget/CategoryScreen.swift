import SwiftUI
import Charts

// MARK: - 카테고리 화면 (오른쪽 위 ◔ 아이콘 → 시트)
//
// 2026-09-25에 메인 화면에서 빼서 따로 여는 메뉴로 옮겼다(사용자 요청). 도넛은 amicro Mono Charts의
// Rounded Donut(둥근 끝·조각 사이 간격·가운데 숫자) 참고. 카테고리를 누르면(도넛 조각이든 목록 줄이든)
// 이번 달 그 카테고리 내역이 펼쳐지고 나머지는 흐려진다. preflight.html 의 renderCategories()와 같은 구성.

struct CategoryScreen: View {
    let summary: Summary
    @Environment(\.dismiss) private var dismiss
    @State private var openCategory: String?
    @State private var angleSelection: Int?

    private var categories: [CategoryTotal] { summary.byCategory }
    private var positiveSum: Int { max(1, categories.reduce(0) { $0 + max(0, $1.amount) }) }
    private var allTransactions: [Transaction] { summary.transactions ?? summary.recent }
    private var isComplete: Bool { summary.transactions != nil }

    /// 도넛 조각 — 큰 것 7개 + 나머지는 "그 외" 하나로(조각이 너무 잘아지지 않게). 목록은 전부 보여준다.
    private struct Slice: Identifiable {
        let name: String
        let amount: Int
        let isRest: Bool
        var id: String { name }
    }

    private var slices: [Slice] {
        let positive = categories.filter { $0.amount > 0 }
        let head = positive.prefix(7).map { Slice(name: $0.name, amount: $0.amount, isRest: false) }
        let rest = positive.dropFirst(7).reduce(0) { $0 + $1.amount }
        return rest > 0 ? head + [Slice(name: "그 외", amount: rest, isRest: true)] : head
    }

    private func share(_ amount: Int) -> Double { Double(max(0, amount)) / Double(positiveSum) }
    private func percent(_ amount: Int) -> Int { Int((share(amount) * 100).rounded()) }

    var body: some View {
        NavigationStack {
            ScrollView {
                MonoCard(label: "카테고리", tag: categories.isEmpty ? nil : "\(categories.count)개") {
                    if categories.isEmpty {
                        Text("이번 달 내역이 아직 없어요.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        donut.stage(padding: 14)
                        VStack(spacing: 0) {
                            ForEach(categories) { category in
                                row(category)
                                if openCategory == category.name {
                                    items(for: category)
                                }
                                if category.id != categories.last?.id {
                                    Divider()
                                }
                            }
                        }
                    }
                } footer: {
                    if let top = categories.first {
                        HStack {
                            Text("최다 \(top.name) \(percent(top.amount))%")
                            Spacer()
                            Text("합계 \(Won.plain(summary.total))원")
                        }
                    }
                }
                .padding(16)
            }
            .background(AppColor.background)
            .navigationTitle("카테고리")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
            }
            .sensoryFeedback(.selection, trigger: openCategory)
        }
    }

    private func toggle(_ name: String) {
        withAnimation(.snappy) {
            openCategory = openCategory == name ? nil : name
        }
    }

    // MARK: 도넛

    private var centerTitle: String {
        if let open = openCategory, let category = categories.first(where: { $0.name == open }) {
            return "\(percent(category.amount))%"
        }
        return Won.compact(summary.total)
    }

    private var centerSubtitle: String { openCategory ?? "이번 달 합계" }

    private var donut: some View {
        Chart(slices) { slice in
            SectorMark(angle: .value("금액", slice.amount), innerRadius: .ratio(0.64), angularInset: 1.5)
                .cornerRadius(5)
                .foregroundStyle(slice.isRest ? Color.secondary.opacity(0.35) : color(for: slice.name))
                .opacity(openCategory == nil || openCategory == slice.name ? 1 : 0.22)
        }
        .chartLegend(.hidden)
        .chartAngleSelection(value: $angleSelection)
        .chartBackground { proxy in
            GeometryReader { geo in
                if let anchor = proxy.plotFrame {
                    let frame = geo[anchor]
                    VStack(spacing: 2) {
                        Text(centerTitle)
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(centerSubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .position(x: frame.midX, y: frame.midY)
                }
            }
        }
        .frame(height: 190)
        .onChange(of: angleSelection) { old, value in
            // 손가락을 댄 순간 한 번만(끌며 지나가는 조각마다 열렸다 닫히지 않게)
            guard old == nil, let value, let hit = slice(at: value), !hit.isRest else { return }
            toggle(hit.name)
        }
        .accessibilityLabel("카테고리 비율 도넛")
    }

    /// 도넛에서 누른 자리(누적 금액) → 조각
    private func slice(at value: Int) -> Slice? {
        var running = 0
        for slice in slices {
            running += slice.amount
            if value <= running { return slice }
        }
        return nil
    }

    // MARK: 목록

    private func row(_ category: CategoryTotal) -> some View {
        let isOpen = openCategory == category.name
        return Button {
            toggle(category.name)
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Circle().fill(color(for: category.name)).frame(width: 8, height: 8)
                    Text(category.name)
                    Text("\(category.count)건")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Spacer()
                    Text(Won.plain(category.amount))
                        .monospacedDigit()
                        .fontWeight(.medium)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                HStack(spacing: 8) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.07))
                            Capsule()
                                .fill(color(for: category.name))
                                .frame(width: max(3, geo.size.width * share(category.amount)))
                        }
                    }
                    .frame(height: 4)
                    Text("\(percent(category.amount))%")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }
                .padding(.leading, 16)
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(openCategory != nil && !isOpen ? 0.5 : 1)   // 펼친 것에 초점, 나머지는 흐리게
    }

    private func items(for category: CategoryTotal) -> some View {
        let list = allTransactions.filter { ($0.category ?? "기타") == category.name }
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(list) { tx in
                TransactionRow(tx: tx)
            }
            if list.isEmpty {
                Text("이 카테고리 내역을 찾지 못했습니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }
            if !isComplete {
                Text("지금 서버는 최근 20건만 보내줘서 일부만 보일 수 있어요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }
        }
        .padding(.leading, 16)
        .padding(.bottom, 6)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}
