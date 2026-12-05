import SwiftUI

/// Cụm badge sau chữ Hán của một hàng thẻ duyệt (`ReaderAINameReviewCardView`): badge loại, NE (đã có trong Name riêng /
/// chung), VP (đã có trong VietPhrase), KHÁC (đã có nhưng nghĩa khác nghĩa đang áp dụng, 1.3.1241), "đoán" (nghĩa do máy
/// đoán), "N lần". Tách khỏi thẻ để thẻ giữ dưới 400 dòng.
///
/// `colorsCategory` (chỉ luồng "Lọc name local"): badge loại có màu theo nhóm (`LocalNameFilterCategoryBadge`) với bốn
/// nhãn Nhân danh / Địa danh / Tổ chức / Thuật ngữ, nhãn khác giữ xám. Luồng AI (`false`): badge xám như cũ — nhãn AI có
/// thể trùng chữ ("Địa danh") nhưng không đổi màu.
struct ReaderAINameReviewBadges: View {
    let item: AIExtractedName
    let colorsCategory: Bool

    /// Màu nhóm "khác nghĩa" — badge KHÁC và chữ "· đang:" ở dòng nghĩa của thẻ.
    static let differentMeaningColor = Color(red: 1.0, green: 122 / 255.0, blue: 184 / 255.0)

    var body: some View {
        if colorsCategory {
            LocalNameFilterCategoryBadge(label: item.category)
        } else {
            Text(item.category)
                .font(.system(size: 9, weight: .semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color(white: 0.25))
                .foregroundColor(.white)
                .cornerRadius(4)
                .fixedSize(horizontal: true, vertical: false)
        }

        if item.hasInBookNames {
            Text("NE")
                .font(.system(size: 9, weight: .bold))
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(Color.red.opacity(0.25))
                .foregroundColor(.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.red.opacity(0.8), lineWidth: 0.8)
                )
                .cornerRadius(4)
                .fixedSize(horizontal: true, vertical: false)
        }

        if item.hasInBookVP {
            Text("VP")
                .font(.system(size: 9, weight: .bold))
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(Color(red: 0.3, green: 0.6, blue: 0.9).opacity(0.25))
                .foregroundColor(.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color(red: 0.45, green: 0.75, blue: 1.0).opacity(0.8), lineWidth: 0.8)
                )
                .cornerRadius(4)
                .fixedSize(horizontal: true, vertical: false)
        }

        // Đã có trong Name / VP nhưng nghĩa khác (anh Bửu 2026-12-05, mockup https://claude.ai/artifact/1Wa6YRT7dqDbyJroLRHQw3):
        // viền hồng — tránh cam (Tổ chức), vàng ("đoán"), đỏ (NE), xanh (VP). Nghĩa đang dùng ghi ở dòng nghĩa ("· đang: …").
        if item.meaningDiffers {
            Text("KHÁC")
                .font(.system(size: 9, weight: .bold))
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .foregroundColor(Self.differentMeaningColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Self.differentMeaningColor.opacity(0.75), lineWidth: 0.8)
                )
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel("nghĩa khác từ điển")
        }

        // Nghĩa do máy đoán (Lọc name local, "Ưu tiên tên Latin": 伽罗斯 ⇒ Garos) — nhãn viền vàng để anh kiểm lại (mockup
        // https://claude.ai/artifact/UjY2CA9eEaThdo96xSgoiz khung 2). Sửa nghĩa ở màn Sửa từ thì mất nhãn (`+Edit`).
        if item.isGuessedMeaning {
            Text("đoán")
                .font(.system(size: 9, weight: .bold))
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .foregroundColor(.yellow)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.yellow.opacity(0.7), lineWidth: 0.8)
                )
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel("nghĩa do máy đoán")
        }

        if item.occurrenceCount > 1 {
            Text("\(item.occurrenceCount) lần")
                .font(.system(size: 9))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: true, vertical: false)
        }
    }
}
