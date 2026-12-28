import AVFoundation
import Foundation

@MainActor final class PodcastPlayback: ObservableObject {
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var playing = false
    @Published private(set) var issue: String?
    @Published var speed: Float = 1 {
        didSet {
            if playing { player.rate = speed }
        }
    }
    private let player = AVPlayer()
    private var episodeID: String?
    private var observer: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var savedPosition = 0.0

    func prepare(file: URL, id: String, duration: Double) {
        guard episodeID != id else { return }
        close()
        episodeID = id
        self.duration = duration
        let item = AVPlayerItem(url: file)
        player.replaceCurrentItem(with: item)
        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            if item.status == .failed {
                Task { @MainActor in
                    guard let self, self.episodeID == id else { return }
                    self.pause()
                    self.issue = "本机音频无法播放，请重新导入这集链接。"
                }
            }
        }
        let prior = UserDefaults.standard.double(forKey: "podcastTime." + id)
        if prior > 0, prior < duration - 1 { seek(prior) }
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.08, preferredTimescale: 600),
                                                   queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self, self.episodeID == id, time.seconds.isFinite, self.playing else { return }
                self.position = max(0, min(duration, time.seconds))
                if abs(self.position - self.savedPosition) > 5 { self.save() }
            }
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime,
                                                              object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pause(); self?.seek(0) }
        }
    }

    func play() {
        guard episodeID != nil, issue == nil else { return }
        if position >= duration { seek(0) }
        player.playImmediately(atRate: speed)
        playing = true
    }
    func pause() {
        player.pause()
        playing = false
        save()
    }
    func seek(_ seconds: Double) {
        guard seconds.isFinite, episodeID != nil else { return }
        position = min(duration, max(0, seconds))
        player.seek(to: CMTime(seconds: position, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        save()
    }
    private func save() {
        guard let id = episodeID else { return }
        UserDefaults.standard.set(position, forKey: "podcastTime." + id)
        savedPosition = position
    }
    func close() {
        pause()
        if let observer { player.removeTimeObserver(observer) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        statusObservation = nil
        observer = nil
        endObserver = nil
        player.replaceCurrentItem(with: nil)
        episodeID = nil
        position = 0
        duration = 0
        issue = nil
    }
}
