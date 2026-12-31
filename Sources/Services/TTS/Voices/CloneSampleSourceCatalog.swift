import Foundation

enum CloneSampleSourceCatalog {
    /// Danh sách giọng nguồn cho `CloneSampleSynthesizer` — tách file để mỗi file dưới trần dòng.

    /// Đọc lại các danh mục giọng ở nền; có dữ liệu thì các thư mục (`@Observable`) tự báo.
    @MainActor
    static func reloadVoiceLists() {
        SiriVoiceList.shared.reload()
        NghiVoiceDirectory.shared.reload()
        VieNeuVoiceDirectory.shared.reload()
        VttsImportedVoiceRepository.shared.reload()
        VttsVoiceDownloadRepository.shared.reload()
    }

    /// Mọi giọng nguồn chọn được, nhóm theo `engineTitle`. Đọc danh mục sẵn có trên main (không mạng,
    /// không tải model); thư mục giọng được View `reload()` trước.
    @MainActor
    static func options() -> [CloneSampleSynthesizer.Option] {
        var result: [CloneSampleSynthesizer.Option] = []
        // Online: ext TTS đã cài.
        for ext in ExtensionLibraryRepository.shared.installed
        where ext.isInstalled && ext.type.lowercased().contains("tts") {
            let list = ExtensionTTSVoiceList.shared
            if list.packageId == ext.packageId, list.hasLoaded, !list.voices.isEmpty {
                for voice in list.voices {
                    result.append(CloneSampleSynthesizer.Option(
                        id: "ext:\(ext.packageId):\(voice.id)", engineTitle: ext.name,
                        voiceName: voice.name, detail: voice.language.isEmpty ? "Online" : "Online · \(voice.language)",
                        isOnline: true, notReadyReason: nil,
                        kind: .ext(packageId: ext.packageId, localPath: ext.localPath,
                                   configJson: ext.configJson, voiceId: voice.id, resolveVoice: false)
                    ))
                }
            } else {
                let stored = UserDefaults.standard.string(forKey: "extVoice_\(ext.packageId)") ?? ""
                result.append(CloneSampleSynthesizer.Option(
                    id: "ext:\(ext.packageId):", engineTitle: ext.name,
                    voiceName: stored.isEmpty ? "Giọng mặc định" : "Giọng đã chọn",
                    detail: "Online · nạp giọng khi bấm tạo",
                    isOnline: true, notReadyReason: nil,
                    kind: .ext(packageId: ext.packageId, localPath: ext.localPath,
                               configJson: ext.configJson, voiceId: stored, resolveVoice: true),
                    // Tên giả — sheet không tự điền tên clone; tên thật lấy lúc tạo mẫu.
                    isNameResolved: false
                ))
            }
        }
        // Siri / giọng hệ thống.
        for voice in SiriVoiceList.shared.voices {
            result.append(CloneSampleSynthesizer.Option(
                id: "siri:\(voice.id)", engineTitle: "Siri (giọng hệ thống)", voiceName: voice.name,
                detail: voice.detail, isOnline: false, notReadyReason: nil,
                kind: .siri(identifier: voice.id)
            ))
        }
        // Offline theo sổ đăng ký — trình mới thêm vào sổ là tự có mặt ở đây.
        for descriptor in OfflineTTSRegistry.all {
            result += offlineOptions(tool: descriptor.tool, title: descriptor.shortName)
        }
        return result
    }

    @MainActor
    private static func offlineOptions(tool: String, title: String) -> [CloneSampleSynthesizer.Option] {
        switch tool {
        case "nghitts":
            let directory = NghiVoiceDirectory.shared
            return (directory.catalog + directory.mine).map { voice in
                CloneSampleSynthesizer.Option(
                    id: "nghi:\(voice.id)", engineTitle: title, voiceName: voice.name,
                    detail: directory.isDownloaded(voice) ? "Offline" : "Chưa tải giọng",
                    isOnline: false,
                    notReadyReason: directory.isDownloaded(voice)
                        ? nil : "Chưa tải giọng NghiTTS này — bấm hàng giọng đọc để tải.",
                    kind: .nghi(voiceId: voice.id)
                )
            }
        case "vieneu":
            let directory = VieNeuVoiceDirectory.shared
            let nano = (directory.nanoMine + directory.nanoPresets).map { entry in
                CloneSampleSynthesizer.Option(
                    id: "vieneu-nano:\(entry.selection.voiceId)", engineTitle: "VieNeu Nano",
                    voiceName: entry.name, detail: entry.isMine ? "Giọng clone · Offline" : "Offline",
                    isOnline: false,
                    notReadyReason: directory.isNanoReady
                        ? nil : "Chưa tải model VieNeu Nano — bấm hàng giọng đọc để tải.",
                    kind: .vieneuNano(voiceId: entry.selection.voiceId)
                )
            }
            let turbo = (directory.turboMine + directory.turboFeatured + directory.turboOthers).map { entry in
                CloneSampleSynthesizer.Option(
                    id: "vieneu-turbo:\(entry.selection.voiceId)", engineTitle: "VieNeu Turbo",
                    voiceName: entry.name, detail: entry.isMine ? "Giọng clone · Offline" : "Offline",
                    isOnline: false,
                    notReadyReason: directory.isReady(entry)
                        ? nil : "Chưa tải đủ model/giọng VieNeu Turbo — bấm hàng giọng đọc để tải.",
                    kind: .vieneuTurbo(voiceId: entry.selection.voiceId)
                )
            }
            return nano + turbo
        case TTSManager.VttsSettings.tool:
            let available = VttsTTSService.shared.isAvailable
            let bundled = VttsVoice.bundled.map { ($0, true) }
            let downloadable = VttsVoice.downloadable.map { ($0, VttsVoiceDownloadRepository.isInstalled($0)) }
            let imported = VttsImportedVoiceRepository.shared.entries.map { ($0.voice, true) }
            return (bundled + downloadable + imported).map { voice, installed in
                CloneSampleSynthesizer.Option(
                    id: "vtts:\(voice.id)", engineTitle: title, voiceName: voice.displayName,
                    detail: installed ? "Offline" : "Chưa tải giọng",
                    isOnline: false,
                    notReadyReason: !available
                        ? "Bản cài này chưa có dữ liệu vtts."
                        : (installed ? nil : "Chưa tải giọng vtts này — bấm hàng giọng đọc để tải."),
                    kind: .vtts(voiceId: voice.id)
                )
            }
        case TTSManager.ViPocketSettings.tool:
            return ViPocketModelStore.voices.map { voice in
                CloneSampleSynthesizer.Option(
                    id: "vipocket:\(voice.id)", engineTitle: title, voiceName: voice.name,
                    detail: "Offline", isOnline: false,
                    notReadyReason: ViPocketTTSService.shared.isAvailable
                        ? nil : "Chưa tải model ViPocket — bấm hàng giọng đọc để tải.",
                    kind: .vipocket(voiceId: voice.id)
                )
            }
        case TTSManager.VietTinySettings.tool:
            return VietTinyModelStore.voices.map { voice in
                CloneSampleSynthesizer.Option(
                    id: "viettiny:\(voice.id)", engineTitle: title, voiceName: voice.name,
                    detail: "Offline", isOnline: false,
                    notReadyReason: VietTinyTTSService.shared.isAvailable
                        ? nil : "Chưa tải bundle giọng VietTiny — bấm hàng giọng đọc để tải.",
                    kind: .viettiny(voiceId: voice.id)
                )
            }
        case TTSManager.DongLaoSettings.tool:
            let serviceReady = DongLaoTTSService.shared.isAvailable
            return (DongLaoClonedVoiceStore.voices() + DongLaoVoiceCatalog.voices).map { voice in
                let installed = voice.isCloned || DongLaoModelStore.isVoiceInstalled(voiceID: voice.id)
                return CloneSampleSynthesizer.Option(
                    id: "donglao:\(voice.id)", engineTitle: title, voiceName: voice.name,
                    detail: voice.isCloned ? "Giọng clone · Offline" : (installed ? "Offline" : "Chưa tải giọng"),
                    isOnline: false,
                    notReadyReason: !serviceReady
                        ? "Chưa tải model DongLao — bấm hàng giọng đọc để tải."
                        : (installed ? nil : "Chưa tải giọng DongLao này — bấm hàng giọng đọc để tải."),
                    kind: .donglao(voiceId: voice.id)
                )
            }
        default:
            return []
        }
    }
}
