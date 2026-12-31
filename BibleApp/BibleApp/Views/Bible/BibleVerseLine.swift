import BibleFeedKit
import SwiftUI

extension ScriptureVerse {
    var shareText: String { "\(text)\n\n\(reference) · \(translation.rawValue)" }

    var listeningText: String {
        guard let psalmHeading else { return text }
        return String(text.dropFirst(psalmHeading.count + 1))
    }

    var psalmHeading: String? {
        if book == "PSA", number == 1, text.hasPrefix("A Psalm of David. ") {
            return "A Psalm of David."
        }
        return nil
    }
}

/// Use SwiftUI's shaped lines so a mark follows the text at every Dynamic Type size.
/// Only the ink behind the glyphs changes. The glyphs are always drawn in full.
private nonisolated struct VerseInk: TextRenderer {
    var focus: CGFloat
    var mark: CGFloat
    let sweep: Bool
    let focusColor: Color
    let markColor: Color

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(focus, mark) }
        set { (focus, mark) = (newValue.first, newValue.second) }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let progress = mark * CGFloat(layout.count)
        for (index, line) in layout.enumerated() {
            let bounds = line.typographicBounds.rect
            let fraction = sweep ? min(1, max(0, progress - CGFloat(index))) : mark
            let width = sweep ? bounds.width * fraction : bounds.width
            let intensity = sweep ? 1 : fraction
            if focus > 0 {
                let opacity = 0.32 * focus * (1 - fraction)
                context.fill(Path(bounds), with: .color(focusColor.opacity(Double(opacity))))
            }
            if fraction > 0 {
                var rect = bounds
                rect.size.width = width
                let opacity = intensity * (0.32 + 0.24 * focus)
                context.fill(Path(rect), with: .color(markColor.opacity(Double(opacity))))
            }
            context.draw(line)
        }
    }
}

struct BibleVerseLine: View {
    let verse: ScriptureVerse
    let selected: Bool
    let speaking: Bool
    let listening: Bool
    let saved: Bool
    let marked: Bool
    let annotated: Bool
    let night: Bool
    let size: CGFloat
    let choose: () -> Void
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.colorSchemeContrast) private var contrast

    private var accent: Color { night ? Color(hex: 0xF2B09A) : .ribbonRed }
    private var words: String { verse.listeningText }
    private var dropCap: Bool { verse.number == 1 && words.first?.isLetter == true }

    private var passage: AttributedString {
        var result = AttributedString()
        if !dropCap {
            var number = AttributedString("\(verse.number) ")
            number.swiftUI.font = .system(size: size * 0.68, weight: .bold)
            number.swiftUI.foregroundColor = accent
            number.swiftUI.baselineOffset = size * 0.32
            result.append(number)
        }
        result.append(AttributedString(dropCap ? String(words.dropFirst()) : words))
        return result
    }

    var body: some View {
        Button(action: choose) {
            HStack(alignment: .top, spacing: 7) {
                if dropCap {
                    Text(String(words.prefix(1)))
                        .font(.ribbonSerif(size * 2.8, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(height: size * 2.65)
                }
                Text(passage)
                    .font(.ribbonSerif(size))
                    .tracking(-size * 0.017)
                    .lineSpacing(size * 0.14)
                    .textRenderer(VerseInk(focus: selected ? 1 : 0, mark: marked ? 1 : 0,
                                           sweep: motion.isFull, focusColor: Color(hex: 0x9BAF98),
                                           markColor: Color(hex: 0xEFC55A)))
                    .animation(motion.animation(.easeInOut(duration: 0.30)), value: selected)
                    .animation(motion.animation(.easeInOut(duration: 0.36)), value: marked)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                // Visible even on permanently marked verses, without changing text layout.
                Capsule()
                    .fill(accent)
                    .frame(width: 3)
                    .padding(.vertical, 2)
                    .offset(x: -12)
                    .opacity(speaking ? 1 : 0)
                    .scaleEffect(y: speaking || !motion.isFull ? 1 : 0.65, anchor: .top)
                    .animation(motion.animation(.easeInOut(duration: 0.30)), value: speaking)
                    .accessibilityHidden(true)
            }
            .opacity(listening && !speaking && !marked && contrast == .standard ? 0.72 : 1)
            .animation(motion.animation(.easeInOut(duration: 0.30)), value: speaking)
            .overlay(alignment: .topTrailing) {
                VStack(spacing: 3) {
                    if saved {
                        Image(systemName: "bookmark.fill")
                            .transition(motion.isFull ? .scale(scale: 0.72, anchor: .top).combined(with: .opacity) : .opacity)
                    }
                    if annotated { Image(systemName: "square.and.pencil") }
                }
                .font(.system(size: 13))
                .foregroundStyle(accent)
                .offset(x: 18, y: 5)
                .animation(motion.spring, value: saved)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(verse.reference). \(verse.text)")
        .accessibilityValue(speaking ? "Current verse" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint("Select verse for reading tools")
    }
}

struct BibleReaderSettings: View {
    @Binding var size: Double
    @Binding var night: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Text size") {
                    Stepper(value: $size, in: 16...36, step: 2) {
                        Text("Aa · \(Int(size)) pt").font(.ribbonSerif(size))
                    }
                }
                Toggle("Night reading", isOn: $night)
            }
            .navigationTitle("Reading preferences")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(night ? .dark : .light)
    }
}

struct BibleNoteEditor: View {
    let verse: ScriptureVerse
    let initial: String
    let save: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            Form {
                Text(verse.text)
                    .font(.ribbonSerif(18))
                    .textSelection(.enabled)
                Section("My note") {
                    TextEditor(text: $draft)
                        .frame(minHeight: 160)
                        .focused($editing)
                        .accessibilityLabel("My note")
                }
            }
            .navigationTitle(verse.reference)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save(draft.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .disabled(initial == draft)
                }
            }
            .onAppear {
                draft = initial
                editing = true
            }
            .interactiveDismissDisabled(initial != draft)
        }
    }
}
