import SwiftUI

// MARK: - 데이터 신선도 (요약 카드 아래쪽) + 「뱅크샐러드 불러오기」
//
// 서버 정기 확인(하루 여섯 번)은 2026-09-27에 없앴다(사용자: "버튼으로만"). 뱅크샐러드에서 내보낸 뒤 여기
// 버튼을 누르면 서버가 그 자리에서 메일을 읽는다. preflight.html의 freshnessHtml()과 같은 규칙 — 목업을 고치면 여기도.

enum Freshness {
    /// "2026-09-25 09:00" → "9/25 09:00"
    static func shortKst(_ text: String) -> String {
        let parts = text.split(separator: " ")
        guard parts.count == 2 else { return text }
        let ymd = parts[0].split(separator: "-")
        guard ymd.count == 3, let m = Int(ymd[1]), let d = Int(ymd[2]) else { return text }
        return "\(m)/\(d) \(parts[1])"
    }
}

struct FreshnessFooter: View {
    let summary: Summary
    var importing = false
    var importNotice: ExpenseViewModel.ImportNotice?
    var onImport: (() -> Void)?

    private var exportDate: Date? { KST.parse(summary.exportedAt) }
    private var updated: String { Freshness.shortKst(summary.updatedAtKst) }

    private var exportLine: String {
        exportDate.map { "\(KST.short($0)) 내보냄" } ?? "뱅크샐러드 내보낸 적 없음"
    }

    private var warnings: [String] {
        var list: [String] = []
        if summary.stale == true {
            list.append(exportDate.map { "뱅크샐러드 내보내기 \(KST.daysAgo($0))일 지남" } ?? "뱅크샐러드 내보낸 적 없음")
        }
        return list
    }

    private var noticeColor: Color {
        switch importNotice?.kind {
        case .done: .green
        case .noNewMail: .orange
        case .failed: .red
        case nil: .secondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(warnings, id: \.self) { WarningBox(text: $0) }
            Divider().padding(.vertical, 2)
            HStack(spacing: 6) {
                LiveDot(ok: warnings.isEmpty)
                Text("\(updated) 갱신")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                if let onImport {
                    Button(action: onImport) {
                        HStack(spacing: 5) {
                            if importing {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(importing ? "불러오는 중" : "뱅크샐러드 불러오기")
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AppColor.stage, in: Capsule())
                        .overlay(Capsule().strokeBorder(AppColor.hairlineStrong))
                    }
                    .buttonStyle(.plain)
                    .disabled(importing)
                    .sensoryFeedback(.success, trigger: importNotice?.kind == .done)
                }
            }
            if let importNotice {
                Text(importNotice.text)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(noticeColor)
                    .transition(.opacity)
            }
            Text(exportLine)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
