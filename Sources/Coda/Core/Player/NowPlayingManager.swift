#if os(iOS)
import AVFoundation
import os.log
import UIKit
#endif
import Combine
import Foundation
import MediaPlayer

/// System Now Playing integration: media keys, Control Center, lock-screen metadata.
@MainActor
final class NowPlayingManager {
    static let shared = NowPlayingManager()

    private weak var player: PlayerService?
    private var artworkTask: Task<Void, Never>?
    private var playbackStateCancellables: Set<AnyCancellable> = []
    private var info: [String: Any] = [:]
    private var elapsedAnchor: (elapsed: TimeInterval, rate: Double, uptime: TimeInterval)?
    private var baseTrackKey: String?
    private var representedTrack: Track?
    #if os(iOS)
    private var baseTitle: String = ""
    private var baseArtist: String = ""
    private var baseAlbum: String = ""
    private var appliedLyricLine: String?

    // iOS 26 Lock Screen Full-Screen Cover pipeline (ported from Heartbeat)
    private var artworkData: Data?
    private var lockScreenArtworkTask: Task<Void, Never>?
    private var pendingSquareArtwork: MPMediaItemArtwork?
    private var pendingSquareTrackKey: String?
    private var prewarmTask: Task<Void, Never>?
    private var lockScreenArtworkRequestID: UUID?
    private var lockScreenArtworkRequest: LockScreenArtworkRequest?
    private var preparedLockScreenArtwork: Any?
    private var preparedLockScreenArtworkTrackKey: String?
    private var prewarmedArtwork: [String: (data: Data, preview: UIImage, useFaceFraming: Bool)] = [:]
    private var prewarmedArtworkOrder: [String] = []
    private var lockScreenArtworkStopped = false
    private var motionArtworkTask: Task<Void, Never>?
    private var publishedMotionTrackKey: String?
    private var squareLockScreenArtworkRequest: LockScreenArtworkRequest?
    private var preparedSquareLockScreenArtwork: Any?
    private static let lockScreenArtworkLogger = Logger(
        subsystem: "wow.caicai.coda",
        category: "LockScreenArtwork"
    )
    #endif

    private init() {}

    enum LockScreenArtworkSource: Equatable, Sendable {
        case disabled
        case motionVideo
        case staticFullScreen
    }

    nonisolated static func resolvedLockScreenArtworkSource(
        hasMotionVideo: Bool,
        motionCoverEnabled: Bool,
        lockScreenFullScreenEnabled: Bool,
        lowPowerMode: Bool
    ) -> LockScreenArtworkSource {
        guard lockScreenFullScreenEnabled, !lowPowerMode else { return .disabled }
        if hasMotionVideo && motionCoverEnabled {
            return .motionVideo
        }
        return .staticFullScreen
    }

    nonisolated static func shouldLoadLockScreenArtworkOnPreferenceChange(
        enabled: Bool,
        lowPowerMode: Bool,
        hasTrack: Bool
    ) -> Bool {
        enabled && !lowPowerMode && hasTrack
    }

    nonisolated static func resolvedLockScreenPlaybackState(
        isPlayingIntent: Bool,
        rate: Double
    ) -> MPNowPlayingPlaybackState {
        (isPlayingIntent || rate > 0) ? .playing : .paused
    }

    nonisolated static func shouldStopLockScreenArtwork(
        isPlayingIntent: Bool,
        rate: Double
    ) -> Bool {
        !isPlayingIntent && rate <= 0
    }

    func attach(to player: PlayerService) {
        self.player = player
        playbackStateCancellables.removeAll()
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak player] _ in
            PlaybackDiagnostics.note("remote play playing=\(player?.isPlaying == true)")
            guard let player, player.hasCurrentTrack else { return .noActionableNowPlayingItem }
            if !player.isPlaying { player.togglePlayPause() }
            return .success
        }
        center.pauseCommand.addTarget { [weak player] _ in
            PlaybackDiagnostics.note("remote pause playing=\(player?.isPlaying == true)")
            guard let player, player.hasCurrentTrack else { return .noActionableNowPlayingItem }
            if player.isPlaying { player.togglePlayPause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak player] _ in
            PlaybackDiagnostics.note("remote togglePlayPause playing=\(player?.isPlaying == true)")
            guard let player, player.hasCurrentTrack else { return .noActionableNowPlayingItem }
            player.togglePlayPause()
            return .success
        }
        center.nextTrackCommand.addTarget { [weak player] _ in
            player?.next()
            return .success
        }
        center.previousTrackCommand.addTarget { [weak player] _ in
            player?.previous()
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak player] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            player?.seek(to: event.positionTime)
            return .success
        }

        // Like feedback (Control Center long-press / CarPlay; isActive = hearted)
        center.likeCommand.isEnabled = true
        center.likeCommand.localizedTitle = String(localized: "喜欢")
        center.likeCommand.localizedShortTitle = String(localized: "喜欢")
        center.likeCommand.addTarget { [weak player] _ in
            guard let track = player?.currentTrack else { return .noActionableNowPlayingItem }
            Task { @MainActor in
                await AccountStore.shared.toggleLike(trackID: track.id)
                NowPlayingManager.shared.refreshLikeState()
            }
            return .success
        }

        updateBookmarkModeCommandTitle(for: player.playbackMode)
        center.bookmarkCommand.addTarget { [weak player] _ in
            guard let player else { return .noActionableNowPlayingItem }
            Task { @MainActor in
                player.cyclePlaybackModeForExternalControl()
                NowPlayingManager.shared.updateBookmarkModeCommandTitle(for: player.playbackMode)
            }
            return .success
        }

        // NB: we deliberately do NOT register skipForward/skipBackward (±15s).
        // Enabling those commands makes iOS show "back 15s / forward 15s" on the
        // lock screen and Dynamic Island *instead of* previous/next track — a
        // podcast-style layout that's wrong for a music player and hid the
        // skip-track buttons (#83, #87). Previous/next above stay the system
        // media buttons everywhere, including CarPlay.

        // Shuffle / Repeat — backs the shuffle and repeat buttons on the CarPlay Now Playing screen.
        center.changeShuffleModeCommand.addTarget { [weak player] event in
            guard let player,
                  let event = event as? MPChangeShuffleModeCommandEvent else { return .commandFailed }
            let wantOn = event.shuffleType != .off
            player.applyExternalShuffle(wantOn)
            return .success
        }
        center.changeRepeatModeCommand.addTarget { [weak player] event in
            guard let player,
                  let event = event as? MPChangeRepeatModeCommandEvent else { return .commandFailed }
            // MPRepeatType: .off / .one / .all → RepeatMode: .off / .one / .all
            let target: RepeatMode? = switch event.repeatType {
                case .off:  .off
                case .one:  .one
                case .all:  .all
                default:    nil
            }
            if let target { player.applyExternalRepeat(target) }
            return .success
        }

        player.$playbackMode
            .removeDuplicates()
            .sink { [weak self] mode in
                self?.updateBookmarkModeCommandTitle(for: mode)
                switch mode {
                case .shuffle:
                    center.changeShuffleModeCommand.currentShuffleType = .items
                    center.changeRepeatModeCommand.currentRepeatType = .all
                case .singleLoop:
                    center.changeShuffleModeCommand.currentShuffleType = .off
                    center.changeRepeatModeCommand.currentRepeatType = .one
                case .listLoop:
                    center.changeShuffleModeCommand.currentShuffleType = .off
                    center.changeRepeatModeCommand.currentRepeatType = .all
                case .sequential, .roaming:
                    center.changeShuffleModeCommand.currentShuffleType = .off
                    center.changeRepeatModeCommand.currentRepeatType = .off
                }
            }
            .store(in: &playbackStateCancellables)
        publishCommandAvailability()

        #if os(iOS)
        Publishers.CombineLatest3(
            player.lyricsCursor.$activeIndex.removeDuplicates(),
            player.$lyrics,
            SettingsManager.shared.$showLockScreenLyrics.removeDuplicates()
        )
        .sink { [weak self] activeIndex, lyrics, enabled in
            self?.refreshLockScreenLyric(activeIndex: activeIndex, lyrics: lyrics, enabled: enabled)
        }
        .store(in: &playbackStateCancellables)
        #endif
    }

    /// Reflects the current track's hearted state on the like command.
    func refreshLikeState() {
        guard let track = player?.currentTrack else {
            MPRemoteCommandCenter.shared().likeCommand.isActive = false
            return
        }
        MPRemoteCommandCenter.shared().likeCommand.isActive =
            AccountStore.shared.isLiked(track.id)
    }

    func updateBookmarkModeCommandTitle(for mode: PlaybackMode) {
        let bookmark = MPRemoteCommandCenter.shared().bookmarkCommand
        bookmark.localizedTitle = "切换播放模式（当前：\(mode.shortTitle)）"
        bookmark.localizedShortTitle = "模式·\(mode.shortTitle)"
        bookmark.isActive = (mode == .shuffle || mode == .roaming)
    }

    private func publishCommandAvailability() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
        center.previousTrackCommand.isEnabled = true
        center.changePlaybackPositionCommand.isEnabled = true
        center.changeShuffleModeCommand.isEnabled = true
        center.changeRepeatModeCommand.isEnabled = true
        center.likeCommand.isEnabled = true
        center.bookmarkCommand.isEnabled = true
        center.skipForwardCommand.isEnabled = false
        center.skipBackwardCommand.isEnabled = false
        center.seekForwardCommand.isEnabled = false
        center.seekBackwardCommand.isEnabled = false
        center.dislikeCommand.isEnabled = false
        center.ratingCommand.isEnabled = false
        center.changePlaybackRateCommand.isEnabled = false
        if let mode = player?.playbackMode {
            updateBookmarkModeCommandTitle(for: mode)
        }
    }

    /// Re-enables remote command events and commands so Lock Screen /
    /// Control Center / Dynamic Island controls return immediately after
    /// another app's audio finished.
    func reassertRemoteCommands() {
        #if os(iOS)
        UIApplication.shared.beginReceivingRemoteControlEvents()
        #endif
        publishCommandAvailability()
    }

    /// Re-pushes the current Now Playing metadata and playback state without
    /// reloading artwork, used when reclaiming playback after another app.
    func forceRefresh(player: PlayerService, rebuildLockScreenArtwork: Bool = false) {
        reassertRemoteCommands()
        guard let track = player.currentTrack else { return }
        #if os(iOS)
        if #available(iOS 26.0, *), rebuildLockScreenArtwork {
            prewarmTask?.cancel()
            prewarmTask = nil
            prewarmedArtwork = [:]
            prewarmedArtworkOrder = []
            lockScreenArtworkStopped = false
            removeLockScreenArtwork(publish: false)
        }
        #endif
        let duration = player.duration > 0 ? player.duration : track.duration
        let rate = player.isPlaying ? Double(AudioStudioManager.shared.tuning.effectivePlaybackRate) : 0
        let elapsed = player.livePlaybackTime
        elapsedAnchor = (elapsed, rate, ProcessInfo.processInfo.systemUptime)
        if rebuildLockScreenArtwork {
            info.removeValue(forKey: MPMediaItemPropertyArtwork)
            updateMetadata(for: track, duration: duration, forceArtworkReload: true)
        } else {
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
            info[MPNowPlayingInfoPropertyPlaybackRate] = rate
            MPNowPlayingInfoCenter.default().nowPlayingInfo = info
            MPNowPlayingInfoCenter.default().playbackState = rate > 0 ? .playing : .paused
        }
    }

    private func publishMetadata() {
        guard !info.isEmpty else { return }
        if let player {
            let elapsed = player.livePlaybackTime
            let rate = player.isPlaying ? Double(AudioStudioManager.shared.tuning.effectivePlaybackRate) : 0
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
            info[MPNowPlayingInfoPropertyPlaybackRate] = rate
            elapsedAnchor = (elapsed, rate, ProcessInfo.processInfo.systemUptime)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// No-op on this fork (car Bluetooth lyric projection is not part of this build).
    func refreshBluetoothLyricsState(immediate: Bool = false) {}

    func updateMetadata(for track: Track, duration: TimeInterval,
                        elapsed: TimeInterval = 0.0, rate: Double = 1.0,
                        forceArtworkReload: Bool = false) {
        let trackKey = "\(track.provider.rawValue):\(track.id):\(track.name)"
        let sameTrack = (baseTrackKey == trackKey)
        let artworkChanged = forceArtworkReload || !sameTrack
            || representedTrack?.album.picUrl != track.album.picUrl
            || info[MPMediaItemPropertyArtwork] == nil
        let previousInfo = info
        baseTrackKey = trackKey
        representedTrack = track
        #if os(iOS)
        baseTitle = track.name
        baseArtist = track.artistNames
        baseAlbum = track.album.name
        appliedLyricLine = nil
        #endif
        let isPlaying = player?.isPlaying ?? false
        let rate = isPlaying ? Double(AudioStudioManager.shared.tuning.effectivePlaybackRate) : 0
        info = [
            MPMediaItemPropertyTitle: track.name,
            MPMediaItemPropertyArtist: track.artistNames,
            MPMediaItemPropertyAlbumTitle: track.album.name,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0.0,
            MPNowPlayingInfoPropertyPlaybackRate: rate,
            // Declare the session as audio so system surfaces treat it as a
            // complete now-playing app (best-effort hardening for #36/#40).
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false,
            MPNowPlayingInfoPropertyExternalContentIdentifier: trackKey,
        ]
        #if os(iOS)
        if let line = lockScreenLyricLine(
            activeIndex: player?.lyricsCursor.activeIndex,
            lyrics: player?.lyrics,
            enabled: SettingsManager.shared.showLockScreenLyrics
        ) {
            appliedLyricLine = line
            applyLockScreenLyricFields(line)
        }
        #endif

        if artworkChanged {
            artworkTask?.cancel()
            #if os(iOS)
            artworkData = nil
            if #available(iOS 26.0, *) {
                prewarmTask?.cancel()
                prewarmTask = nil
                if track.album.picUrl == nil {
                    removeLockScreenArtwork()
                } else {
                    cancelLockScreenArtworkRequest()
                }
                lockScreenArtworkStopped = false
            }
            #endif
        } else if let existingArt = previousInfo[MPMediaItemPropertyArtwork] {
            info[MPMediaItemPropertyArtwork] = existingArt
        }

        var publishedPrewarmedArtwork = false
        #if os(iOS)
        if #available(iOS 26.0, *),
           SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
           !ProcessInfo.processInfo.isLowPowerModeEnabled,
           let picUrl = track.album.picUrl {
            let wantFaceFraming = SettingsManager.shared.lockScreenFaceFramingEnabled
            if artworkChanged,
               let prewarmed = prewarmedArtwork[picUrl],
               prewarmed.useFaceFraming == wantFaceFraming,
               let cover = UIImage(data: prewarmed.data) {
                // Pre-warmed while the previous song played: publish square + 3:4 fullscreen
                // artwork atomically in the VERY FIRST write — zero square flash!
                artworkData = prewarmed.data
                info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: cover.size) { _ in cover }
                info[MPNowPlayingInfoProperty3x4AnimatedArtwork] = makeLockScreenArtwork(
                    trackKey: trackKey,
                    trackID: track.id,
                    data: prewarmed.data,
                    useFaceFraming: wantFaceFraming,
                    previewImage: prewarmed.preview,
                    fallbackImage: cover
                )
                publishedPrewarmedArtwork = true
            } else {
                // Hold the previous song's fullscreen artwork across the switch instead of
                // dropping back to square while the new cover + 3:4 preview prepare.
                info[MPNowPlayingInfoProperty3x4AnimatedArtwork] = previousInfo[MPNowPlayingInfoProperty3x4AnimatedArtwork]
            }
        }
        #endif

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
        elapsedAnchor = (0.0, rate, ProcessInfo.processInfo.systemUptime)
        refreshLikeState()

        if !artworkChanged { return }

        if publishedPrewarmedArtwork {
            #if os(iOS)
            if #available(iOS 26.0, *), let artworkData {
                let faceFraming = SettingsManager.shared.lockScreenFaceFramingEnabled
                Task { await LockScreenArtworkStore.shared.noteArtworkPublished(data: artworkData, useFaceFraming: faceFraming) }
                scheduleMotionLockScreenArtworkUpgrade(for: track, trackKey: trackKey, fallbackImage: UIImage(data: artworkData))
                maybePrewarmNextLockScreenArtwork()
            }
            #endif
            return
        }

        loadArtwork(for: track, expectedTrackKey: trackKey)
    }

    func updateElapsed(_ elapsed: TimeInterval, rate: Double, force: Bool = false) {
        let now = ProcessInfo.processInfo.systemUptime
        if !force, let anchor = elapsedAnchor, anchor.rate == rate {
            let projected = anchor.elapsed + max(0, now - anchor.uptime) * anchor.rate
            if abs(projected - elapsed) < 0.85 {
                return
            }
        }
        elapsedAnchor = (elapsed, rate, now)
        let isPlayingIntent = player?.isPlaying ?? (rate > 0)
        #if os(iOS)
        if #available(iOS 26.0, *), (isPlayingIntent || rate > 0), lockScreenArtworkStopped {
            lockScreenArtworkStopped = false
            if preparedLockScreenArtworkTrackKey == baseTrackKey {
                if let prepared = preparedLockScreenArtwork {
                    info[MPNowPlayingInfoProperty3x4AnimatedArtwork] = prepared
                }
                if let preparedSquare = preparedSquareLockScreenArtwork {
                    info[MPNowPlayingInfoProperty1x1AnimatedArtwork] = preparedSquare
                }
                if let track = representedTrack,
                   let trackKey = baseTrackKey,
                   SettingsManager.shared.motionCoverEnabled,
                   publishedMotionTrackKey != trackKey {
                    scheduleMotionLockScreenArtworkUpgrade(
                        for: track,
                        trackKey: trackKey,
                        fallbackImage: artworkData.flatMap(UIImage.init(data:))
                    )
                }
            } else if lockScreenArtworkTask == nil, representedTrack != nil {
                prepareLockScreenArtwork()
            }
        }
        #endif
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = Self.resolvedLockScreenPlaybackState(
            isPlayingIntent: isPlayingIntent,
            rate: rate
        )
        #if os(iOS)
        if #available(iOS 26.0, *), Self.shouldStopLockScreenArtwork(isPlayingIntent: isPlayingIntent, rate: rate) {
            stopLockScreenArtwork()
        }
        #endif
    }

    func clear() {
        artworkTask?.cancel()
        artworkTask = nil
        #if os(iOS)
        if #available(iOS 26.0, *) {
            prewarmTask?.cancel()
            prewarmTask = nil
            prewarmedArtwork = [:]
            prewarmedArtworkOrder = []
            removeLockScreenArtwork()
        }
        artworkData = nil
        baseTitle = ""
        baseArtist = ""
        baseAlbum = ""
        appliedLyricLine = nil
        #endif
        baseTrackKey = nil
        representedTrack = nil
        info = [:]
        elapsedAnchor = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        MPRemoteCommandCenter.shared().likeCommand.isActive = false
    }

    private func loadArtwork(for track: Track, expectedTrackKey: String) {
        guard track.album.picUrl != nil else { return }
        #if os(iOS)
        if #available(iOS 26.0, *),
           SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
           !ProcessInfo.processInfo.isLowPowerModeEnabled {
            loadArtworkData(for: track, expectedTrackKey: expectedTrackKey)
            return
        }
        #endif
        loadCachedArtwork(for: track, expectedTrackKey: expectedTrackKey)
    }

    private func loadCachedArtwork(for track: Track, expectedTrackKey: String) {
        artworkTask?.cancel()
        guard let url = track.album.picUrl?.resizedImageURL(1024) else { return }
        artworkTask = Task { [weak self] in
            var appliedOnce = false
            let apply: ImageCache.CachedImageHandler = { [weak self] image in
                guard let self, !Task.isCancelled, self.baseTrackKey == expectedTrackKey else { return }
                #if os(iOS)
                if #available(iOS 26.0, *),
                   self.preparedLockScreenArtworkTrackKey == expectedTrackKey,
                   self.info[MPMediaItemPropertyArtwork] != nil {
                    return
                }
                #endif
                if appliedOnce { return }
                appliedOnce = true
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                #if os(iOS)
                if #available(iOS 26.0, *),
                   SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
                   !ProcessInfo.processInfo.isLowPowerModeEnabled,
                   !self.lockScreenArtworkStopped,
                   self.artworkData == nil,
                   self.baseTrackKey == expectedTrackKey,
                   let jpegData = image.jpegData(compressionQuality: 0.92) {
                    self.artworkData = jpegData
                    self.pendingSquareArtwork = artwork
                    self.pendingSquareTrackKey = expectedTrackKey
                    if self.prepareLockScreenArtwork(fallbackImage: image) {
                        return
                    }
                    self.pendingSquareArtwork = nil
                    self.pendingSquareTrackKey = nil
                }
                #endif
                self.info[MPMediaItemPropertyArtwork] = artwork
                MPNowPlayingInfoCenter.default().nowPlayingInfo = self.info
            }
            if let image = await ImageCache.shared.image(for: url, onCachedImage: apply) {
                apply(image)
            } else {
                #if os(iOS)
                if #available(iOS 26.0, *),
                   SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
                   let self, !Task.isCancelled,
                   self.baseTrackKey == expectedTrackKey {
                    self.removeLockScreenArtwork()
                }
                #endif
            }
        }
    }

    #if os(iOS)
    private func lockScreenLyricLine(activeIndex: Int?, lyrics: ParsedLyrics?, enabled: Bool) -> String? {
        guard enabled,
              let lines = lyrics?.lines,
              let index = activeIndex,
              lines.indices.contains(index) else {
            return nil
        }
        let text = lines[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func applyLockScreenLyricFields(_ line: String?) {
        if let line {
            info[MPMediaItemPropertyTitle] = line
            info[MPMediaItemPropertyArtist] = baseArtist.isEmpty ? baseTitle : "\(baseTitle) — \(baseArtist)"
            info.removeValue(forKey: MPMediaItemPropertyAlbumTitle)
        } else {
            info[MPMediaItemPropertyTitle] = baseTitle
            info[MPMediaItemPropertyArtist] = baseArtist
            info[MPMediaItemPropertyAlbumTitle] = baseAlbum
        }
    }

    private func refreshLockScreenLyric(activeIndex: Int?, lyrics: ParsedLyrics?, enabled: Bool) {
        guard !info.isEmpty, let player else { return }
        let line = lockScreenLyricLine(activeIndex: activeIndex, lyrics: lyrics, enabled: enabled)
        guard line != appliedLyricLine else { return }
        appliedLyricLine = line
        applyLockScreenLyricFields(line)
        // Keep elapsed time fresh so reassigning nowPlayingInfo never jumps the lock-screen scrubber.
        let elapsed = player.livePlaybackTime
        let rate = player.isPlaying ? Double(AudioStudioManager.shared.tuning.effectivePlaybackRate) : 0.0
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        elapsedAnchor = (elapsed, rate, ProcessInfo.processInfo.systemUptime)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - iOS 26 Full-Screen Lock Screen Artwork Pipeline

    @available(iOS 26.0, *)
    private func loadArtworkData(for track: Track, expectedTrackKey: String) {
        guard let picUrl = track.album.picUrl else { return }
        let isNeteaseCover = URLComponents(string: picUrl)?.host?.lowercased()
            .hasSuffix(".music.126.net") == true
        guard let requestURL = isNeteaseCover
            ? picUrl.resizedImageURL(2048) : picUrl.resizedImageURL(1024) else {
            loadCachedArtwork(for: track, expectedTrackKey: expectedTrackKey)
            return
        }
        artworkTask?.cancel()
        artworkTask = Task { [weak self, requestURL] in
            do {
                var request = URLRequest(url: requestURL)
                request.cachePolicy = .returnCacheDataElseLoad
                let (data, _) = try await URLSession.shared.data(for: request)
                try Task.checkCancellation()
                guard let self,
                      self.baseTrackKey == expectedTrackKey,
                      self.representedTrack?.album.picUrl == picUrl else { return }
                guard let image = UIImage(data: data) else {
                    self.loadCachedArtwork(for: track, expectedTrackKey: expectedTrackKey)
                    return
                }
                self.artworkData = data
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                // Square + fullscreen in ONE atomic write: publishing the new square cover
                // while the previous song's animated artwork is still attached makes iOS 26
                // drop to the square first! Hold it in `pendingSquareArtwork` until ready.
                self.pendingSquareArtwork = artwork
                self.pendingSquareTrackKey = expectedTrackKey
                if !self.prepareLockScreenArtwork(fallbackImage: image) {
                    self.pendingSquareArtwork = nil
                    self.pendingSquareTrackKey = nil
                    self.info[MPMediaItemPropertyArtwork] = artwork
                    MPNowPlayingInfoCenter.default().nowPlayingInfo = self.info
                }
            } catch {
                guard !Task.isCancelled, let self,
                      self.baseTrackKey == expectedTrackKey else { return }
                self.loadCachedArtwork(for: track, expectedTrackKey: expectedTrackKey)
            }
        }
    }

    @available(iOS 26.0, *)
    func applyLockScreenArtworkPreference() {
        prewarmTask?.cancel()
        prewarmTask = nil
        prewarmedArtwork = [:]
        prewarmedArtworkOrder = []
        removeLockScreenArtwork()
        if SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
           !ProcessInfo.processInfo.isLowPowerModeEnabled {
            lockScreenArtworkStopped = false
            if Self.shouldLoadLockScreenArtworkOnPreferenceChange(
                enabled: SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
                lowPowerMode: SettingsManager.shared.lowPowerMode,
                hasTrack: representedTrack != nil && baseTrackKey != nil
            ), let track = representedTrack, let trackKey = baseTrackKey {
                artworkTask?.cancel()
                loadArtwork(for: track, expectedTrackKey: trackKey)
            }
        }
        reassertRemoteCommands()
    }

    /// Marks animated artwork as paused without removing the already-published fullscreen cover
    /// so pausing or scrubbing on the Lock Screen never flashes back to a square thumbnail.
    @available(iOS 26.0, *)
    private func stopLockScreenArtwork() {
        lockScreenArtworkStopped = true
        lockScreenArtworkTask?.cancel()
        lockScreenArtworkTask = nil
    }

    @available(iOS 26.0, *)
    private func cancelLockScreenArtworkRequest() {
        lockScreenArtworkTask?.cancel()
        lockScreenArtworkTask = nil
        motionArtworkTask?.cancel()
        motionArtworkTask = nil
        publishedMotionTrackKey = nil
        pendingSquareArtwork = nil
        pendingSquareTrackKey = nil
        lockScreenArtworkRequest?.cancel()
        lockScreenArtworkRequest = nil
        squareLockScreenArtworkRequest?.cancel()
        squareLockScreenArtworkRequest = nil
        lockScreenArtworkRequestID = nil
    }

    @available(iOS 26.0, *)
    private func removeLockScreenArtwork(publish: Bool = true) {
        lockScreenArtworkTask?.cancel()
        lockScreenArtworkTask = nil
        motionArtworkTask?.cancel()
        motionArtworkTask = nil
        publishedMotionTrackKey = nil
        pendingSquareArtwork = nil
        pendingSquareTrackKey = nil
        lockScreenArtworkRequest?.cancel()
        lockScreenArtworkRequest = nil
        squareLockScreenArtworkRequest?.cancel()
        squareLockScreenArtworkRequest = nil
        preparedLockScreenArtwork = nil
        preparedSquareLockScreenArtwork = nil
        preparedLockScreenArtworkTrackKey = nil
        Task { await LockScreenArtworkStore.shared.noteArtworkRemoved() }
        info.removeValue(forKey: MPNowPlayingInfoProperty3x4AnimatedArtwork)
        info.removeValue(forKey: MPNowPlayingInfoProperty1x1AnimatedArtwork)
        lockScreenArtworkRequestID = nil
        if publish, baseTrackKey != nil {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        }
    }

    @available(iOS 26.0, *)
    private func makeLockScreenArtwork(
        trackKey: String,
        trackID: Int,
        data: Data,
        useFaceFraming: Bool,
        previewImage: UIImage?,
        fallbackImage: UIImage
    ) -> MPMediaItemAnimatedArtwork {
        let requestID = UUID()
        lockScreenArtworkRequestID = requestID
        Self.lockScreenArtworkLogger.notice("Publishing Lock Screen fullscreen artwork for song \(trackID, privacy: .public), request \(requestID, privacy: .public)")
        let request = LockScreenArtworkRequest(id: requestID, data: data, useFaceFraming: useFaceFraming)
        let artwork = MPMediaItemAnimatedArtwork(
            artworkID: LockScreenArtworkStore.identifier(data: data, useFaceFraming: useFaceFraming),
            previewImageRequestHandler: { _, completion in
                if let previewImage {
                    completion(previewImage)
                    return
                }
                Task {
                    let preview = try? await LockScreenArtworkStore.shared.previewData(from: data, useFaceFraming: useFaceFraming)
                    completion(preview.flatMap { UIImage(data: $0) } ?? fallbackImage)
                }
            },
            videoAssetFileURLRequestHandler: { _, completion in
                Task {
                    completion(await request.fileURL())
                }
            }
        )
        lockScreenArtworkRequest = request
        preparedLockScreenArtwork = artwork
        preparedLockScreenArtworkTrackKey = trackKey
        return artwork
    }

    @available(iOS 26.0, *)
    private func makeMotionLockScreenArtwork(
        trackKey: String,
        trackID: Int,
        videoURL: URL,
        previewImage: UIImage?,
        fallbackImage: UIImage
    ) -> MPMediaItemAnimatedArtwork {
        let requestID = UUID()
        lockScreenArtworkRequestID = requestID
        Self.lockScreenArtworkLogger.notice("Publishing real motion Lock Screen artwork for song \(trackID, privacy: .public), request \(requestID, privacy: .public)")
        let request = LockScreenArtworkRequest(id: requestID, motionVideoURL: videoURL)
        let artwork = MPMediaItemAnimatedArtwork(
            artworkID: LockScreenArtworkStore.motionIdentifier(videoURL: videoURL),
            previewImageRequestHandler: { _, completion in
                if let previewImage {
                    completion(previewImage)
                    return
                }
                Task {
                    let preview = try? await LockScreenArtworkStore.shared.motionPreviewData(from: videoURL)
                    completion(preview.flatMap { UIImage(data: $0) } ?? fallbackImage)
                }
            },
            videoAssetFileURLRequestHandler: { _, completion in
                Task {
                    completion(await request.fileURL())
                }
            }
        )
        lockScreenArtworkRequest = request
        preparedLockScreenArtwork = artwork
        preparedLockScreenArtworkTrackKey = trackKey
        publishedMotionTrackKey = trackKey
        return artwork
    }

    @available(iOS 26.0, *)
    private func makeSquareMotionLockScreenArtwork(
        trackKey: String,
        trackID: Int,
        videoURL: URL,
        previewImage: UIImage?,
        fallbackImage: UIImage
    ) -> MPMediaItemAnimatedArtwork {
        let requestID = UUID()
        Self.lockScreenArtworkLogger.notice("Publishing 1:1 motion Lock Screen artwork for song \(trackID, privacy: .public), request \(requestID, privacy: .public)")
        let request = LockScreenArtworkRequest(id: requestID, squareMotionVideoURL: videoURL)
        let artwork = MPMediaItemAnimatedArtwork(
            artworkID: LockScreenArtworkStore.squareMotionIdentifier(videoURL: videoURL),
            previewImageRequestHandler: { _, completion in
                if let previewImage {
                    completion(previewImage)
                    return
                }
                Task {
                    let preview = try? await LockScreenArtworkStore.shared.squareMotionPreviewData(from: videoURL)
                    completion(preview.flatMap { UIImage(data: $0) } ?? fallbackImage)
                }
            },
            videoAssetFileURLRequestHandler: { _, completion in
                Task {
                    completion(await request.fileURL())
                }
            }
        )
        squareLockScreenArtworkRequest = request
        preparedSquareLockScreenArtwork = artwork
        preparedLockScreenArtworkTrackKey = trackKey
        publishedMotionTrackKey = trackKey
        return artwork
    }

    /// Upgrades the Lock Screen artwork slots to the real Apple Music animated video cover
    /// whenever one is cached or finishes downloading (#28).
    @available(iOS 26.0, *)
    private func scheduleMotionLockScreenArtworkUpgrade(
        for track: Track,
        trackKey: String,
        fallbackImage: UIImage?
    ) {
        let settings = SettingsManager.shared
        let supportedKeys = MPNowPlayingInfoCenter.supportedAnimatedArtworkKeys
        let supports3x4 = supportedKeys.contains(MPNowPlayingInfoProperty3x4AnimatedArtwork)
        let supports1x1 = supportedKeys.contains(MPNowPlayingInfoProperty1x1AnimatedArtwork)
        guard settings.motionCoverEnabled,
              settings.lockScreenFullScreenArtworkEnabled,
              !settings.lowPowerMode,
              !lockScreenArtworkStopped,
              publishedMotionTrackKey != trackKey,
              supports3x4 || supports1x1 else { return }

        motionArtworkTask?.cancel()
        motionArtworkTask = Task { [weak self] in
            let videoURL: URL?
            if let cached = MotionCoverStore.shared.cached(for: track) {
                videoURL = cached
            } else {
                videoURL = await MotionCoverStore.shared.video(for: track)
            }
            guard !Task.isCancelled,
                  let self,
                  let videoURL,
                  self.baseTrackKey == trackKey,
                  !self.lockScreenArtworkStopped,
                  SettingsManager.shared.motionCoverEnabled,
                  SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
                  !SettingsManager.shared.lowPowerMode else { return }

            let previewData = supports3x4 ? (try? await LockScreenArtworkStore.shared.motionPreviewData(from: videoURL)) : nil
            let squarePreviewData = supports1x1 ? (try? await LockScreenArtworkStore.shared.squareMotionPreviewData(from: videoURL)) : nil
            guard !Task.isCancelled,
                  self.baseTrackKey == trackKey,
                  !self.lockScreenArtworkStopped else { return }

            let fallback = fallbackImage ?? self.artworkData.flatMap(UIImage.init(data:))
                ?? (previewData.flatMap(UIImage.init(data:)))
                ?? (squarePreviewData.flatMap(UIImage.init(data:)))
            guard let fallback else { return }
            self.mergePendingSquareArtwork(for: trackKey)
            if supports3x4 {
                let preview = previewData.flatMap(UIImage.init(data:)) ?? fallback
                self.info[MPNowPlayingInfoProperty3x4AnimatedArtwork] = self.makeMotionLockScreenArtwork(
                    trackKey: trackKey,
                    trackID: track.id,
                    videoURL: videoURL,
                    previewImage: preview,
                    fallbackImage: fallback
                )
            }
            if supports1x1 {
                let sqPreview = squarePreviewData.flatMap(UIImage.init(data:)) ?? fallback
                self.info[MPNowPlayingInfoProperty1x1AnimatedArtwork] = self.makeSquareMotionLockScreenArtwork(
                    trackKey: trackKey,
                    trackID: track.id,
                    videoURL: videoURL,
                    previewImage: sqPreview,
                    fallbackImage: fallback
                )
            }
            self.publishMetadata()
            Task {
                if supports3x4 {
                    await LockScreenArtworkStore.shared.noteMotionArtworkPublished(videoURL: videoURL)
                }
                if supports1x1 {
                    await LockScreenArtworkStore.shared.noteSquareMotionArtworkPublished(videoURL: videoURL)
                }
            }
        }
    }

    @available(iOS 26.0, *)
    @discardableResult
    private func prepareLockScreenArtwork(fallbackImage: UIImage? = nil) -> Bool {
        guard SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
              !ProcessInfo.processInfo.isLowPowerModeEnabled,
              !lockScreenArtworkStopped,
              MPNowPlayingInfoCenter.supportedAnimatedArtworkKeys.contains(
                MPNowPlayingInfoProperty3x4AnimatedArtwork
              ),
              let track = representedTrack,
              let trackKey = baseTrackKey,
              let data = artworkData,
              let fallbackImage = fallbackImage ?? UIImage(data: data) else { return false }
        let useFaceFraming = SettingsManager.shared.lockScreenFaceFramingEnabled
        if let picUrl = track.album.picUrl,
           let cached = prewarmedArtwork[picUrl],
           cached.useFaceFraming == useFaceFraming {
            publishLockScreenArtwork(
                track: track,
                trackKey: trackKey,
                data: data,
                useFaceFraming: useFaceFraming,
                previewImage: cached.preview,
                fallbackImage: fallbackImage
            )
            return true
        }
        let requestID = UUID()
        lockScreenArtworkRequestID = requestID
        lockScreenArtworkTask?.cancel()
        lockScreenArtworkTask = Task { [weak self] in
            do {
                let previewData = try await LockScreenArtworkStore.shared.previewData(
                    from: data,
                    useFaceFraming: useFaceFraming
                )
                try Task.checkCancellation()
                guard let self,
                      self.lockScreenArtworkRequestID == requestID,
                      self.baseTrackKey == trackKey,
                      SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
                      !ProcessInfo.processInfo.isLowPowerModeEnabled,
                      !self.lockScreenArtworkStopped else { return }
                guard let preview = UIImage(data: previewData) else {
                    self.mergePendingSquareArtwork(for: trackKey)
                    self.removeLockScreenArtwork()
                    self.maybePrewarmNextLockScreenArtwork()
                    return
                }
                self.publishLockScreenArtwork(
                    track: track,
                    trackKey: trackKey,
                    data: data,
                    useFaceFraming: useFaceFraming,
                    previewImage: preview,
                    fallbackImage: fallbackImage
                )
            } catch is CancellationError {
                // Superseded by track change or toggle-off.
            } catch {
                Self.lockScreenArtworkLogger.error("Failed to prepare Lock Screen artwork: \(error.localizedDescription, privacy: .public)")
                guard let self, self.lockScreenArtworkRequestID == requestID else { return }
                self.mergePendingSquareArtwork(for: trackKey)
                self.removeLockScreenArtwork()
                self.maybePrewarmNextLockScreenArtwork()
            }
        }
        return true
    }

    @available(iOS 26.0, *)
    private func mergePendingSquareArtwork(for trackKey: String) {
        if pendingSquareTrackKey == trackKey, let pendingSquareArtwork {
            info[MPMediaItemPropertyArtwork] = pendingSquareArtwork
        }
        pendingSquareArtwork = nil
        pendingSquareTrackKey = nil
    }

    @available(iOS 26.0, *)
    private func publishLockScreenArtwork(
        track: Track,
        trackKey: String,
        data: Data,
        useFaceFraming: Bool,
        previewImage: UIImage,
        fallbackImage: UIImage
    ) {
        let settings = SettingsManager.shared
        if Self.resolvedLockScreenArtworkSource(
            hasMotionVideo: MotionCoverStore.shared.cached(for: track) != nil,
            motionCoverEnabled: settings.motionCoverEnabled,
            lockScreenFullScreenEnabled: settings.lockScreenFullScreenArtworkEnabled,
            lowPowerMode: settings.lowPowerMode
        ) == .motionVideo, let motionURL = MotionCoverStore.shared.cached(for: track) {
            let supportedKeys = MPNowPlayingInfoCenter.supportedAnimatedArtworkKeys
            let supports3x4 = supportedKeys.contains(MPNowPlayingInfoProperty3x4AnimatedArtwork)
            let supports1x1 = supportedKeys.contains(MPNowPlayingInfoProperty1x1AnimatedArtwork)
            mergePendingSquareArtwork(for: trackKey)
            if supports3x4 {
                info[MPNowPlayingInfoProperty3x4AnimatedArtwork] = makeMotionLockScreenArtwork(
                    trackKey: trackKey,
                    trackID: track.id,
                    videoURL: motionURL,
                    previewImage: previewImage,
                    fallbackImage: fallbackImage
                )
            }
            if supports1x1 {
                info[MPNowPlayingInfoProperty1x1AnimatedArtwork] = makeSquareMotionLockScreenArtwork(
                    trackKey: trackKey,
                    trackID: track.id,
                    videoURL: motionURL,
                    previewImage: nil,
                    fallbackImage: fallbackImage
                )
            }
            publishMetadata()
            Task {
                if supports3x4 {
                    await LockScreenArtworkStore.shared.noteMotionArtworkPublished(videoURL: motionURL)
                }
                if supports1x1 {
                    await LockScreenArtworkStore.shared.noteSquareMotionArtworkPublished(videoURL: motionURL)
                }
            }
            lockScreenArtworkTask = nil
            maybePrewarmNextLockScreenArtwork()
            return
        }
        mergePendingSquareArtwork(for: trackKey)
        info[MPNowPlayingInfoProperty3x4AnimatedArtwork] = makeLockScreenArtwork(
            trackKey: trackKey,
            trackID: track.id,
            data: data,
            useFaceFraming: useFaceFraming,
            previewImage: previewImage,
            fallbackImage: fallbackImage
        )
        publishMetadata()
        Task { await LockScreenArtworkStore.shared.noteArtworkPublished(data: data, useFaceFraming: useFaceFraming) }
        lockScreenArtworkTask = nil
        scheduleMotionLockScreenArtworkUpgrade(for: track, trackKey: trackKey, fallbackImage: fallbackImage)
        maybePrewarmNextLockScreenArtwork()
    }

    @available(iOS 26.0, *)
    private func maybePrewarmNextLockScreenArtwork() {
        guard SettingsManager.shared.lockScreenFullScreenArtworkEnabled,
              !ProcessInfo.processInfo.isLowPowerModeEnabled,
              !lockScreenArtworkStopped,
              lockScreenArtworkTask == nil,
              let next = player?.upcomingTracks.first,
              next.id != representedTrack?.id else { return }
        let network = DownloadManager.shared.network
        guard network.isKnown, network.connected, !network.expensive, !network.constrained else { return }
        let useFaceFraming = SettingsManager.shared.lockScreenFaceFramingEnabled
        prewarmTask?.cancel()
        prewarmTask = Task(priority: .utility) { [weak self] in
            await self?.prewarmLockScreenArtwork(for: next, useFaceFraming: useFaceFraming)
        }
    }

    @available(iOS 26.0, *)
    private func prewarmLockScreenArtwork(for track: Track, useFaceFraming: Bool) async {
        guard let picUrl = track.album.picUrl else { return }
        if let existing = prewarmedArtwork[picUrl], existing.useFaceFraming == useFaceFraming { return }
        let isNeteaseCover = URLComponents(string: picUrl)?.host?.lowercased()
            .hasSuffix(".music.126.net") == true
        guard let requestURL = isNeteaseCover
            ? picUrl.resizedImageURL(2048) : picUrl.resizedImageURL(1024) else { return }
        do {
            try await Task.sleep(for: .seconds(3))
            var request = URLRequest(url: requestURL)
            request.cachePolicy = .returnCacheDataElseLoad
            let (data, _) = try await URLSession.shared.data(for: request)
            try Task.checkCancellation()
            let previewData = try await LockScreenArtworkStore.shared.previewData(
                from: data,
                useFaceFraming: useFaceFraming
            )
            try Task.checkCancellation()
            _ = try await LockScreenArtworkStore.shared.prepare(
                data: data,
                useFaceFraming: useFaceFraming,
                requestID: UUID(),
                onScreen: false
            )
            try Task.checkCancellation()
            guard let preview = UIImage(data: previewData) else { return }
            prewarmedArtwork[picUrl] = (data: data, preview: preview, useFaceFraming: useFaceFraming)
            prewarmedArtworkOrder.removeAll { $0 == picUrl }
            prewarmedArtworkOrder.append(picUrl)
            while prewarmedArtworkOrder.count > 2 {
                prewarmedArtwork.removeValue(forKey: prewarmedArtworkOrder.removeFirst())
            }
        } catch is CancellationError {
            // Superseded by track change.
        } catch {
            Self.lockScreenArtworkLogger.error("Failed to pre-warm Lock Screen artwork for song \(track.id, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }
    #endif
}
