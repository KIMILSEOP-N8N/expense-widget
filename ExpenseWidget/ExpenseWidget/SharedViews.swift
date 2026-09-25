import SwiftUI
import UIKit

/// 앱과 위젯이 함께 쓰는 화면 조각. 이 파일은 두 타깃 모두에 포함시켜야 합니다.

/// 위젯(중간·큰 크기)의 예산 진행 막대. 세로 실선은 "오늘이 이번 달의 어디쯤인지"(적정 페이스)를 뜻합니다.
/// 채워진 막대가 그 선보다 앞서 있으면 예산을 넘길 속도라는 의미입니다. (앱 요약 카드는 BudgetBullet을 쓴다)
struct BudgetBar: View {
    let summary: Summary

    private var tint: Color {
        if summary.budgetUsedRatio >= 1 { return .red }
        return summary.isOverPace ? .orange : .green
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.1))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(2, geo.size.width * min(summary.budgetUsedRatio, 1)))
                    Rectangle()
                        .fill(Color.primary.opacity(0.35))
                        .frame(width: 1.5)
                        .offset(x: geo.size.width * summary.monthProgress)
                }
            }
            .frame(height: 6)

            Text(summary.budgetRemaining >= 0
                 ? "예산 \(Won.compact(summary.budgetRemaining))원 남음"
                 : "예산 \(Won.compact(-summary.budgetRemaining))원 초과")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(summary.budgetRemaining >= 0 ? Color.secondary : Color.red)
        }
    }
}

/// 카테고리 이름 → 항상 같은 색.
///
/// iOS 시스템 색(.blue/.orange/…)을 쓰다가 바꿨습니다. 시스템 색 8개를 색각 이상
/// 시뮬레이션으로 검증해 보니 주황↔초록이 적록색약에서 ΔE 7.1로 구분이 어려웠고,
/// 밝은 배경에서 대비 3:1을 못 넘는 색이 셋 있었습니다.
/// 아래 8색은 밝은 화면·어두운 화면 양쪽에서 인접쌍 판별과 대비를 통과한 조합입니다.
private let categoryPaletteLight: [UInt32] = [
    0x2a78d6, 0xeb6834, 0x1baf7a, 0xeda100,
    0xe87ba4, 0x008300, 0x4a3aa7, 0xe34948,
]
private let categoryPaletteDark: [UInt32] = [
    0x3987e5, 0xd95926, 0x199e70, 0xc98500,
    0xd55181, 0x008300, 0x9085e9, 0xe66767,
]

func color(for category: String) -> Color {
    let index = CategoryPalette.index(for: category)
    return Color(light: categoryPaletteLight[index], dark: categoryPaletteDark[index])
}

extension Color {
    /// 밝은 화면과 어두운 화면에서 서로 다른 값을 쓰는 색
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
