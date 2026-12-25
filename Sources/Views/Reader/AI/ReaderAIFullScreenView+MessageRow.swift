import SwiftUI

/// Một dòng tin của khung chat — tách khỏi `ReaderAIFullScreenView.swift` theo mẫu `X+Feature.swift`.
extension ReaderAIFullScreenView {
    @ViewBuilder
    internal func messageRow(_ message: AIChatMessage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if message.role == .user {
                Spacer(minLength: 32)
                AIMarkdownMessageView(content: message.content, isUser: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(red: 36/255.0, green: 44/255.0, blue: 56/255.0))
                    .cornerRadius(16)
                    .contextMenu {
                        Button {
                            ClipboardCopier.copy(message.content)
                        } label: {
                            Label("Sao chép tin nhắn", image: AppGlyph.copy.assetName)
                        }

                        if ReaderAINameReviewSheet.hasDictionaryEntries(in: message.content) {
                            Button {
                                nameReviewTarget = ReaderAINameReviewSheet.Target(content: message.content, messageId: message.id, struckKeys: message.struckNameKeys ?? [])
                            } label: {
                                Label("Thêm vào VP / Name riêng", systemImage: "tag")
                            }
                        }
                    }
            } else {
                // Tin lỗi cần mở trang của provider web (captcha Chế độ AI 1.3.609, ChatGPT Web 1.3.971): nền đỏ nhạt + nút.
                let needsVerification = !message.isStreaming && AIWebRecoveryButtons.applies(to: message.content)
                VStack(alignment: .leading, spacing: 8) {
                    if let steps = message.toolSteps, !steps.isEmpty {
                        ReaderAIToolStepsView(steps: steps, isRunning: message.isStreaming)
                    }

                    if message.isStreaming && message.content.isEmpty {
                        ReaderAIThinkingIndicatorView()
                    } else if !message.content.isEmpty {
                        AIMarkdownMessageView(content: message.content, isUser: false)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(needsVerification ? Color.red.opacity(0.15) : Color(UIColor.secondarySystemBackground))
                            .cornerRadius(16)
                            .contextMenu {
                                Button {
                                    ClipboardCopier.copy(message.content)
                                } label: {
                                    Label("Sao chép tin nhắn", image: AppGlyph.copy.assetName)
                                }

                                if ReaderAINameReviewSheet.hasDictionaryEntries(in: message.content) {
                                    Button {
                                        nameReviewTarget = ReaderAINameReviewSheet.Target(content: message.content, messageId: message.id, struckKeys: message.struckNameKeys ?? [])
                                    } label: {
                                        Label("Thêm vào VP / Name riêng", systemImage: "tag")
                                    }
                                }
                            }
                    } else if !message.isStreaming {
                        // Tin đã xong mà rỗng (phiên lưu trước 1.3.506): hiện rõ thay vì ẩn — ẩn là "mất tích".
                        Text("(Không có nội dung)")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                    }

                    if !message.isStreaming, let steps = message.toolSteps, ReaderAIToolOutputView.applies(to: steps) {
                        ReaderAIToolOutputView(
                            steps: steps,
                            content: message.content,
                            onRetry: message.id == currentSession.messages.last?.id && !isStreaming && !isBatchExtracting
                                ? { regenerateAnswer(of: message.id) } : nil,
                            onOpenLink: { openedWebLink = $0 },
                            onOpenItem: { openSourceItem($0.id) }
                        )
                    }

                    if let actions = message.harnessActions, !actions.isEmpty {
                        ReaderAIActionPlanCardView(
                            actions: actions,
                            mode: currentSession.mode,
                            isLocked: message.isStreaming,
                            onApprove: { approveActions($0, in: message.id) },
                            onReject: { rejectActions($0, in: message.id) }
                        )
                    }

                    if needsVerification {
                        AIWebRecoveryButtons(text: message.content)
                    }

                    if !message.isStreaming, message.quickCommand == nil {
                        ReaderAIChapterButtonsRow(content: message.content, onOpen: openChapter)
                    }

                    if let kind = message.quickCommand, !message.isStreaming {
                        ReaderAIQuickCommandFooter(kind: kind, content: message.content) { showingBookDictionary = true }
                    }

                    // Câu trả lời không trọn vẹn: chỉ tin cuối còn viết tiếp / trả lời lại được.
                    if let notice = message.notice, !message.isStreaming {
                        ReaderAIAnswerNoticeRow(
                            notice: notice,
                            showsAction: message.id == currentSession.messages.last?.id && !isStreaming && !isBatchExtracting,
                            onContinue: { continueAnswer(of: message.id) },
                            onRetry: { regenerateAnswer(of: message.id) }
                        )
                    }

                    // Quét tên riêng còn lượt vẫn lỗi sau vòng tự thử lại (1.3.527): nút ngay dưới đúng tin kết quả.
                    if let retry = nameScanRetry, retry.messageId == message.id, !isStreaming, !isBatchExtracting {
                        ReaderAINameScanRetryButton(failedCount: retry.failedCount) { retryFailedNameScanBatches() }
                    }
                }
                Spacer(minLength: 32)
            }
        }
        .padding(.horizontal, 12)
    }
}
