import SwiftUI

/// Các mục giọng DongLao — thân của `List` riêng (sheet DongLao) hoặc nhúng thẳng
/// vào `List` của sheet Giọng đọc offline gom (1.3.1397). Tách file để danh sách
/// chính dưới trần 400 dòng.
extension DongLaoVoicePickerList {
    @ViewBuilder
    var sections: some View {
        let normalized = VoiceNameSearch.normalize(query)
        let voices = DongLaoVoiceCatalog.voices.filter {
            VoiceNameSearch.matches($0.name, normalizedQuery: normalized)
        }
        let clones = clonedVoices.filter {
            VoiceNameSearch.matches($0.name, normalizedQuery: normalized)
        }
        if normalized.isEmpty, !isEmbedded {
            cloneEntryRow
        }
        if !clones.isEmpty {
            Section {
                ForEach(clones) { voice in cloneRow(voice) }
            } header: { Text(sectionTitle("Giọng clone")) }
        }
        if voices.isEmpty, clones.isEmpty, !isEmbedded {
            TTSVoiceNoMatchSection(query: query)
        } else if !voices.isEmpty {
            Section {
                ForEach(voices) { voice in row(voice) }
            } header: { Text(sectionTitle("Giọng trên máy")) }
        }
        if isModelInstalled {
            if normalized.isEmpty {
                coreMLSection
            }
            Section {
                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    Label("Xoá model DongLao", systemImage: "trash")
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> String {
        isEmbedded ? "DongLao · \(title)" : title
    }
}
