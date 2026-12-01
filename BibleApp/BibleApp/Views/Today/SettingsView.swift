import SwiftUI
import BibleFeedKit

struct SettingsView: View {
    let state: UserState

    private var translation: Binding<Translation> {
        Binding(get: { state.preferredTranslation },
                set: { state.setPreferredTranslation($0) })
    }

    var body: some View {
        List {
            Section("Reading") {
                Picker("Translation", selection: translation) {
                    ForEach(Translation.allCases, id: \.self) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .pickerStyle(.navigationLink)

                Button {
                    state.reopenTopicPicker()
                } label: {
                    LabeledContent("Topics", value: "\(state.topics.count) chosen")
                }
                .foregroundStyle(Color.theme.textPrimary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.theme.background.ignoresSafeArea())
        .navigationTitle("Settings")
    }
}
