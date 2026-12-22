import AVFoundation
import UIKit

/// Play button, timeline and times of the current video on one glass bar.
final class VideoControlsView: UIView {
    /// Called when the user taps the play or pause button.
    var onTogglePlayback: (() -> Void)?

    private(set) var isShown = false
    /// Whether the user is dragging the timeline.
    var isScrubbing: Bool { slider.isTracking }

    private let glassView = UIVisualEffectView(effect: nil)
    private let playButton = UIButton(configuration: .plain())
    private let elapsedLabel = UILabel()
    private let slider = UISlider()
    private let durationLabel = UILabel()

    private var player: AVPlayer?
    private var assetDuration: TimeInterval = 0
    private var timeObserver: Any?
    private var statusObservation: NSKeyValueObservation?

    private var resumesAfterScrubbing = false
    private var seekTarget: Double?
    private var isSeeking = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        maximumContentSizeCategory = .accessibilityMedium

        glassView.cornerConfiguration = .capsule()
        glassView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glassView)

        playButton.tintColor = .white
        playButton.addAction(UIAction { [weak self] _ in self?.onTogglePlayback?() }, for: .primaryActionTriggered)

        for label in [elapsedLabel, durationLabel] {
            label.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .monospacedDigitSystemFont(ofSize: 13, weight: .medium))
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .white
            label.setContentCompressionResistancePriority(.required, for: .horizontal)
            label.setContentHuggingPriority(.required, for: .horizontal)
            // The timeline reads out the time.
            label.isAccessibilityElement = false
        }

        slider.minimumTrackTintColor = .white
        slider.accessibilityLabel = String(localized: "Playback position", comment: "Accessibility label of a video's timeline")
        slider.addAction(UIAction { [weak self] _ in self?.beginScrubbing() }, for: .touchDown)
        slider.addAction(UIAction { [weak self] _ in self?.scrub() }, for: .valueChanged)
        slider.addAction(UIAction { [weak self] _ in self?.endScrubbing() }, for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let stack = UIStackView(arrangedSubviews: [playButton, elapsedLabel, slider, durationLabel])
        stack.alignment = .center
        stack.spacing = 10
        stack.setCustomSpacing(2, after: playButton)
        stack.translatesAutoresizingMaskIntoConstraints = false
        glassView.contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            glassView.topAnchor.constraint(equalTo: topAnchor),
            glassView.bottomAnchor.constraint(equalTo: bottomAnchor),
            glassView.leadingAnchor.constraint(equalTo: leadingAnchor),
            glassView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: glassView.contentView.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: glassView.contentView.bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: glassView.contentView.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: glassView.contentView.trailingAnchor, constant: -18),
            playButton.widthAnchor.constraint(equalToConstant: 44),
            playButton.heightAnchor.constraint(equalToConstant: 44),
        ])
        applyShown()
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    isolated deinit {
        stopObserving()
    }

    // MARK: State

    /// Fades the bar in or out.
    func setShown(_ shown: Bool, animated: Bool) {
        guard shown != isShown else { return }
        isShown = shown
        if animated {
            UIView.animate(withDuration: 0.25) { self.applyShown() }
        } else {
            applyShown()
        }
    }

    private func applyShown() {
        // Glass fades by its effect; it doesn't render correctly with a partial alpha.
        let glass = UIGlassEffect(style: .regular)
        // Keeps the white controls readable on bright videos.
        glass.tintColor = .black.withAlphaComponent(0.4)
        glassView.effect = isShown ? glass : nil
        glassView.contentView.alpha = isShown ? 1 : 0
        isUserInteractionEnabled = isShown
        accessibilityElementsHidden = !isShown
    }

    /// Controls `player`, or shows a disabled bar while the video is loading.
    /// - Parameter assetDuration: The duration to show until the player knows its own.
    func setPlayer(_ player: AVPlayer?, assetDuration: TimeInterval) {
        self.assetDuration = assetDuration
        if player !== self.player {
            stopObserving()
            self.player = player
            resumesAfterScrubbing = false
            seekTarget = nil
            isSeeking = false
            startObserving()
        }
        refresh()
    }

    private func startObserving() {
        guard let player else { return }
        // Also called when the time jumps and when playback starts or stops.
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(value: 1, timescale: 30), queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        statusObservation = player.observe(\.timeControlStatus) { @Sendable [weak self] _, _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    private func stopObserving() {
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        statusObservation = nil
    }

    private var duration: TimeInterval {
        // Slow motion plays longer than the asset's own duration.
        if let duration = player?.currentItem?.duration, duration.isNumeric { duration.seconds } else { assetDuration }
    }

    private func refresh() {
        let duration = duration
        slider.maximumValue = Float(max(duration, 0.01))
        if !isScrubbing, !isSeeking {
            slider.value = Float(player?.currentTime().seconds ?? 0)
        }
        // Rounded down, so the elapsed time never runs ahead of the video.
        elapsedLabel.text = DateText.duration(TimeInterval(slider.value).rounded(.down))
        durationLabel.text = DateText.duration(duration)
        slider.accessibilityValue = elapsedLabel.text

        slider.isEnabled = player != nil
        playButton.isEnabled = player != nil
        let isPlaying = resumesAfterScrubbing || (player.map { $0.timeControlStatus != .paused } ?? false)
        playButton.configuration?.image = UIImage(systemName: isPlaying ? "pause.fill" : "play.fill")
        playButton.accessibilityLabel = isPlaying
            ? String(localized: "Pause", comment: "Button that pauses a video")
            : String(localized: "Play", comment: "Button that plays a video")
    }

    // MARK: Scrubbing

    private func beginScrubbing() {
        guard let player else { return }
        resumesAfterScrubbing = player.timeControlStatus != .paused
        player.pause()
    }

    private func scrub() {
        seekTarget = Double(slider.value)
        seekToTarget()
        refresh()
    }

    private func endScrubbing() {
        if resumesAfterScrubbing, slider.value < slider.maximumValue {
            player?.play()
        }
        resumesAfterScrubbing = false
        refresh()
    }

    /// Seeks to the latest position. A new seek starts only after the previous one has shown its frame,
    /// so the picture keeps up while the user drags.
    private func seekToTarget() {
        guard !isSeeking, let player, let target = seekTarget else { return }
        seekTarget = nil
        isSeeking = true
        // The slider is less precise than the video's duration; its end is the end of the video.
        let isAtEnd = Float(target) >= slider.maximumValue
        let time = isAtEnd ? (player.currentItem?.duration ?? .zero) : CMTime(seconds: target, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { @Sendable [weak self, weak player] _ in
            Task { @MainActor in
                guard let self, let player, player === self.player else { return }
                self.isSeeking = false
                self.seekToTarget()
                self.refresh()
            }
        }
    }
}
