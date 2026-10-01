import SwiftUI
import BibleFeedKit

/// The Listen tab: the episodes and how far each has been heard.
struct ListenView: View {
    let onOpenPlayer: () -> Void

    private let library = EpisodeLibrary.shared
    private let audio = AudioPlayer.shared
    private let progress = PlaybackProgressStore()
    private let downloads = DownloadManager.shared

    private var episodes: [Episode] { library.episodes }

    var body: some View {
        NavigationStack {
            Group {
                if episodes.isEmpty {
                    ContentUnavailableView("No episodes",
                                           systemImage: "headphones",
                                           description: Text("Audio episodes could not be loaded."))
                } else {
                    List(episodes) { episode in
                        HStack(spacing: 4) {
                            Button {
                                audio.play(episode)
                                onOpenPlayer()
                            } label: {
                                EpisodeRow(episode: episode,
                                           position: position(of: episode),
                                           isCurrent: audio.current?.id == episode.id)
                            }
                            .buttonStyle(.plain)
                            DownloadButton(episode: episode)
                        }
                    }
                }
            }
            .navigationTitle("Listen")
            .refreshable { await library.refresh() }
            .alert("Download", isPresented: Binding(get: { downloads.alertMessage != nil },
                                                    set: { if !$0 { downloads.alertMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(downloads.alertMessage ?? "")
            }
        }
        .task { await library.refresh() }
    }

    /// The live position for the loaded episode, the saved one otherwise.
    private func position(of episode: Episode) -> Double {
        if audio.current?.id == episode.id { return audio.elapsed }
        return progress.position(for: episode.id) ?? 0
    }
}

private struct EpisodeRow: View {
    let episode: Episode
    let position: Double
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isCurrent ? "speaker.wave.2.fill" : "play.circle.fill")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(episode.title)
                    .font(.headline)
                Text(episode.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                detail
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var detail: some View {
        let duration = episode.durationSeconds
        if ResumePolicy.isFinished(position: position, duration: duration) {
            Label("Played", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if position > 0 {
            HStack(spacing: 8) {
                ProgressView(value: ResumePolicy.fraction(position: position, duration: duration))
                    .frame(maxWidth: 120)
                Text("\(PlaybackTime.format(duration - position)) left")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        } else {
            Text(PlaybackTime.format(duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

/// Download, progress ring or "downloaded" mark for one episode. Hidden while
/// there is no server to download from.
private struct DownloadButton: View {
    let episode: Episode
    private let downloads = DownloadManager.shared
    @State private var confirmingRemoval = false

    var body: some View {
        if AudioConfig.baseURL != nil {
            control
                .buttonStyle(.plain)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
    }

    @ViewBuilder
    private var control: some View {
        if downloads.downloaded.contains(episode.file) {
            Button { confirmingRemoval = true } label: {
                Image(systemName: "arrow.down.circle.fill")
            }
            .accessibilityLabel("Downloaded. Remove download")
            .confirmationDialog("Remove this download?", isPresented: $confirmingRemoval,
                                titleVisibility: .visible) {
                Button("Remove Download", role: .destructive) { downloads.delete(episode) }
            }
        } else if let fraction = downloads.progress[episode.file] {
            Button { downloads.cancel(episode) } label: {
                ZStack {
                    ProgressView(value: fraction)
                        .progressViewStyle(.circular)
                    Image(systemName: "stop.fill")
                        .font(.system(size: 8))
                }
                .frame(width: 24, height: 24)
            }
            .accessibilityLabel("Cancel download")
        } else {
            Button { downloads.download(episode) } label: {
                Image(systemName: "arrow.down.circle")
            }
            .accessibilityLabel("Download")
        }
    }
}
