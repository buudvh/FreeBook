import SwiftUI

/// Màn hình AI Agent Harness Toàn Màn Hình trong Reader.
public struct ReaderAIFullScreenView: View {
    @Environment(\.dismiss) internal var dismiss

    public let bookId: String
    public let bookTitle: String
    public let chapterIndex: Int
    public let chapterTitle: String
    public let currentChapterRawContent: String
    /// Cấu hình dịch của Reader cho truyện (1.3.603) — sheet quét tên riêng dịch tên chương theo nó.
    public let translatesChapterTitles: Bool
    public let convertsTraditionalToSimplified: Bool
    /// Mở chương từ link trong câu trả lời — Reader đang ở dưới màn này tự nhảy; `nil` khi màn mở từ hub.
    internal var onOpenChapter: ((Int) -> Void)?

    @State internal var currentSession: AIChatSession
    @State internal var inputText: String = ""
    @State internal var isStreaming: Bool = false
    @State internal var streamingTask: Task<Void, Never>? = nil

    @State internal var isBatchExtracting: Bool = false
    @State internal var batchProgress: AINameScanProgress? = nil
    @State internal var batchExtractionTask: Task<Void, Never>? = nil
    @State internal var batchExtractedNames: [AIExtractedName] = []
    @State internal var nameScanRetry: AIRuntimeCoordinator.NameScanRetryInfo? = nil

    @State internal var showingSettings: Bool = false
    @State private var showingOptionsMenu: Bool = false // Ngăn kéo "…"
    @State internal var showingSessionList: Bool = false
    @State internal var showingMemorySheet: Bool = false
    /// Chương chọn ở màn Trí nhớ — mở sau khi sheet đóng hẳn.
    @State internal var chapterPickedInMemory: Int? = nil
    /// Kết quả tìm đang mở trang Chi tiết, đẩy vào ngay trong màn AI.
    @State internal var openedSourceItem: AISourceItem? = nil
    /// Trang web AI dẫn nguồn, đang mở trong trình duyệt của app.
    @State internal var openedWebLink: AIExtensionToolOutput.Link? = nil
    @State internal var showingTools: Bool = false // "Công cụ AI"
    @State internal var showingBookDictionary: Bool = false
    @State internal var showingBatchPromptSheet: Bool = false
    @State internal var nameExtractionPromptForSheet: String = ""
    @State internal var nameReviewTarget: ReaderAINameReviewSheet.Target? = nil
    @State internal var availableProfiles: [AIProviderProfile] = []
    @State internal var selectedProfileId: String = ""
    /// Provider mặc định ở lần đọc cấu hình gần nhất: chỉ khi nó đổi thì đoạn chat mới đổi theo (`reloadSettings`).
    @State internal var knownDefaultProfileId: String = ""
    @State internal var availableModels: [String] = []
    @State internal var selectedModel: String = ""
    /// Model ghim trong phiên đã bị xoá khỏi danh sách của provider ⇒ dòng báo đầu khung chat (`ReaderAIMissingModelBanner`).
    @State internal var missingModelName: String? = nil
    @State internal var selectedMode: AIHarnessMode = .bypass
    @State internal var currentSessionId: UUID = UUID()
    @State internal var isLoadingSession: Bool = true
    @State internal var visibleMessageCount: Int = 20
    /// Tự nạp tin cũ khi cuộn lên đầu (`+OlderMessages`): chỉ bật cho đúng phiên này sau lượt cuộn-xuống-cuối ban đầu.
    @State internal var olderMessagesArmedSessionId: UUID? = nil
    @State internal var isLoadingOlderMessages: Bool = false
    @State internal var isOlderMessagesSentinelNearTop: Bool = false

    internal var displayedMessages: [AIChatMessage] {
        let all = currentSession.messages
        if all.count <= visibleMessageCount {
            return all
        }
        return Array(all.suffix(visibleMessageCount))
    }

    public init(
        bookId: String,
        bookTitle: String,
        chapterIndex: Int,
        chapterTitle: String,
        currentChapterRawContent: String,
        translatesChapterTitles: Bool = false,
        convertsTraditionalToSimplified: Bool = false,
        onOpenChapter: ((Int) -> Void)? = nil
    ) {
        self.bookId = bookId
        self.bookTitle = bookTitle
        self.chapterIndex = chapterIndex
        self.chapterTitle = chapterTitle
        self.currentChapterRawContent = currentChapterRawContent
        self.translatesChapterTitles = translatesChapterTitles
        self.convertsTraditionalToSimplified = convertsTraditionalToSimplified
        self.onOpenChapter = onOpenChapter

        let initialSession = AIChatSession(bookId: bookId, title: "Phiên chat mới")
        self._currentSession = State(initialValue: initialSession)
        self._currentSessionId = State(initialValue: initialSession.id)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Thanh tiến trình khi đang quét toàn bộ chương đã tải
                if isBatchExtracting, let progress = batchProgress {
                    ReaderAIBatchProgressBannerView(
                        progress: progress,
                        foundCount: batchExtractedNames.count,
                        onStop: { cancelBatchExtraction() }
                    )
                }

                if let missingModelName, !isLoadingSession {
                    ReaderAIMissingModelBanner(
                        missingModel: missingModelName,
                        selectedModel: $selectedModel,
                        availableModels: availableModels,
                        onDismiss: { self.missingModelName = nil }
                    )
                }

                // Vùng nội dung tin nhắn chat
                if isLoadingSession {
                    ReaderAISkeletonView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: 12) {
                                // Cuộn lên gần đầu thì tự nạp tin cũ hơn (thay nút "Tải thêm tin nhắn cũ hơn")
                                if currentSession.messages.count > visibleMessageCount {
                                    olderMessagesSentinel(proxy: proxy)
                                }

                                // Badge nén ngữ cảnh nếu session đã compact
                                if currentSession.contextSummary != nil {
                                    HStack(spacing: 6) {
                                        Image(systemName: "brain.head.profile")
                                        Text("Đã tối ưu ngữ cảnh hội thoại cũ")
                                    }
                                    .font(.caption2.bold())
                                    .foregroundColor(.purple)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.purple.opacity(0.1))
                                    .cornerRadius(12)
                                    .padding(.top, 4)
                                }

                                ForEach(displayedMessages) { message in
                                    messageRow(message)
                                        .id(message.id)
                                }

                                // Mốc neo đáy để cuộn chính xác, chống giật/đen màn hình
                                Color.clear
                                    .frame(height: 1)
                                    .id("bottomScrollAnchor")
                            }
                            .padding(.vertical, 12)
                        }
                        .defaultScrollAnchor(.bottom)
                        .coordinateSpace(name: Self.chatScrollSpace)
                        // Mở màn / đổi phiên ⇒ chờ lượt cuộn-xuống-cuối xong rồi mới cho tự nạp tin cũ.
                        .task(id: currentSession.id) { await armOlderMessagesAutoLoad(proxy: proxy) }
                        .scrollDismissesKeyboard(.interactively)
                        .onChange(of: currentSession.messages.count) { _, _ in
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                                withAnimation(.easeOut(duration: 0.25)) {
                                    if let lastId = currentSession.messages.last?.id {
                                        proxy.scrollTo(lastId, anchor: .bottom)
                                    } else {
                                        proxy.scrollTo("bottomScrollAnchor", anchor: .bottom)
                                    }
                                }
                            }
                        }
                    }
                }

                Divider()

                // Thanh gợi ý thao tác nhanh — mờ và khoá khi có lệnh AI đang chạy (chat hoặc quét); Chế độ AI của Google
                // khoá riêng "Dịch mượt raw" (chỉ tóm lược, 1.3.609)
                ReaderAIQuickActionChipsView(
                    isDisabled: isStreaming || isBatchExtracting,
                    disabledActions: isGoogleAIModeSelected ? [.translateSmoothly] : []
                ) { actionType in
                    handleQuickAction(actionType)
                }

                // Vạch cao 0 ngay trên khung nhập: bảng lệnh nhanh neo đáy vào đây nên mọc lên trên, không che ô đang gõ.
                Color.clear
                    .frame(height: 0)
                    .overlay(alignment: .bottom) { slashSuggestions }
                    .zIndex(1)

                // Khung nhập tin nhắn tích hợp Mode Menu, Provider & Model Picker
                ReaderAIInputBarView(
                    inputText: $inputText,
                    selectedMode: $selectedMode,
                    selectedProfileId: $selectedProfileId,
                    selectedModel: $selectedModel,
                    availableProfiles: availableProfiles,
                    availableModels: availableModels,
                    isStreaming: isStreaming,
                    onProfileChanged: { newProfileId in
                        handleProfileChanged(newProfileId)
                    },
                    onSend: { sendUserMessage() },
                    onStop: { stopStreaming() }
                )
            }
            .environment(\.openURL, OpenURLAction { handleMessageLink($0) })
            // Màn toàn màn không vuốt đóng được ⇒ giữ nút ⌄, đứng **trước tiêu đề** bên trái (1.3.1021, anh Bửu: "Màn AI toàn
            // màn của Reader dời ⌄"); tiêu đề "Trợ lý AI" 22pt đậm như tiêu đề trang, tên phiên một dòng nhỏ bên dưới.
            .navigationTitle("Trợ lý AI")
            .navigationBarTitleDisplayMode(.inline)
            // Nền thanh luôn hiện (1.3.1051): bấm Dừng lúc quét tên ⇒ dải tiến độ mất, chat dâng lên lộ qua header trong suốt.
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
                }

                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 0) {
                        HeaderLeadingIconButton(systemName: "chevron.down", accessibilityLabel: "Đóng Trợ lý AI", tint: .white) {
                            dismiss()
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Trợ lý AI")
                                .font(.system(size: PageTitleModifier.fontSize, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .accessibilityAddTraits(.isHeader)
                            Text(currentSession.title)
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .frame(maxWidth: HeaderMetrics.besideLeftButtonTitleMaxWidth, alignment: .leading)
                        .padding(.leading, -HeaderLeadingIconButton.titleOverlap)
                        .allowsHitTesting(false)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showingOptionsMenu = true }) {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: HeaderMetrics.iconFrameWidth, height: 36, alignment: .trailing)
                    }
                    .accessibilityLabel("Tuỳ chọn Trợ lý AI")
                }
            }
            .sideDrawerMenu(isPresented: $showingOptionsMenu, title: "Trợ lý AI") {
                SideDrawerActionRow("Tạo phiên mới", systemImage: "plus", action: startNewChat)
                SideDrawerActionRow("Trí nhớ truyện", systemImage: "brain") { showingMemorySheet = true }
                SideDrawerActionRow("Lịch sử chat", systemImage: "clock.arrow.circlepath") { showingSessionList = true }
                SideDrawerDivider()
                SideDrawerActionRow("Công cụ AI", systemImage: "wrench.and.screwdriver", detail: activeToolLabel) { showingTools = true }
                SideDrawerActionRow("Cài đặt AI", systemImage: "gearshape") { showingSettings = true }
            }
            .sheet(isPresented: $showingSettings) {
                Group {
                    NavigationStack {
                        AISettingsView(isPresentedAsSheet: true)
                    }
                    .presentationDragIndicator(.visible)
                    .onDisappear {
                        reloadSettings()
                    }
                }
                .appGlassSheet()
            }
            .modifier(ReaderAIToolPresentation(
                showingTools: $showingTools, openedWebLink: $openedWebLink,
                profileId: selectedProfileId, model: selectedModel
            ))
            .fullScreenCover(isPresented: $showingBookDictionary) {
                NavigationStack {
                    BookDictionaryView(bookId: bookId, bookName: bookTitle, isPresentedAsSheet: true)
                }
                .opaqueScreenBackground()
            }
            .sheet(isPresented: $showingMemorySheet, onDismiss: openChapterPickedInMemory) {
                Group {
                    BookAIMemorySheet(bookId: bookId, currentChapterIndex: chapterIndex) { index in
                        chapterPickedInMemory = index
                        showingMemorySheet = false
                    }
                }
                .appGlassSheet()
            }
            .sheet(isPresented: $showingSessionList) {
                Group {
                    ReaderAISessionListView(
                        bookId: bookId,
                        currentSessionId: $currentSessionId,
                        onSelectSession: { session in switchToSession(session) },
                        onNewSession: { startNewChat() }
                    )
                }
                .appGlassSheet()
            }
            .sheet(item: $nameReviewTarget) { target in
                Group {
                    ReaderAINameReviewSheet(
                        content: target.content,
                        bookId: bookId,
                        struckKeys: Set(target.struckKeys),
                        onSave: { itemsToSave, isName, mode in
                            saveNamesToDictionary(itemsToSave, isName: isName, mode: mode)
                        },
                        onStrikeName: { key, struck in
                            setNameStruck(key: key, struck: struck, inMessage: target.messageId)
                        },
                        onEditName: { edit in applyNameEdit(edit, toMessage: target.messageId) },
                        exportBookTitle: bookTitle
                    )
                }
                .appGlassSheet()
            }
            .sheet(isPresented: $showingBatchPromptSheet) {
                Group {
                    ReaderAIBatchPromptSheet(
                        settingsPrompt: nameExtractionPromptForSheet,
                        bookId: bookId,
                        chapterIndex: chapterIndex,
                        translatesChapterTitles: translatesChapterTitles,
                        convertsTraditionalToSimplified: convertsTraditionalToSimplified,
                        onStart: { prompt, fromChapterIndex, limit in
                            beginBatchExtraction(with: prompt, fromChapterIndex: fromChapterIndex, limit: limit)
                        }
                    )
                }
                .appGlassSheet()
            }
            .navigationDestination(item: $openedSourceItem) { sourceItemDetail($0) }
            .onReceive(NotificationCenter.default.publisher(for: AISettingsStore.didChangeNotification)) { _ in
                reloadSettings()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("openCurrentlyPlayingReader"))) { _ in
                dismiss()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("navigateReaderToPlayingChapter"))) { _ in
                dismiss()
            }
            // Chỉ trạng thái của **chính truyện này** (1.3.558) — tác vụ của truyện khác không khoá màn này.
            .onReceive(AIRuntimeCoordinator.shared.$runs) { runs in
                applyRunState(runs[bookId])
            }
        }
        .opaqueScreenBackground()
        // Gắn ngoài `NavigationStack`: đẩy / đóng trang Chi tiết không được tính là đóng / mở lại màn AI (nạp lại phiên).
        .onAppear {
            AIRuntimeCoordinator.shared.screenDidAppear(runtimeContext) // ghi ngữ cảnh + `presentedAIBookId` (1.3.969)
            initializeSessionAsync()
        }
        .onDisappear {
            if AIRuntimeCoordinator.shared.presentedAIBookId == bookId {
                AIRuntimeCoordinator.shared.presentedAIBookId = nil
            }
        }
    }
}
