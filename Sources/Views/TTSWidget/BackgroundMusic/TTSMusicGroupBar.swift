import SwiftUI

/// Hàng chip chọn nhóm tiếng nền, cuộn ngang.
struct TTSMusicGroupBar: View {
    @Binding var selection: TTSMusicGroup

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(TTSMusicGroup.allCases) { group in
                        chip(group).id(group)
                    }
                }
                .padding(.vertical, 1)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
    }

    private func chip(_ group: TTSMusicGroup) -> some View {
        let isSelected = selection == group
        return Button {
            selection = group
        } label: {
            Text(group.title)
                .font(.subheadline)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                .background(Capsule().fill(isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.08)))
                .overlay(Capsule().strokeBorder(isSelected ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.borderless)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
