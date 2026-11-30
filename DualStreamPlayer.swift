import Foundation
import AVFoundation
import Combine

@MainActor
final class DualStreamPlayer: ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var status = "جاهز للتشغيل"
    @Published var audioDelay: Double = 0

    let videoPlayer = AVPlayer()
    private let audioPlayer = AVPlayer()
    private var timeObserver: Any?
    private var syncTimer: Timer?

    init() {
        videoPlayer.isMuted = true
        audioPlayer.isMuted = false
        audioPlayer.volume = 1
        configureAudioSession()
    }

    func play(videoURL: URL, audioURL: URL) {
        stop()

        let videoItem = AVPlayerItem(url: videoURL)
        let audioItem = AVPlayerItem(url: audioURL)

        videoPlayer.replaceCurrentItem(with: videoItem)
        audioPlayer.replaceCurrentItem(with: audioItem)
        videoPlayer.isMuted = true
        audioPlayer.isMuted = false
        audioPlayer.volume = 1

        videoPlayer.play()
        audioPlayer.playImmediately(atRate: 1)
        isPlaying = true
        status = "يتم تشغيل الفيديو مع صوت القناة الثانية"
        startSynchronization()
    }

    func stop() {
        videoPlayer.pause()
        audioPlayer.pause()
        videoPlayer.replaceCurrentItem(with: nil)
        audioPlayer.replaceCurrentItem(with: nil)
        if let observer = timeObserver {
            videoPlayer.removeTimeObserver(observer)
            timeObserver = nil
        }
        syncTimer?.invalidate()
        syncTimer = nil
        isPlaying = false
    }

    func setVolume(_ value: Float) {
        audioPlayer.volume = min(max(value, 0), 1)
    }

    func seekAudio(by seconds: Double) {
        audioDelay = min(max(seconds, -15), 15)
        synchronize(force: true)
    }

    private func startSynchronization() {
        let interval = CMTime(seconds: 1, preferredTimescale: 600)
        timeObserver = videoPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.synchronize(force: false) }
        }
    }

    private func synchronize(force: Bool) {
        guard let videoTime = videoPlayer.currentItem?.currentTime(),
              let audioItem = audioPlayer.currentItem else { return }

        let targetSeconds = max(0, videoTime.seconds + audioDelay)
        guard targetSeconds.isFinite else { return }
        let audioSeconds = audioPlayer.currentTime().seconds
        let drift = abs(audioSeconds - targetSeconds)

        // Avoid constant seeking: small drift is corrected by playback rate; large drift is re-aligned.
        if force || !audioSeconds.isFinite || drift > 0.45 {
            let target = CMTime(seconds: targetSeconds, preferredTimescale: 600)
            audioPlayer.seek(to: target, toleranceBefore: .zero, toleranceAfter: CMTime(seconds: 0.15, preferredTimescale: 600))
        }
        if videoPlayer.rate > 0 && audioItem.status == .readyToPlay {
            audioPlayer.rate = videoPlayer.rate
        }
    }

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            status = "تعذر تهيئة إخراج الصوت"
        }
    }

    deinit {
        if let observer = timeObserver {
            videoPlayer.removeTimeObserver(observer)
        }
        syncTimer?.invalidate()
    }
}
