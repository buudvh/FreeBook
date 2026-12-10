import SwiftUI

/// Danh sách bộ name của lần lấy đang mở — mockup N3 (plan `2026-12-10-plan-name-extension.md`). Mỗi bộ một thẻ: tên,
/// "T dòng · giữ G · loại L · mới M", một dòng xem trước, badge "✓ Đã lưu N"; bộ lỗi = thẻ chữ đỏ + "Mở link lỗi". Chạm
/// thẻ ⇒ duyệt bộ đó (`NameSourceSession.openPack`). ↻ (lấy lại) và nút ‹ do màn gốc gắn.
struct NameSourcePackListView: View {
    let session: NameSourceSession
    let onOpenErrorLink: (SourceErrorLink) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if let run = session.run {
                    Text(summary(run))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                    if run.packs.isEmpty {
                        Text("Tiện ích không trả bộ name nào cho truyện này.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .padding(.vertical, 12)
                    }
                    ForEach(run.packs) { pack in
                        if pack.hasError {
                            errorCard(pack)
                        } else {
                            packCard(pack, review: run.review(for: pack.id))
                        }
                    }
                }
            }
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.vertical, 12)
        }
        .overlay {
            if session.fetchState == .loading {
                ProgressView("Đang lấy lại…")
                    .padding(16)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    /// "<tên truyện> · <tiện ích> · N nguồn, M lỗi".
    private func summary(_ run: NameSourceRun) -> String {
        let failed = run.packs.filter(\.hasError).count
        let sources = Set(run.packs.map(\.source)).count
        var parts = [run.bookTitle, run.extensionName].filter { !$0.isEmpty }
        parts.append(failed > 0 ? "\(sources) nguồn, \(failed) lỗi" : "\(sources) nguồn")
        return parts.joined(separator: " · ")
    }

    private func packCard(_ pack: NameSourcePack, review: NameSourceRun.PackReview?) -> some View {
        Button {
            session.openPack(pack)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(pack.displayTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if let saved = review?.savedCount {
                        Text("✓ Đã lưu \(saved)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.green)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.green.opacity(0.6)))
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.secondary)
                }
                if let review {
                    Text("\(review.totalLines) dòng · giữ \(review.keptCount) · loại \(review.removedCount) · mới \(review.newCount)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(preview(review))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Ba hàng giữ đầu tiên: "萧炎=Tiêu Viêm · 药老=Dược Lão · …".
    private func preview(_ review: NameSourceRun.PackReview) -> String {
        let kept = review.names.filter { $0.localStrike == nil }
        let shown = kept.prefix(3).map { "\($0.original)=\($0.suggestedMeaning)" }
        return shown.joined(separator: " · ") + (kept.count > 3 ? " · …" : "")
    }

    private func errorCard(_ pack: NameSourcePack) -> some View {
        let link = SourceErrorLink(url: pack.link, origin: .failedFetch)
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(pack.displayTitle) · không tải được")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.red)
                .lineLimit(1)
            HStack(spacing: 8) {
                Text(pack.error ?? "")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let link {
                    Button("Mở link lỗi") { onOpenErrorLink(link) }
                        .font(.caption.weight(.semibold))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }
}
