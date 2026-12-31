import SwiftUI
import BibleFeedKit

struct PsalmCollections: View {
    let readings: [PrayerRecording]
    let play: (PrayerChoice) -> Void

    var body: some View {
        let groups = readings.compactMap(\.psalm?.collection).reduce(into: [String]()) { result, name in
            if !result.contains(name) { result.append(name) }
        }
        VStack(alignment: .leading, spacing: 8) {
            Label("Pray the Psalms", systemImage: "book.pages").font(.ribbonSerif(23, weight: .semibold))
            Text("Listen to Scripture offline, then pray in your own words.").font(.subheadline)
                .foregroundStyle(Color.ribbonMuted)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
        ForEach(groups, id: \.self) { name in
            Text(name).font(.headline).foregroundStyle(Color.ribbonSage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8).accessibilityAddTraits(.isHeader)
            ForEach(readings.filter { $0.psalm?.collection == name }, id: \.episode.id) {
                PsalmRow(recording: $0, play: play)
            }
        }
    }
}

struct PsalmRow: View {
    let recording: PrayerRecording
    let play: (PrayerChoice) -> Void

    var body: some View {
        HStack(spacing: 6) {
            Button { play(PrayerChoice(recording, quick: true)) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill").foregroundStyle(.white)
                        .frame(width: 42, height: 42).background(Color.ribbonRed, in: Circle())
                    VStack(alignment: .leading, spacing: 5) {
                        Text(recording.title).font(.ribbonSerif(17, weight: .semibold))
                        Text("\(recording.episode.subtitle) · \(PlaybackTime.format(recording.quickDuration))")
                            .font(.footnote).foregroundStyle(Color.ribbonMuted)
                    }
                    Spacer(minLength: 0)
                }
                .multilineTextAlignment(.leading)
                .contentShape(.rect)
            }
            .accessibilityIdentifier("play." + recording.episode.id)
            PrayerHeart(recording: recording, source: "library").foregroundStyle(Color.ribbonRed)
        }
        .padding(14)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
    }
}
