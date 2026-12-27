import SwiftUI

/// Xoá từng giọng DongLao (clone / preset đã tải) + đổi tên giọng clone — tách file để danh
/// sách chính dưới trần 400 dòng. Chuẩn xoá chung 1.3.1395 (`TTSVoiceDeleteButton`).
extension DongLaoVoicePickerList {
    /// Trạng thái decoder Core ML: luôn tự động tải gói (~46,4 MB) + biên dịch + tự
    /// kiểm ở nền khi đọc DongLao, xong mới dùng; chưa sẵn sàng / lỗi thì đọc ggml.
    var coreMLSection: some View {
        Section {
            Text(DongLaoCoreMLRoute.shared.statusLine)
                .font(.footnote)
                .foregroundStyle(.secondary)
        } header: {
            Text("Decoder Core ML")
        } footer: {
            Text("Tự động: tải gói decoder (~46,4 MB) + biên dịch + tự kiểm ở nền, qua mới dùng, lỗi thì đọc ggml như thường.")
        }
    }

    func reloadInstalledVoices() {
        installedVoiceIDs = Set(DongLaoVoiceCatalog.voices.map(\.id).filter { DongLaoModelStore.isVoiceInstalled(voiceID: $0) })
    }

    /// Xoá một giọng clone hoặc file một giọng preset. Đang đọc bằng đúng giọng đó (trình đọc
    /// chính DongLao hoặc giọng dự phòng) ⇒ dừng phiên + nhả runtime + bỏ đệm như xoá model;
    /// đang chọn giọng vừa xoá ⇒ trỏ lựa chọn về giọng preset đã tải (ưu tiên mặc định),
    /// không để id chết trong cài đặt.
    func deleteDongLaoVoice(_ voice: DongLaoVoiceCatalog.Voice, isClone: Bool) {
        if TTSVoicePreviewPlayer.shared.isActive(Self.previewKey(voice)) {
            TTSVoicePreviewPlayer.shared.stop()
        }
        let tts = TTSManager.shared
        let usesVoice = (tts.tool == DongLaoModelStore.tool && tts.selectedVoice == voice.id)
            || (TTSOnlineFallbackSettings.engine == .donglao
                && TTSManager.dongLaoVoiceID == voice.id)
        let sessionActive = usesVoice && (tts.isPlaying || tts.showFloatingWidget)
        if sessionActive {
            AppLogger.shared.log("⏹️ [DongLao] Dừng TTS trước khi xoá giọng đang đọc \(voice.id)")
            tts.stop()
        }
        Task { @MainActor in
            if sessionActive {
                // Chờ engine nhả xong mới xoá file (nhả ngoài main, không đứng UI).
                await DongLaoTTSService.shared.releaseRuntimeAndWait()
            }
            if usesVoice {
                // Bỏ tiếng đệm đã tổng hợp bằng giọng vừa xoá.
                tts.clearPrefetchCache()
            }
            do {
                if isClone {
                    try DongLaoClonedVoiceStore.delete(voiceID: voice.id)
                    clonedVoices = DongLaoClonedVoiceStore.voices()
                } else {
                    try DongLaoModelStore.deleteVoice(voiceID: voice.id)
                }
                if selectedID == voice.id {
                    // Lựa chọn của trình đọc, kể cả khi sheet đang chọn giọng nguồn (`source` tự chọn lại ở dưới).
                    let fallback = fallbackVoice(afterDeleting: voice)
                    selectedID = fallback.id
                    ttsManager.selectDongLaoVoice(fallback)
                }
                // Vẽ lại danh sách ngay: hàng preset tính từ file trên đĩa, không state nào
                // khác đổi khi xoá giọng không đang chọn (anh Bửu báo 21/12/2026).
                voiceListRevision += 1
                reloadInstalledVoices()
                source?.refresh()
                TTSVoiceDeleteButton.toastDeleted(voice.name)
            } catch {
                TTSVoiceDeleteButton.toastDeleteFailed(voice.name, error)
            }
        }
    }

    /// Giọng preset nhận lựa chọn sau khi xoá giọng đang chọn: mặc định đã tải ⇒ mặc định;
    /// không thì preset đã tải đầu tiên; chưa preset nào tải ⇒ mặc định (chưa tải, ⬇ tải lại).
    private func fallbackVoice(
        afterDeleting voice: DongLaoVoiceCatalog.Voice
    ) -> DongLaoVoiceCatalog.Voice {
        let presets = DongLaoVoiceCatalog.voices.filter { $0.id != voice.id }
        let defaultVoice = presets.first { $0.id == DongLaoModelStore.defaultVoiceID }
        if let defaultVoice, DongLaoModelStore.isVoiceInstalled(voiceID: defaultVoice.id) {
            return defaultVoice
        }
        if let installed = presets.first(where: {
            DongLaoModelStore.isVoiceInstalled(voiceID: $0.id)
        }) {
            return installed
        }
        // Xoá chính giọng mặc định mà chưa preset nào khác đã tải ⇒ giữ lựa chọn mặc định
        // (hàng hiện "chưa tải giọng", đọc/tải lại bằng ⬇ — như xoá giọng Turbo tải về).
        return defaultVoice ?? voice
    }

    func commitRenameClone() {
        guard let voice = renamingClone else { return }
        renamingClone = nil
        do {
            try DongLaoClonedVoiceStore.rename(voiceID: voice.id, to: renameText)
            clonedVoices = DongLaoClonedVoiceStore.voices()
        } catch {
            ToastManager.shared.show(
                message: "Lỗi đổi tên giọng “\(voice.name)”: \(error.localizedDescription)",
                type: .error
            )
        }
    }
}
