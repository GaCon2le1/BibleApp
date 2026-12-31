import SwiftUI

extension View {
    /// Reveals text glyph by glyph, each one sharpening out of a blur, as
    /// `progress` goes from 0 to 1. Animate `progress` to play it. Before
    /// iOS 18 the whole text fades instead.
    func textReveal(_ progress: Double) -> some View {
        modifier(TextRevealModifier(progress: progress))
    }
}

private struct TextRevealModifier: ViewModifier {
    let progress: Double

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.textRenderer(GlyphRevealRenderer(progress: progress))
        } else {
            content.opacity(progress)
        }
    }
}

@available(iOS 18.0, *)
private struct GlyphRevealRenderer: TextRenderer {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    /// Share of the timeline each glyph takes to appear; the rest staggers starts.
    private let glyphShare = 0.25

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let glyphs = layout.flatMap { line in line.flatMap { run in run } }
        let count = max(glyphs.count, 1)
        for (index, glyph) in glyphs.enumerated() {
            let start = Double(index) / Double(count) * (1 - glyphShare)
            let local = min(max((progress - start) / glyphShare, 0), 1)
            guard local > 0 else { continue }
            var copy = context
            copy.opacity = local
            if local < 1 {
                copy.addFilter(.blur(radius: (1 - local) * 5))
                copy.translateBy(x: 0, y: (1 - local) * 3)
            }
            copy.draw(glyph)
        }
    }
}
