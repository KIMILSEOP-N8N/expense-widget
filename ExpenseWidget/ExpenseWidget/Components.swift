import SwiftUI

// MARK: - 앱 화면 공통 부품
//
// 카드 디자인은 amicro(https://amicro.vercel.app) Mono Charts를 참고했다 — 작은 제목 + 알약 태그,
// 큰 숫자, 안쪽 '무대'(차트 자리), 고정폭 글씨 꼬리말. preflight.html 의 .m-card 계열과 같은 구성이니
// 목업을 고치면 여기도 같이 고친다.

enum AppColor {
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    /// 카드 안쪽 차트 자리 — 어두운 화면에선 카드보다 한 단계 더 어둡게(amicro 참고)
    static let stage = Color(light: 0xF2F2F7, dark: 0x0E0E0F)
    static let hairline = Color.primary.opacity(0.06)
    static let hairlineStrong = Color.primary.opacity(0.12)
}

extension PaceLevel {
    var tint: Color {
        switch self {
        case .good: .green
        case .warning: .orange
        case .critical: .red
        }
    }
}

/// 카드: 작은 제목(+알약 태그) / 내용 / (있으면) 가는 선 아래 고정폭 꼬리말
struct MonoCard<Content: View, Footer: View>: View {
    let label: String
    var tag: String?
    let content: Content
    let footer: Footer

    init(label: String, tag: String? = nil, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.label = label
        self.tag = tag
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !label.isEmpty || !(tag ?? "").isEmpty {
            HStack(spacing: 8) {
                // 빈 제목이면 태그만(메인 요약 카드 — 화면 제목 "이번 달 지출"과 겹쳐서 뺐다)
                if !label.isEmpty {
                    Text(label)
                        .font(.caption.weight(.bold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                }
                if let tag, !tag.isEmpty { MonoTag(text: tag) }
                Spacer(minLength: 0)
            }
            }
            content
            if Footer.self != EmptyView.self {
                Divider()
                footer
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(AppColor.hairline))
    }
}

extension MonoCard where Footer == EmptyView {
    init(label: String, tag: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(label: label, tag: tag, content: content, footer: { EmptyView() })
    }
}

/// 제목 옆 알약 태그("9월 1–25일", "20건")
struct MonoTag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, design: .monospaced))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(AppColor.stage, in: Capsule())
            .overlay(Capsule().strokeBorder(AppColor.hairlineStrong))
    }
}

extension View {
    /// 카드 안쪽 차트 자리(무대)
    func stage(padding: CGFloat = 12) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(AppColor.stage, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(AppColor.hairline))
    }

    /// 불러오는 동안 회색 자리표시 위로 빛이 지나가게(amicro Loaders의 Skeleton·Shimmer 참고)
    func shimmering(_ active: Bool = true) -> some View {
        modifier(Shimmer(active: active))
    }
}

struct Shimmer: ViewModifier {
    let active: Bool
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if active && !reduceMotion {
            content
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, .white.opacity(0.28), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.5)
                            .offset(x: phase * geo.size.width * 1.5)
                    }
                    .allowsHitTesting(false)
                }
                .onAppear {
                    withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1 }
                }
        } else {
            content
        }
    }
}

/// 살아 있는 점 — 정상은 초록, 주의가 필요하면 주황. 천천히 숨쉬듯 깜빡인다.
struct LiveDot: View {
    let ok: Bool

    var body: some View {
        Image(systemName: "circle.fill")
            .font(.system(size: 7))
            .foregroundStyle(ok ? Color.green : Color.orange)
            .symbolEffect(.breathe)
    }
}

/// 주황 경고 상자(내보내기 오래됨·불러오기 실패)
struct WarningBox: View {
    let text: String
    var systemImage = "exclamationmark.triangle.fill"
    var tint: Color = .orange

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: systemImage)
        }
        .font(.caption)
        .foregroundStyle(tint)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - 거래 한 줄

/// 「지출에서 빼기」 동작 — ContentView가 넣어 준다(없으면 길게 눌러도 메뉴가 안 뜬다). on=false면 되돌리기.
struct ExcludeActionKey: EnvironmentKey {
    static let defaultValue: ((Transaction, Bool) -> Void)? = nil
}

extension EnvironmentValues {
    var excludeAction: ((Transaction, Bool) -> Void)? {
        get { self[ExcludeActionKey.self] }
        set { self[ExcludeActionKey.self] = newValue }
    }
}

/// 「카테고리 바꾸기」 — 고를 수 있는 목록과 동작(category가 nil이면 원래 카테고리로)
struct CategoryAction {
    let options: [String]
    let apply: (Transaction, String?) -> Void
}

struct CategoryActionKey: EnvironmentKey {
    static let defaultValue: CategoryAction? = nil
}

extension EnvironmentValues {
    var categoryAction: CategoryAction? {
        get { self[CategoryActionKey.self] }
        set { self[CategoryActionKey.self] = newValue }
    }
}

/// 최근 내역·캘린더 날짜 상세·카테고리 펼침이 같이 쓰는 한 줄.
/// 길게 누르면 「지출에서 빼기」 — 내 다른 계좌로 옮긴 돈처럼 지출이 아닌 결제를 직접 뺀다(2026-11-25 사용자 요청).
struct TransactionRow: View {
    let tx: Transaction
    var showDate = true
    @Environment(\.excludeAction) private var excludeAction
    @Environment(\.categoryAction) private var categoryAction

    private var meta: String {
        let when = showDate ? "\(tx.shortDate) \(tx.time)" : tx.time
        var parts = [when]
        let source = SourceName.display(tx.source)
        if !source.isEmpty { parts.append(source) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(color(for: tx.category ?? "기타")).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(tx.merchant).lineLimit(1)
                    TransactionTags(tx: tx)
                }
                Text(meta)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let foreign = tx.foreignLine {
                    Text(foreign)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.orange)
                }
            }
            Spacer(minLength: 8)
            Text(Won.plain(tx.amount))
                .monospacedDigit()
                .fontWeight(.medium)
                .foregroundStyle(tx.isRefund ? Color.green : Color.primary)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .contextMenu {
            // 카테고리 바꾸기 — 가게 이름으로 기억해 같은 가게는 지난 달·앞으로도 그 카테고리로
            if let categoryAction, !tx.isReturned {
                Menu {
                    ForEach(categoryAction.options, id: \.self) { name in
                        Button {
                            categoryAction.apply(tx, name)
                        } label: {
                            if name == tx.category { Label(name, systemImage: "checkmark") } else { Text(name) }
                        }
                    }
                    if tx.categoryByUser == true {
                        Divider()
                        Button("원래 카테고리로") { categoryAction.apply(tx, nil) }
                    }
                } label: {
                    Label("카테고리 바꾸기 · \(tx.category ?? "기타")", systemImage: "tag")
                }
            }
            // 돌려받은 돈 줄은 받은 돈 화면에서 체크를 풀어야 한다
            if let excludeAction, !tx.isReturned {
                Button(role: .destructive) {
                    excludeAction(tx, true)
                } label: {
                    Label("지출에서 빼기", systemImage: "minus.circle")
                }
            }
        }
    }
}

/// 최근 내역 맨 아래 「지출에서 뺀 내역 N건」 — 접어 두고, 펼치면 한 줄씩 「되돌리기」
struct ExcludedSection: View {
    let items: [Transaction]
    @Environment(\.excludeAction) private var excludeAction
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            Button {
                withAnimation(.snappy) { open.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .rotationEffect(.degrees(open ? 90 : 0))
                    Text("지출에서 뺀 내역 \(items.count)건")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    Text("\(Won.plain(items.reduce(0) { $0 + $1.amount }))원")
                        .font(.caption)
                        .monospacedDigit()
                }
                .foregroundStyle(.secondary)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                ForEach(items) { tx in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tx.merchant).lineLimit(1).strikethrough().foregroundStyle(.secondary)
                            Text("\(tx.shortDate) \(tx.time) · \(SourceName.display(tx.source))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text(Won.plain(tx.amount))
                            .monospacedDigit()
                            .strikethrough()
                            .foregroundStyle(.secondary)
                        if let excludeAction {
                            Button("되돌리기") { excludeAction(tx, false) }
                                .font(.caption.weight(.semibold))
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 6)
                    if tx.id != items.last?.id { Divider() }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.top, 4)
        #if DEBUG
        // 개발용: `SIMCTL_CHILD_OPEN_PICKER=1`이면 펼친 채로
        .onAppear { if ProcessInfo.processInfo.environment["OPEN_PICKER"] == "1" { open = true } }
        #endif
    }
}

/// 목록 표시: [돌려받음] 받은 돈에서 체크한 입금, [취소] 취소·환불, [문자] 뱅크샐러드 확인 전이라 결제 문자로만 잡힌 결제, [추정] 해외결제 환율 환산액
struct TransactionTags: View {
    let tx: Transaction

    var body: some View {
        if tx.isReturned { TagLabel(text: "돌려받음", tint: .green) }
        else if tx.isRefund { TagLabel(text: "취소", tint: .green) }
        if tx.isFromSms { TagLabel(text: "문자", tint: .accentColor) }
        if tx.isEstimated { TagLabel(text: "추정", tint: .orange) }
    }
}

struct TagLabel: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .foregroundStyle(tint)
            .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .fixedSize()
    }
}
