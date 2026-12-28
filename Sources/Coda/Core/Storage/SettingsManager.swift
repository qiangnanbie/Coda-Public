import Combine
import SwiftUI

enum AudioQuality: String, CaseIterable, Identifiable, Codable {
    case standard
    case higher
    case exhigh
    case lossless
    case hires
    case jyeffect
    case sky
    case jymaster

    var id: String { rawValue }

    /// The one name every platform's tier is shown by. A platform's own
    /// product name (超清母带, 蝰蛇全景声…) is only added beside it, through
    /// `brandName(_:)`, so one platform's brand never names another's file.
    var displayName: String {
        switch self {
        case .standard: return String(localized: "标准")
        case .higher: return String(localized: "较高")
        case .exhigh: return String(localized: "高品质")
        case .lossless: return String(localized: "无损")
        case .hires: return "Hi-Res"
        case .jyeffect: return String(localized: "高清臻音")
        case .sky: return String(localized: "全景声")
        case .jymaster: return String(localized: "母带")
        }
    }

    /// The platform's own name for a tier the unified name covers for
    /// several different products; nil where the unified name is enough.
    func brandName(_ provider: MusicProvider) -> String? {
        switch (provider, self) {
        case (.netease, .jymaster): return String(localized: "超清母带")
        case (.netease, .sky): return String(localized: "沉浸环绕声")
        case (.kugou, .jymaster): return String(localized: "蝰蛇超清")
        case (.kugou, .sky): return String(localized: "蝰蛇全景声")
        default: return nil
        }
    }

    static let playbackChoices: [AudioQuality] = [.standard, .exhigh, .lossless, .hires]

    var normalizedPlaybackChoice: AudioQuality {
        switch self {
        case .standard: return .standard
        case .higher, .exhigh: return .exhigh
        case .lossless: return .lossless
        case .hires, .jyeffect, .sky, .jymaster: return .hires
        }
    }
}

/// Downloads come from custom sources, which offer the LX tiers.
enum DownloadQuality: String, CaseIterable, Identifiable {
    case followPlayback
    case standard
    case higher
    case exhigh
    case lossless
    case hires
    case master

    var id: String { rawValue }

    /// Nil follows the playback preference.
    var fixedQuality: AudioQuality? {
        switch self {
        case .followPlayback: return nil
        case .standard: return .standard
        case .higher: return .higher
        case .exhigh: return .exhigh
        case .lossless: return .lossless
        case .hires: return .hires
        case .master: return .jymaster
        }
    }

    var displayName: String {
        fixedQuality.map { AudioQualityOption.unifiedTitle(quality: $0) } ?? String(localized: "跟随播放音质")
    }

    static var fixedChoices: [DownloadQuality] { allCases.filter { $0 != .followPlayback } }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case auto, light, dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .auto: return String(localized: "跟随系统")
        case .light: return String(localized: "浅色")
        case .dark: return String(localized: "深色")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// What to show above Japanese lyrics.
enum LyricsAnnotation: String, CaseIterable, Identifiable {
    case off
    case romaji
    case furigana

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .off: return String(localized: "关闭")
        case .romaji: return String(localized: "罗马音")
        case .furigana: return String(localized: "汉字读音")
        }
    }
}

/// Where playback looks for a stream once nothing local plays.
enum PlaybackSourceMode: String, CaseIterable, Identifiable, Sendable {
    /// The platforms' own interfaces and the custom sources, asked at once.
    case auto
    /// Only the platforms' own interfaces.
    case official
    /// Only the imported custom sources.
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return String(localized: "自动")
        case .official: return String(localized: "官方")
        case .custom: return String(localized: "自定义")
        }
    }

    var summary: String {
        switch self {
        case .auto: return String(localized: "优先使用歌曲所属平台的官方音源；无权限或未达到期望音质时，再自动尝试其他已启用平台与自定义音源。")
        case .official: return String(localized: "仅使用官方音源，优先歌曲所属平台；无权限或未达到期望音质时，再尝试其他已启用平台。")
        case .custom: return String(localized: "只使用已启用的自定义音源，所有歌曲都从自定义音源获取，不请求官方接口。")
        }
    }

    var usesOfficial: Bool { self != .custom }
    var usesCustom: Bool { self != .official }
}

/// One stop on the expected-quality slider. Spatial audio is a separate
/// switch, since it is a different mix rather than a higher tier.
enum PlaybackQualityLevel: String, CaseIterable, Identifiable, Sendable {
    case standard, higher, exhigh, lossless, hires, master, highest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return String(localized: "标准")
        case .higher: return String(localized: "较高")
        case .exhigh: return String(localized: "高品质")
        case .lossless: return String(localized: "无损")
        case .hires: return String(localized: "Hi-Res")
        case .master: return String(localized: "母带")
        case .highest: return String(localized: "最高")
        }
    }

    /// What the stop asks for, for the label under the slider.
    var detail: String {
        switch self {
        case .standard: return String(localized: "128 kbps")
        case .higher: return String(localized: "192 kbps")
        case .exhigh: return String(localized: "320 kbps")
        case .lossless: return String(localized: "16 bit / 44.1 kHz")
        case .hires: return String(localized: "24 bit 及以上")
        case .master: return String(localized: "母带音质，没有时取最好的一档")
        case .highest: return String(localized: "取能播放的最高一档")
        }
    }

    /// The fixed tier, or nil for "always the highest".
    var quality: AudioQuality? {
        switch self {
        case .standard: return .standard
        case .higher: return .higher
        case .exhigh: return .exhigh
        case .lossless: return .lossless
        case .hires: return .hires
        case .master: return .jymaster
        case .highest: return nil
        }
    }

    init(quality: AudioQuality, alwaysHighest: Bool) {
        if alwaysHighest { self = .highest; return }
        switch quality {
        case .standard: self = .standard
        case .higher: self = .higher
        case .exhigh: self = .exhigh
        case .lossless: self = .lossless
        case .hires, .jyeffect, .sky: self = .hires
        case .jymaster: self = .master
        }
    }
}

enum MVPreferredQuality: String, CaseIterable, Identifiable, Codable, Sendable {
    case p1080 = "1080"
    case p720 = "720"
    case p480 = "480"
    var id: String { rawValue }
    var resolutionValue: Int { Int(rawValue) ?? 1080 }
    var displayName: String {
        switch self {
        case .p1080: return "1080P 超清"
        case .p720: return "720P 高清"
        case .p480: return "480P 流畅"
        }
    }
}

enum MVPresentationStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case embedded
    case background
    case standalone
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .embedded: return "全幅融入播放页（横版影院全幅 · 竖屏全幅配歌词）"
        case .background: return "仅竖屏全幅动态背景"
        case .standalone: return "独立全屏视频窗口"
        }
    }
    var shortName: String {
        switch self {
        case .embedded: return "嵌入播放页"
        case .background: return "动态背景"
        case .standalone: return "独立播放器"
        }
    }
}

enum MVAudioSourceMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case followTrackAudio
    case mvOriginalAudio
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .followTrackAudio: return "跟随歌曲高音质音源（MV 静音同步）"
        case .mvOriginalAudio: return "直接使用 MV 原声音轨（原声直出）"
        }
    }
    var shortName: String {
        switch self {
        case .followTrackAudio: return "歌曲音源"
        case .mvOriginalAudio: return "MV 原声"
        }
    }
}

enum LockScreenLeftActionStyle: String, CaseIterable, Identifiable, Sendable {
    case likeAndModeMenu
    case modeCycleOnly
    case likeOnly
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .likeAndModeMenu: return "喜欢 + 切换播放模式菜单（···）"
        case .modeCycleOnly: return "一键切换随机 / 播放模式"
        case .likeOnly: return "仅喜欢收藏（★）"
        }
    }
}

@MainActor
final class SettingsManager: ObservableObject {
    static let shared = SettingsManager()

    /// Internal rather than private: `AudioCache` reads its own limit straight
    /// from `UserDefaults` before any settings object exists, and must spell
    /// the key the same way.
    enum Keys {
        static let quality = "settings.audioQuality"
        static let highestQuality = "settings.alwaysHighestAudioQuality"
        static let preferSpatialAudio = "settings.preferSpatialAudio"
        static let autoPreferSource = "settings.autoPreferSource"  // replaced by `sourceMode`
        static let sourceMode = "settings.playbackSourceMode"
        static let preferOriginPlatformSource = "settings.preferOriginPlatformSource"
        static let preferHighestQualityOverSpeed = "settings.preferHighestQualityOverSpeed"
        static let unifiedPlaybackControlsEnabled = "settings.unifiedPlaybackControlsEnabled"
        static let lockScreenLiveActivityControlsEnabled = "settings.lockScreenLiveActivityControlsEnabled.v2"
        static let lockScreenLeftActionStyle = "settings.lockScreenLeftActionStyle"
        static let mvFeatureEnabled = "settings.mvFeatureEnabled.v2"
        static let mvAsDynamicBackgroundEnabled = "settings.mvAsDynamicBackgroundEnabled"
        static let mvPreferredQuality = "settings.mvPreferredQuality"
        static let mvPresentationStyle = "settings.mvPresentationStyle"
        static let mvAudioSourceMode = "settings.mvAudioSourceMode"
        static let mvSyncWithLyricsAndProgress = "settings.mvSyncWithLyricsAndProgress"
        static let mvAutoFollowNextTrack = "settings.mvAutoFollowNextTrack.v2"
        static let autoPlayOnLaunchEnabled = "settings.autoPlayOnLaunchEnabled"
        static let enhancedFeaturesEnabled = "settings.enhancedFeaturesEnabled"
        static let lowPowerMode = "settings.lowPowerMode"
        static let homeSnapshotCacheEnabled = "settings.homeSnapshotCacheEnabled"
        static let highResCoverDisplayEnabled = "settings.highResCoverDisplayEnabled"
        static let mvActionBarMigratedV1 = "settings.mvActionBarMigratedV1"
        static let wifiQuality = "settings.wifiPlaybackQuality"
        static let cellularQuality = "settings.cellularPlaybackQuality"
        static let downloadQuality = "settings.downloadQuality"
        static let autoScanLocalMusic = "settings.autoScanLocalMusic"
        static let appearance = "settings.appearance"
        static let showTranslation = "settings.showLyricsTranslation"
        static let showRomaji = "settings.showLyricsRomaji"  // migrated to `annotation`
        static let annotation = "settings.lyricsAnnotation"
        static let verbatimLyrics = "settings.verbatimLyrics"
        static let volume = "settings.volume"
        static let fmMode = "settings.fmMode"
        /// Removed settings from older builds, deleted at launch.
        static let legacySourceKeys = ["settings.enableUnblock", "settings.enabledUnblockSources"]
        static let autoCheckUpdates = "settings.autoCheckUpdates"
        static let desktopLyrics = "settings.showDesktopLyrics"
        static let automix = "settings.automixEnabled"
        /// Removed settings from older builds, deleted at launch.
        static let legacyAutoMixKeys = [
            "settings.automixTransitions", "settings.automixOrder",
            "settings.loudnessCompensation", "settings.audioCacheLimit",
            "settings.gaplessPlayback",
        ]
        #if os(iOS)
        static let motionCover = "settings.motionCover"
        static let motionCoverDataSaver = "settings.motionCoverDataSaver"
        static let keepNowPlayingAwake = "settings.keepNowPlayingAwake"
        static let mixWithOtherApps = "settings.mixWithOtherApps"
        static let mixWithOtherAppsMigratedV2 = "settings.mixWithOtherAppsMigratedV2"
        static let showLockScreenLyrics = "settings.showLockScreenLyrics"
        static let lockScreenFullScreenArtworkEnabled = "settings.lockScreenFullScreenArtworkEnabled"
        static let lockScreenFaceFramingEnabled = "settings.lockScreenFaceFramingEnabled"
        static let shakeToRotate = "settings.shakeToRotate"
        #endif
        static let desktopLyricsCentered = "settings.desktopLyricsCentered"
        static let desktopLyricsLocked = "settings.desktopLyricsLocked"
        #if os(macOS)
        static let customDownloadDirectory = "settings.customDownloadDirectory"
        #endif
        static let wideCoverFlowEnabled = "settings.wideCoverFlowEnabled"
        static let mainWindowAmbientBackground = "settings.showMainWindowAmbientBackground"
        static let mainWindowAmbientBackgroundIntensity = "settings.mainWindowAmbientBackgroundIntensity"
        static let enableAudioCache = "settings.enableAudioCache"
        static let wifiPrefetchCount = "settings.wifiPrefetchCount"
        static let cellularPrefetchCount = "settings.cellularPrefetchCount"
        static let audioCacheSizeMB = "settings.audioCacheSizeMB"
        static let audioCacheAutomatic = "settings.audioCacheAutomatic"
        static let playerActionBarItems = "settings.playerActionBarItems"
        static let mergedCollectionEnabled = "settings.mergedCollectionEnabled"
        static let mergedCollectionIncludeAllLiked = "settings.mergedCollectionIncludeAllLiked"
        static let mergedCollectionDedupSameSong = "settings.mergedCollectionDedupSameSong"
        static let mergedCollectionSortMode = "settings.mergedCollectionSortMode"
        static let aggregateRoamingEnabled = "settings.aggregateRoamingEnabled"
        static let aggregateRoamingProviders = "settings.aggregateRoamingProviders"
        static let aggregateRoamingModes = "settings.aggregateRoamingModes"
        static let aggregateRoamingSelections = "settings.aggregateRoamingSelections"
        static let aggregateRoamingWeights = "settings.aggregateRoamingWeights"
        static let aggregateRoamingTasteBoostEnabled = "settings.aggregateRoamingTasteBoostEnabled"
        static let compactFeaturedCards = "settings.compactFeaturedCards"
        static let listeningStatsEnabled = "settings.listeningStatsEnabled"
        static let featuredCardOrder = "settings.featuredCardOrder"
    }

    /// The tier the current network asks for. Set by the network's slider;
    /// a direct change (picking a tier while playing) becomes that slider's value.
    @Published var audioQuality: AudioQuality {
        didSet {
            RunLog.setting("播放音质", oldValue, audioQuality)
            UserDefaults.standard.set(audioQuality.rawValue, forKey: Keys.quality)
            storeActiveLevel()
        }
    }

    @Published var alwaysHighestAudioQuality: Bool {
        didSet {
            RunLog.setting("始终最高音质", oldValue, alwaysHighestAudioQuality)
            UserDefaults.standard.set(alwaysHighestAudioQuality, forKey: Keys.highestQuality)
            storeActiveLevel()
        }
    }

    /// Expected quality on Wi-Fi and wired networks.
    @Published var wifiPlaybackQuality: PlaybackQualityLevel {
        didSet {
            RunLog.setting("Wi-Fi 播放音质", oldValue, wifiPlaybackQuality)
            UserDefaults.standard.set(wifiPlaybackQuality.rawValue, forKey: Keys.wifiQuality)
            if !usesCellularQuality, !isApplyingLevel { applyActiveLevel() }
        }
    }

    /// Expected quality on cellular, a personal hotspot or Low Data Mode.
    @Published var cellularPlaybackQuality: PlaybackQualityLevel {
        didSet {
            RunLog.setting("蜂窝网络播放音质", oldValue, cellularPlaybackQuality)
            UserDefaults.standard.set(cellularPlaybackQuality.rawValue, forKey: Keys.cellularQuality)
            if usesCellularQuality, !isApplyingLevel { applyActiveLevel() }
        }
    }

    /// Whether the current network is metered, so the cellular slider applies.
    @Published private(set) var usesCellularQuality = false

    /// Asks for the spatial mix (Dolby Atmos and the like) first, whatever
    /// the slider says, and plays the slider's tier when a song has none.
    @Published var splitPlaybackQuality = PlaybackEnhancements.splitsNetworks() {
        didSet {
            UserDefaults.standard.set(splitPlaybackQuality, forKey: PlaybackEnhancements.networkQuality)
            if knowsNetwork { updateNetwork(metered: lastMeteredNetwork) }
        }
    }
    private var lastMeteredNetwork = false

    @Published var preferSpatialAudio: Bool {
        didSet { RunLog.setting("优先空间音频", oldValue, preferSpatialAudio); UserDefaults.standard.set(preferSpatialAudio, forKey: Keys.preferSpatialAudio) }
    }

    @Published var playbackSourceMode: PlaybackSourceMode {
        didSet { RunLog.setting("音源模式", oldValue, playbackSourceMode); UserDefaults.standard.set(playbackSourceMode.rawValue, forKey: Keys.sourceMode) }
    }

    /// Prefers the track's originating platform official API before racing other platforms/custom sources.
    @Published var preferOriginPlatformSource: Bool {
        didSet {
            RunLog.setting("优先使用歌曲所属原平台音源", oldValue, preferOriginPlatformSource)
            UserDefaults.standard.set(preferOriginPlatformSource, forKey: Keys.preferOriginPlatformSource)
        }
    }

    private var isApplyingLevel = false

    var activePlaybackQuality: PlaybackQualityLevel {
        #if os(macOS)
        wifiPlaybackQuality
        #else
        usesCellularQuality ? cellularPlaybackQuality : wifiPlaybackQuality
        #endif
    }

    /// Set once the first network report has arrived; until then the Wi-Fi
    /// slider is assumed.
    private var knowsNetwork = false

    /// Follows the network the device is on: the matching slider becomes the
    /// playback preference. The first report always applies, since the tier
    /// restored from the last session may belong to the other network.
    func updateNetwork(metered: Bool) {
        #if os(macOS)
        guard !knowsNetwork || usesCellularQuality else { return }
        knowsNetwork = true
        usesCellularQuality = false
        applyActiveLevel()
        RunLog.info(.settings, "当前网络：桌面端默认，期望音质 \(activePlaybackQuality.title)")
        #else
        lastMeteredNetwork = metered
        let useCellular = splitPlaybackQuality && metered
        guard !knowsNetwork || useCellular != usesCellularQuality else { return }
        let previous = activePlaybackQuality
        knowsNetwork = true
        usesCellularQuality = useCellular
        applyActiveLevel()
        let level = activePlaybackQuality
        RunLog.info(.settings, "当前网络：\(metered ? "蜂窝/计费网络" : "Wi-Fi/常规网络")，期望音质 \(level.title)")
        if level != previous { networkQualityChanged.send(level) }
        #endif
    }

    /// The expected tier changed because the device moved to another kind of
    /// network; the player moves the song that is playing to it.
    let networkQualityChanged = PassthroughSubject<PlaybackQualityLevel, Never>()

    private func applyActiveLevel() {
        let level = activePlaybackQuality
        isApplyingLevel = true
        defer { isApplyingLevel = false }
        if let quality = level.quality {
            if alwaysHighestAudioQuality { alwaysHighestAudioQuality = false }
            if audioQuality != quality { audioQuality = quality }
        } else if !alwaysHighestAudioQuality {
            alwaysHighestAudioQuality = true
        }
    }

    private func storeActiveLevel() {
        guard !isApplyingLevel else { return }
        let level = PlaybackQualityLevel(quality: audioQuality, alwaysHighest: alwaysHighestAudioQuality)
        isApplyingLevel = true
        defer { isApplyingLevel = false }
        #if os(macOS)
        if wifiPlaybackQuality != level {
            wifiPlaybackQuality = level
        }
        #else
        if usesCellularQuality {
            if cellularPlaybackQuality != level { cellularPlaybackQuality = level }
        } else if wifiPlaybackQuality != level {
            wifiPlaybackQuality = level
        }
        #endif
    }

    var preferredPlaybackQuality: AudioQuality {
        activePlaybackQuality.quality ?? .jymaster
    }

    /// Kept per device: what fits one device's storage may not fit another's.
    @Published var downloadQuality: DownloadQuality {
        didSet { RunLog.setting("下载音质", oldValue, downloadQuality); UserDefaults.standard.set(downloadQuality.rawValue, forKey: Keys.downloadQuality) }
    }

    /// The level new downloads request, following the current playback network tier when unset.
    var preferredDownloadQuality: AudioQuality {
        downloadQuality.fixedQuality ?? preferredPlaybackQuality
    }

    /// Automatically scan the iOS Files `Coda` folder for newly added local audio when entering Downloads.
    @Published var autoScanLocalMusic: Bool {
        didSet { RunLog.setting("自动扫描本地音乐", oldValue, autoScanLocalMusic); UserDefaults.standard.set(autoScanLocalMusic, forKey: Keys.autoScanLocalMusic) }
    }

    static let audioCacheSizeRangeMB = 100...10_000
    static let audioCacheSizeStepMB = 100

    /// Use locally stored audio files before resolving a remote source and
    /// retain completed remote playback for future requests.
    @Published var enableAudioCache: Bool {
        didSet { RunLog.setting("歌曲缓存", oldValue, enableAudioCache); UserDefaults.standard.set(enableAudioCache, forKey: Keys.enableAudioCache) }
    }

    static let prefetchCountChoices = [0, 1, 2, 3, 5]

    @Published var wifiPrefetchCount: Int {
        didSet {
            let normalized = Self.prefetchCountChoices.contains(wifiPrefetchCount) ? wifiPrefetchCount : 3
            if normalized != wifiPrefetchCount { wifiPrefetchCount = normalized; return }
            UserDefaults.standard.set(wifiPrefetchCount, forKey: Keys.wifiPrefetchCount)
        }
    }

    @Published var cellularPrefetchCount: Int {
        didSet {
            let normalized = Self.prefetchCountChoices.contains(cellularPrefetchCount) ? cellularPrefetchCount : 0
            if normalized != cellularPrefetchCount { cellularPrefetchCount = normalized; return }
            UserDefaults.standard.set(cellularPrefetchCount, forKey: Keys.cellularPrefetchCount)
        }
    }

    func preferredPrefetchCount(expensiveNetwork: Bool) -> Int {
        #if os(macOS)
        wifiPrefetchCount
        #else
        expensiveNetwork ? cellularPrefetchCount : wifiPrefetchCount
        #endif
    }

    /// Size the song cache from the device's free space instead of
    /// `audioCacheSizeMB`; see `AutomaticCacheLimit`.
    @Published var audioCacheAutomatic: Bool {
        didSet { RunLog.setting("自动缓存上限", oldValue, audioCacheAutomatic); UserDefaults.standard.set(audioCacheAutomatic, forKey: Keys.audioCacheAutomatic) }
    }

    static func normalizedAudioCacheSizeMB(_ value: Int) -> Int {
        let boundedValue = min(
            max(value, audioCacheSizeRangeMB.lowerBound),
            audioCacheSizeRangeMB.upperBound
        )
        let distanceFromLowerBound = boundedValue - audioCacheSizeRangeMB.lowerBound
        return audioCacheSizeRangeMB.lowerBound
            + Int((Double(distanceFromLowerBound) / Double(audioCacheSizeStepMB)).rounded())
                * audioCacheSizeStepMB
    }

    @Published var audioCacheSizeMB: Int {
        didSet {
            let normalizedValue = Self.normalizedAudioCacheSizeMB(audioCacheSizeMB)
            guard normalizedValue == audioCacheSizeMB else {
                audioCacheSizeMB = normalizedValue
                return
            }
            UserDefaults.standard.set(audioCacheSizeMB, forKey: Keys.audioCacheSizeMB)
        }
    }

    /// Light, dark, or following the system. Per device: never taken from sync.
    @Published var appearance: AppAppearance {
        didSet { RunLog.setting("主题", oldValue, appearance); UserDefaults.standard.set(appearance.rawValue, forKey: Keys.appearance) }
    }


    @Published var showLyricsTranslation: Bool {
        didSet { RunLog.setting("歌词翻译", oldValue, showLyricsTranslation); UserDefaults.standard.set(showLyricsTranslation, forKey: Keys.showTranslation) }
    }

    /// Check for updates on launch. When off, no update sheet appears
    /// automatically; the user can still check manually (#42).
    @Published var autoCheckUpdates: Bool {
        didSet {
            RunLog.setting("自动检查更新", oldValue, autoCheckUpdates)
            UserDefaults.standard.set(autoCheckUpdates, forKey: Keys.autoCheckUpdates)
            #if os(macOS)
            UpdaterManager.shared.setAutomaticChecks(autoCheckUpdates)
            #endif
        }
    }

    /// Reading shown for Japanese lyrics: a romaji line above, furigana over
    /// the kanji, or nothing.
    @Published var lyricsAnnotation: LyricsAnnotation {
        didSet { RunLog.setting("日语歌词注音", oldValue, lyricsAnnotation); UserDefaults.standard.set(lyricsAnnotation.rawValue, forKey: Keys.annotation) }
    }

    /// Karaoke-style word-by-word highlighting when the song has verbatim
    /// (yrc) lyrics; falls back to line highlighting when it doesn't.
    @Published private(set) var verbatimLyrics = true

    /// Floating desktop lyrics window (LyricsX-style).
    @Published var showDesktopLyrics: Bool {
        didSet { RunLog.setting("桌面歌词", oldValue, showDesktopLyrics); UserDefaults.standard.set(showDesktopLyrics, forKey: Keys.desktopLyrics) }
    }

    /// The AutoMix master switch (MeloX AutoMix, both platforms). Opt-in:
    /// AutoMix analyzes the upcoming track's audio, which costs CPU and,
    /// for streamed tracks, an extra download. When off, playback defaults to
    /// gapless hand-over.
    @Published var automixEnabled: Bool {
        didSet {
            RunLog.setting("AutoMix", oldValue, automixEnabled)
            UserDefaults.standard.set(automixEnabled, forKey: Keys.automix)
        }
    }

    #if os(iOS)
    /// Keep the screen from auto-locking while the now-playing page is shown.
    @Published var keepNowPlayingAwake: Bool {
        didSet { RunLog.setting("播放页常亮", oldValue, keepNowPlayingAwake); UserDefaults.standard.set(keepNowPlayingAwake, forKey: Keys.keepNowPlayingAwake) }
    }

    /// Smart coexistence with other apps' audio: never pins raw
    /// `.mixWithOthers` (which strips Lock Screen / Control Center / Dynamic
    /// Island controls); instead yields on interruption and reclaims Now
    /// Playing + resumes playback once the other app stops.
    @Published var mixWithOtherApps: Bool {
        didSet { RunLog.setting("与其他应用智能切换播放", oldValue, mixWithOtherApps); UserDefaults.standard.set(mixWithOtherApps, forKey: Keys.mixWithOtherApps) }
    }

    @Published var showLockScreenLyrics: Bool {
        didSet { RunLog.setting("锁屏歌词", oldValue, showLockScreenLyrics); UserDefaults.standard.set(showLockScreenLyrics, forKey: Keys.showLockScreenLyrics) }
    }

    /// Enables iOS 26+ full-screen lock screen cover (3:4) generated from the square cover.
    @Published var lockScreenFullScreenArtworkEnabled: Bool {
        didSet {
            RunLog.setting("锁屏全屏封面与动态封面", oldValue, lockScreenFullScreenArtworkEnabled)
            UserDefaults.standard.set(lockScreenFullScreenArtworkEnabled, forKey: Keys.lockScreenFullScreenArtworkEnabled)
            if #available(iOS 26.0, *) {
                NowPlayingManager.shared.applyLockScreenArtworkPreference()
            }
        }
    }

    /// Uses Vision face/saliency framing for full-screen Lock Screen artwork (default ON).
    @Published var lockScreenFaceFramingEnabled: Bool {
        didSet {
            UserDefaults.standard.set(lockScreenFaceFramingEnabled, forKey: Keys.lockScreenFaceFramingEnabled)
            if #available(iOS 26.0, *) {
                NowPlayingManager.shared.applyLockScreenArtworkPreference()
            }
        }
    }

    /// Match albums with Apple Music's motion artwork and fill the iPhone
    /// player's artwork page with it. Experimental, so off until chosen.
    @Published var motionCoverEnabled: Bool {
        didSet { RunLog.setting("动态封面", oldValue, motionCoverEnabled); UserDefaults.standard.set(motionCoverEnabled, forKey: Keys.motionCover) }
    }

    /// Skip downloading new motion covers on cellular / personal hotspot connections;
    /// already-cached motion covers still play normally.
    @Published var motionCoverDataSaverEnabled: Bool {
        didSet {
            RunLog.setting("动态封面省流模式", oldValue, motionCoverDataSaverEnabled)
            UserDefaults.standard.set(motionCoverDataSaverEnabled, forKey: Keys.motionCoverDataSaver)
        }
    }

    @Published var preferHighestQualityOverSpeed: Bool {
        didSet {
            RunLog.setting("最高音质优先多源比对", oldValue, preferHighestQualityOverSpeed)
            UserDefaults.standard.set(preferHighestQualityOverSpeed, forKey: Keys.preferHighestQualityOverSpeed)
        }
    }

    @Published var mvFeatureEnabled: Bool {
        didSet {
            RunLog.setting("多平台原生 MV 播放", oldValue, mvFeatureEnabled)
            UserDefaults.standard.set(mvFeatureEnabled, forKey: Keys.mvFeatureEnabled)
            if !mvFeatureEnabled {
                mvAsDynamicBackgroundEnabled = false
                NowPlayingMVController.shared.teardownCompletely(player: PlayerService.shared)
                MusicVideoService.shared.clearCache()
            }
        }
    }

    @Published var mvAsDynamicBackgroundEnabled: Bool {
        didSet {
            RunLog.setting("MV 作为播放页动态背景", oldValue, mvAsDynamicBackgroundEnabled)
            UserDefaults.standard.set(mvAsDynamicBackgroundEnabled, forKey: Keys.mvAsDynamicBackgroundEnabled)
        }
    }

    @Published var mvPreferredQuality: MVPreferredQuality {
        didSet { UserDefaults.standard.set(mvPreferredQuality.rawValue, forKey: Keys.mvPreferredQuality) }
    }

    @Published var mvPresentationStyle: MVPresentationStyle {
        didSet { UserDefaults.standard.set(mvPresentationStyle.rawValue, forKey: Keys.mvPresentationStyle) }
    }

    @Published var mvAudioSourceMode: MVAudioSourceMode {
        didSet { UserDefaults.standard.set(mvAudioSourceMode.rawValue, forKey: Keys.mvAudioSourceMode) }
    }

    @Published var mvSyncWithLyricsAndProgress: Bool {
        didSet { UserDefaults.standard.set(mvSyncWithLyricsAndProgress, forKey: Keys.mvSyncWithLyricsAndProgress) }
    }

    @Published var mvAutoFollowNextTrack: Bool {
        didSet {
            RunLog.setting("切歌自动跟随播放下一首 MV", oldValue, mvAutoFollowNextTrack)
            UserDefaults.standard.set(mvAutoFollowNextTrack, forKey: Keys.mvAutoFollowNextTrack)
        }
    }

    @Published var autoPlayOnLaunchEnabled: Bool {
        didSet {
            RunLog.setting("打开应用自动继续播放", oldValue, autoPlayOnLaunchEnabled)
            UserDefaults.standard.set(autoPlayOnLaunchEnabled, forKey: Keys.autoPlayOnLaunchEnabled)
        }
    }

    @Published var shakeToRotate: Bool {
        didSet { RunLog.setting("摇一摇切换横竖屏", oldValue, shakeToRotate); UserDefaults.standard.set(shakeToRotate, forKey: Keys.shakeToRotate) }
    }
    #endif

    /// Lock the desktop-lyrics capsule to the horizontal centre of the screen
    /// instead of the free-drag position (#48).
    @Published var desktopLyricsCentered: Bool {
        didSet { RunLog.setting("桌面歌词水平居中", oldValue, desktopLyricsCentered); UserDefaults.standard.set(desktopLyricsCentered, forKey: Keys.desktopLyricsCentered) }
    }

    /// Lock the desktop-lyrics overlay in place and make it completely click-through.
    @Published var desktopLyricsLocked: Bool {
        didSet { RunLog.setting("锁定桌面歌词", oldValue, desktopLyricsLocked); UserDefaults.standard.set(desktopLyricsLocked, forKey: Keys.desktopLyricsLocked) }
    }

    #if os(macOS)
    /// Optional user-selected download folder on macOS. Nil keeps downloads in the app support store.
    @Published var customDownloadDirectoryPath: String? {
        didSet {
            RunLog.setting("下载目录", oldValue ?? "默认", customDownloadDirectoryPath ?? "默认")
            if let path = customDownloadDirectoryPath, !path.isEmpty {
                UserDefaults.standard.set(path, forKey: Keys.customDownloadDirectory)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.customDownloadDirectory)
            }
        }
    }
    #endif

    /// Whether Mac and iPad wide windows present supported library/song pages in Cover Flow.
    /// Defaults to true and persists across launches; iPhone landscape always shows Cover Flow.
    @Published var wideCoverFlowEnabled: Bool {
        didSet { RunLog.setting("宽屏封面流", oldValue, wideCoverFlowEnabled); UserDefaults.standard.set(wideCoverFlowEnabled, forKey: Keys.wideCoverFlowEnabled) }
    }

    /// Customizable ordered list of quick-action icons shown in the Now Playing utility bar.
    @Published var playerActionBarItems: [PlayerActionBarItem] {
        didSet {
            let normalized = PlayerActionBarItem.normalized(playerActionBarItems)
            if normalized != playerActionBarItems {
                playerActionBarItems = normalized
                return
            }
            UserDefaults.standard.set(normalized.map(\.rawValue), forKey: Keys.playerActionBarItems)
        }
    }

    func resetPlayerActionBarItems() {
        playerActionBarItems = PlayerActionBarItem.defaultItems
    }

    // MARK: - 全平台收藏歌单（同步跟随）

    @Published var mergedCollectionEnabled: Bool {
        didSet {
            RunLog.setting("全平台收藏歌单", oldValue, mergedCollectionEnabled)
            UserDefaults.standard.set(mergedCollectionEnabled, forKey: Keys.mergedCollectionEnabled)
        }
    }

    @Published var mergedCollectionIncludeAllLiked: Bool {
        didSet {
            RunLog.setting("全平台歌单默认融合全部喜欢", oldValue, mergedCollectionIncludeAllLiked)
            UserDefaults.standard.set(mergedCollectionIncludeAllLiked, forKey: Keys.mergedCollectionIncludeAllLiked)
        }
    }

    @Published var mergedCollectionDedupSameSong: Bool {
        didSet {
            UserDefaults.standard.set(mergedCollectionDedupSameSong, forKey: Keys.mergedCollectionDedupSameSong)
        }
    }

    @Published var mergedCollectionSortModeRaw: String {
        didSet {
            UserDefaults.standard.set(mergedCollectionSortModeRaw, forKey: Keys.mergedCollectionSortMode)
        }
    }

    // MARK: - 跨平台聚合漫游

    @Published var aggregateRoamingEnabled: Bool {
        didSet {
            RunLog.setting("跨平台聚合漫游", oldValue, aggregateRoamingEnabled)
            UserDefaults.standard.set(aggregateRoamingEnabled, forKey: Keys.aggregateRoamingEnabled)
        }
    }

    @Published var aggregateRoamingProviders: [String] {
        didSet {
            UserDefaults.standard.set(aggregateRoamingProviders, forKey: Keys.aggregateRoamingProviders)
        }
    }

    @Published var aggregateRoamingModes: [String: String] {
        didSet {
            UserDefaults.standard.set(aggregateRoamingModes, forKey: Keys.aggregateRoamingModes)
        }
    }

    /// Multi-lane selection per platform (`provider.rawValue -> [modeID]`), ported from myMusic.
    @Published var aggregateRoamingSelections: [String: [String]] {
        didSet {
            if let data = try? JSONEncoder().encode(aggregateRoamingSelections) {
                UserDefaults.standard.set(data, forKey: Keys.aggregateRoamingSelections)
            }
        }
    }

    /// Per-lane recommendation frequency (`1 = 普通`, `2 = 较多`, `3 = 更多`), keyed by `AggregateRoamingLane.key`.
    @Published var aggregateRoamingWeights: [String: Int] {
        didSet {
            if let data = try? JSONEncoder().encode(aggregateRoamingWeights) {
                UserDefaults.standard.set(data, forKey: Keys.aggregateRoamingWeights)
            }
        }
    }

    /// Uses local cross-platform taste profile (liked songs + completion + skip feedback) to re-rank roaming feeds.
    @Published var aggregateRoamingTasteBoostEnabled: Bool {
        didSet {
            RunLog.setting("聚合漫游口味画像精准加权", oldValue, aggregateRoamingTasteBoostEnabled)
            UserDefaults.standard.set(aggregateRoamingTasteBoostEnabled, forKey: Keys.aggregateRoamingTasteBoostEnabled)
        }
    }

    /// Home 「专属精选推荐」 compact small-square mode (displayed as a horizontal row).
    @Published var listeningStatsEnabled: Bool {
        didSet {
            RunLog.setting("听歌时长统计", oldValue, listeningStatsEnabled)
            UserDefaults.standard.set(listeningStatsEnabled, forKey: Keys.listeningStatsEnabled)
        }
    }

    @Published var compactFeaturedCards: Bool {
        didSet {
            RunLog.setting("专属精选推荐小方块模式", oldValue, compactFeaturedCards)
            UserDefaults.standard.set(compactFeaturedCards, forKey: Keys.compactFeaturedCards)
        }
    }

    /// User-dragged order of the home featured cards (card ids).
    @Published var featuredCardOrder: [String] {
        didSet {
            UserDefaults.standard.set(featuredCardOrder, forKey: Keys.featuredCardOrder)
        }
    }

    func orderedFeatureSlots(_ slots: [AggregateFeatureSlot]) -> [AggregateFeatureSlot] {
        guard !featuredCardOrder.isEmpty else { return slots }
        let rankMap = Dictionary(uniqueKeysWithValues: featuredCardOrder.enumerated().map { ($0.element, $0.offset) })
        let baseUnordered = featuredCardOrder.count
        let basePlaceholder = featuredCardOrder.count + slots.count + 100
        return slots.enumerated().sorted { lhs, rhs in
            let lr: Int
            if let explicit = rankMap[lhs.element.id] {
                lr = explicit
            } else if lhs.element.feature != nil {
                lr = baseUnordered + lhs.offset
            } else {
                lr = basePlaceholder + lhs.offset
            }
            let rr: Int
            if let explicit = rankMap[rhs.element.id] {
                rr = explicit
            } else if rhs.element.feature != nil {
                rr = baseUnordered + rhs.offset
            } else {
                rr = basePlaceholder + rhs.offset
            }
            if lr != rr { return lr < rr }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }

    func moveFeaturedCard(draggedID: String, toTargetID targetID: String, currentIDs: [String]) {
        guard draggedID != targetID else { return }
        var order = currentIDs
        for existing in featuredCardOrder where !order.contains(existing) {
            order.append(existing)
        }
        guard let fromIdx = order.firstIndex(of: draggedID),
              let toIdx = order.firstIndex(of: targetID) else { return }
        let item = order.remove(at: fromIdx)
        order.insert(item, at: toIdx)
        featuredCardOrder = order
    }

    func resetFeaturedCardOrder() {
        featuredCardOrder = []
    }

    static let mainWindowAmbientBackgroundIntensityRange = 0.5...1.5

    /// Retained for compatibility with existing views and older sync records.
    @Published private(set) var showMainWindowAmbientBackground = false

    /// Multiplier applied to the main interface's artwork tint.
    @Published var mainWindowAmbientBackgroundIntensity: Double {
        didSet {
            UserDefaults.standard.set(
                mainWindowAmbientBackgroundIntensity,
                forKey: Keys.mainWindowAmbientBackgroundIntensity
            )
        }
    }
    @Published var enhancedFeaturesEnabled: Bool {
        didSet {
            RunLog.setting("增强版功能模式", oldValue, enhancedFeaturesEnabled)
            UserDefaults.standard.set(enhancedFeaturesEnabled, forKey: Keys.enhancedFeaturesEnabled)
            AudioStudioManager.shared.broadcast()
            #if os(iOS)
            if #available(iOS 26.0, *) {
                NowPlayingManager.shared.applyLockScreenArtworkPreference()
            }
            #endif
            NowPlayingManager.shared.reassertRemoteCommands()
        }
    }

    @Published var lowPowerMode: Bool {
        didSet {
            UserDefaults.standard.set(lowPowerMode, forKey: Keys.lowPowerMode)
            AudioStudioManager.shared.broadcast()
            #if os(iOS)
            if #available(iOS 26.0, *) {
                NowPlayingManager.shared.applyLockScreenArtworkPreference()
            }
            #endif
            NowPlayingManager.shared.reassertRemoteCommands()
        }
    }

    @Published var highResCoverDisplayEnabled: Bool {
        didSet { UserDefaults.standard.set(highResCoverDisplayEnabled, forKey: Keys.highResCoverDisplayEnabled) }
    }

    @Published var homeSnapshotCacheEnabled: Bool {
        didSet { UserDefaults.standard.set(homeSnapshotCacheEnabled, forKey: Keys.homeSnapshotCacheEnabled) }
    }

    @Published var unifiedPlaybackControlsEnabled: Bool {
        didSet {
            RunLog.setting("新版快捷歌单与统一播放模式按钮", oldValue, unifiedPlaybackControlsEnabled)
            UserDefaults.standard.set(unifiedPlaybackControlsEnabled, forKey: Keys.unifiedPlaybackControlsEnabled)
        }
    }

    @Published var lockScreenLiveActivityControlsEnabled: Bool {
        didSet {
            RunLog.setting("锁屏额外底部实时活动卡片", oldValue, lockScreenLiveActivityControlsEnabled)
            UserDefaults.standard.set(lockScreenLiveActivityControlsEnabled, forKey: Keys.lockScreenLiveActivityControlsEnabled)
        }
    }

    @Published var lockScreenLeftActionStyle: LockScreenLeftActionStyle {
        didSet {
            RunLog.setting("锁屏透明播控栏左侧按钮", oldValue.rawValue, lockScreenLeftActionStyle.rawValue)
            UserDefaults.standard.set(lockScreenLeftActionStyle.rawValue, forKey: Keys.lockScreenLeftActionStyle)
            NowPlayingManager.shared.reassertRemoteCommands()
        }
    }

    /// Re-reads preferences from defaults after a local backup import without
    /// requiring a relaunch. Only reloads values that other subsystems read live.
    func reloadFromDefaults(_ defaults: UserDefaults = .standard) {
        if let v = defaults.string(forKey: Keys.wifiQuality).flatMap(PlaybackQualityLevel.init) {
            wifiPlaybackQuality = v
        }
        if let v = defaults.string(forKey: Keys.cellularQuality).flatMap(PlaybackQualityLevel.init) {
            cellularPlaybackQuality = v
        }
        if let v = defaults.object(forKey: Keys.preferSpatialAudio) as? Bool { preferSpatialAudio = v }
        if let v = defaults.object(forKey: Keys.unifiedPlaybackControlsEnabled) as? Bool { unifiedPlaybackControlsEnabled = v }
        if let v = defaults.object(forKey: Keys.lockScreenLiveActivityControlsEnabled) as? Bool { lockScreenLiveActivityControlsEnabled = v }
        if let v = defaults.string(forKey: Keys.lockScreenLeftActionStyle).flatMap(LockScreenLeftActionStyle.init) { lockScreenLeftActionStyle = v }
        if let v = defaults.string(forKey: Keys.sourceMode).flatMap(PlaybackSourceMode.init) { playbackSourceMode = v }
        if let v = defaults.string(forKey: Keys.appearance).flatMap(AppAppearance.init) { appearance = v }
        if let v = defaults.object(forKey: Keys.annotation) as? String.self, let parsed = LyricsAnnotation(rawValue: v) { lyricsAnnotation = parsed }
        if let v = defaults.object(forKey: Keys.enhancedFeaturesEnabled) as? Bool { enhancedFeaturesEnabled = v }
        if let v = defaults.object(forKey: Keys.mvFeatureEnabled) as? Bool { mvFeatureEnabled = v }
        if let v = defaults.object(forKey: Keys.autoPlayOnLaunchEnabled) as? Bool { autoPlayOnLaunchEnabled = v }
        if let v = defaults.object(forKey: Keys.automix) as? Bool { automixEnabled = v }
        if let v = defaults.object(forKey: Keys.mainWindowAmbientBackground) as? Bool { showMainWindowAmbientBackground = v }
        if let v = defaults.object(forKey: Keys.mainWindowAmbientBackgroundIntensity) as? Double {
            mainWindowAmbientBackgroundIntensity = v
        }
        if let v = defaults.object(forKey: Keys.mergedCollectionEnabled) as? Bool { mergedCollectionEnabled = v }
        if let v = defaults.object(forKey: Keys.aggregateRoamingEnabled) as? Bool { aggregateRoamingEnabled = v }
        if let v = defaults.object(forKey: Keys.lowPowerMode) as? Bool { lowPowerMode = v }
        if let v = defaults.object(forKey: Keys.homeSnapshotCacheEnabled) as? Bool { homeSnapshotCacheEnabled = v }
        if let v = defaults.object(forKey: PlaybackEnhancements.networkQuality) as? Bool { splitPlaybackQuality = v }
    }

    private init() {
        let defaults = UserDefaults.standard
        let storedQuality = defaults.string(forKey: Keys.quality).flatMap(AudioQuality.init) ?? .exhigh
        let storedHighest = defaults.bool(forKey: Keys.highestQuality)
        audioQuality = storedQuality
        alwaysHighestAudioQuality = storedHighest
        // Both networks start from the single preference older versions kept.
        let legacyLevel = PlaybackQualityLevel(quality: storedQuality, alwaysHighest: storedHighest)
        let wifiLevel = defaults.string(forKey: Keys.wifiQuality).flatMap(PlaybackQualityLevel.init) ?? legacyLevel
        wifiPlaybackQuality = wifiLevel
        cellularPlaybackQuality = defaults.string(forKey: Keys.cellularQuality).flatMap(PlaybackQualityLevel.init) ?? legacyLevel
        // The stored tier is whichever network was last active; start from the
        // Wi-Fi slider until the network monitor reports.
        if let quality = wifiLevel.quality {
            audioQuality = quality
            alwaysHighestAudioQuality = false
        } else {
            alwaysHighestAudioQuality = true
        }
        preferSpatialAudio = defaults.bool(forKey: Keys.preferSpatialAudio)
        playbackSourceMode = defaults.string(forKey: Keys.sourceMode).flatMap(PlaybackSourceMode.init) ?? .auto
        preferOriginPlatformSource = defaults.object(forKey: Keys.preferOriginPlatformSource) as? Bool ?? false
        defaults.removeObject(forKey: Keys.autoPreferSource)
        downloadQuality = defaults.string(forKey: Keys.downloadQuality).flatMap(DownloadQuality.init) ?? .followPlayback
        autoScanLocalMusic = defaults.bool(forKey: Keys.autoScanLocalMusic)
        enableAudioCache = defaults.object(forKey: Keys.enableAudioCache) as? Bool ?? true
        let storedWifiPrefetch = defaults.object(forKey: Keys.wifiPrefetchCount) as? Int ?? 3
        wifiPrefetchCount = Self.prefetchCountChoices.contains(storedWifiPrefetch) ? storedWifiPrefetch : 3
        let storedCellularPrefetch = defaults.object(forKey: Keys.cellularPrefetchCount) as? Int ?? 0
        cellularPrefetchCount = Self.prefetchCountChoices.contains(storedCellularPrefetch) ? storedCellularPrefetch : 0
        // A size somebody chose stays chosen; the untouched default becomes automatic.
        audioCacheAutomatic = defaults.object(forKey: Keys.audioCacheAutomatic) as? Bool
            ?? (defaults.object(forKey: Keys.audioCacheSizeMB) as? Int).map { $0 == AudioCache.defaultMaximumSizeMB } ?? true
        let storedAudioCacheSizeMB = defaults.object(forKey: Keys.audioCacheSizeMB) as? Int
            ?? AudioCache.defaultMaximumSizeMB
        let normalizedAudioCacheSizeMB = Self.normalizedAudioCacheSizeMB(storedAudioCacheSizeMB)
        audioCacheSizeMB = normalizedAudioCacheSizeMB
        defaults.set(normalizedAudioCacheSizeMB, forKey: Keys.audioCacheSizeMB)
        appearance = defaults.string(forKey: Keys.appearance).flatMap(AppAppearance.init) ?? .auto
        defaults.removeObject(forKey: "settings.nowPlayingMode")
        showLyricsTranslation = defaults.object(forKey: Keys.showTranslation) as? Bool ?? true
        // Carry over the old on/off romaji toggle for anyone who had it on.
        let storedAnnotation = defaults.string(forKey: Keys.annotation).flatMap(LyricsAnnotation.init)
            ?? (defaults.bool(forKey: Keys.showRomaji) ? .romaji : .off)
        // Furigana no longer has a settings entry; keep only the romaji toggle.
        let annotation = storedAnnotation == .furigana ? LyricsAnnotation.off : storedAnnotation
        lyricsAnnotation = annotation
        defaults.set(annotation.rawValue, forKey: Keys.annotation)
        defaults.set(true, forKey: Keys.verbatimLyrics)
        Keys.legacySourceKeys.forEach(defaults.removeObject(forKey:))
        autoCheckUpdates = defaults.object(forKey: Keys.autoCheckUpdates) as? Bool ?? true
        showDesktopLyrics = defaults.object(forKey: Keys.desktopLyrics) as? Bool ?? false
        let storedAutoMix = defaults.object(forKey: Keys.automix) as? Bool ?? false
        automixEnabled = storedAutoMix
        Keys.legacyAutoMixKeys.forEach(defaults.removeObject(forKey:))
        #if os(iOS)
        keepNowPlayingAwake = defaults.bool(forKey: Keys.keepNowPlayingAwake)
        if !defaults.bool(forKey: Keys.mixWithOtherAppsMigratedV2) {
            defaults.set(true, forKey: Keys.mixWithOtherAppsMigratedV2)
            defaults.set(true, forKey: Keys.mixWithOtherApps)
            mixWithOtherApps = true
        } else {
            mixWithOtherApps = defaults.object(forKey: Keys.mixWithOtherApps) as? Bool ?? true
        }
        showLockScreenLyrics = defaults.object(forKey: Keys.showLockScreenLyrics) as? Bool ?? true
        lockScreenFullScreenArtworkEnabled = defaults.object(forKey: Keys.lockScreenFullScreenArtworkEnabled) as? Bool ?? true
        lockScreenFaceFramingEnabled = defaults.object(forKey: Keys.lockScreenFaceFramingEnabled) as? Bool ?? true
        motionCoverEnabled = defaults.bool(forKey: Keys.motionCover)
        motionCoverDataSaverEnabled = defaults.bool(forKey: Keys.motionCoverDataSaver)
        shakeToRotate = defaults.bool(forKey: Keys.shakeToRotate)
        #endif
        preferHighestQualityOverSpeed = defaults.object(forKey: Keys.preferHighestQualityOverSpeed) as? Bool ?? true
        unifiedPlaybackControlsEnabled = defaults.object(forKey: Keys.unifiedPlaybackControlsEnabled) as? Bool ?? true
        lockScreenLiveActivityControlsEnabled = defaults.object(forKey: Keys.lockScreenLiveActivityControlsEnabled) as? Bool ?? false
        lockScreenLeftActionStyle = defaults.string(forKey: Keys.lockScreenLeftActionStyle)
            .flatMap(LockScreenLeftActionStyle.init) ?? .likeAndModeMenu
        mvFeatureEnabled = defaults.object(forKey: Keys.mvFeatureEnabled) as? Bool ?? false
        mvAsDynamicBackgroundEnabled = defaults.object(forKey: Keys.mvAsDynamicBackgroundEnabled) as? Bool ?? false
        mvPreferredQuality = defaults.string(forKey: Keys.mvPreferredQuality).flatMap(MVPreferredQuality.init) ?? .p1080
        mvPresentationStyle = defaults.string(forKey: Keys.mvPresentationStyle).flatMap(MVPresentationStyle.init) ?? .embedded
        mvAudioSourceMode = defaults.string(forKey: Keys.mvAudioSourceMode).flatMap(MVAudioSourceMode.init) ?? .followTrackAudio
        mvSyncWithLyricsAndProgress = defaults.object(forKey: Keys.mvSyncWithLyricsAndProgress) as? Bool ?? true
        mvAutoFollowNextTrack = defaults.object(forKey: Keys.mvAutoFollowNextTrack) as? Bool ?? false
        autoPlayOnLaunchEnabled = defaults.object(forKey: Keys.autoPlayOnLaunchEnabled) as? Bool ?? false
        enhancedFeaturesEnabled = defaults.object(forKey: Keys.enhancedFeaturesEnabled) as? Bool ?? true
        lowPowerMode = defaults.object(forKey: Keys.lowPowerMode) as? Bool ?? false
        highResCoverDisplayEnabled = defaults.object(forKey: Keys.highResCoverDisplayEnabled) as? Bool ?? true
        homeSnapshotCacheEnabled = defaults.object(forKey: Keys.homeSnapshotCacheEnabled) as? Bool ?? true
        desktopLyricsCentered = defaults.object(forKey: Keys.desktopLyricsCentered) as? Bool ?? false
        desktopLyricsLocked = defaults.object(forKey: Keys.desktopLyricsLocked) as? Bool ?? false
        #if os(macOS)
        customDownloadDirectoryPath = defaults.string(forKey: Keys.customDownloadDirectory)
        #endif
        wideCoverFlowEnabled = defaults.object(forKey: Keys.wideCoverFlowEnabled) as? Bool ?? true
        defaults.set(false, forKey: Keys.mainWindowAmbientBackground)
        let storedAmbientBackgroundIntensity = defaults.object(
            forKey: Keys.mainWindowAmbientBackgroundIntensity
        ) as? Double ?? 1
        mainWindowAmbientBackgroundIntensity = min(
            max(storedAmbientBackgroundIntensity, Self.mainWindowAmbientBackgroundIntensityRange.lowerBound),
            Self.mainWindowAmbientBackgroundIntensityRange.upperBound
        )
        if let rawActionItems = defaults.stringArray(forKey: Keys.playerActionBarItems) {
            var decoded = PlayerActionBarItem.decoded(from: rawActionItems)
            if !defaults.bool(forKey: Keys.mvActionBarMigratedV1) {
                if !decoded.contains(.mv) { decoded.append(.mv) }
                defaults.set(true, forKey: Keys.mvActionBarMigratedV1)
                defaults.set(decoded.map(\.rawValue), forKey: Keys.playerActionBarItems)
            }
            playerActionBarItems = decoded
        } else {
            defaults.set(true, forKey: Keys.mvActionBarMigratedV1)
            playerActionBarItems = PlayerActionBarItem.defaultItems
        }
        aggregateRoamingEnabled = defaults.object(forKey: Keys.aggregateRoamingEnabled) as? Bool ?? true
        aggregateRoamingProviders = defaults.stringArray(forKey: Keys.aggregateRoamingProviders) ?? []
        aggregateRoamingModes = (defaults.dictionary(forKey: Keys.aggregateRoamingModes) as? [String: String]) ?? [:]
        if let selData = defaults.data(forKey: Keys.aggregateRoamingSelections),
           let decoded = try? JSONDecoder().decode([String: [String]].self, from: selData) {
            aggregateRoamingSelections = decoded
        } else {
            aggregateRoamingSelections = [:]
        }
        if let wtData = defaults.data(forKey: Keys.aggregateRoamingWeights),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: wtData) {
            aggregateRoamingWeights = decoded
        } else {
            aggregateRoamingWeights = [:]
        }
        aggregateRoamingTasteBoostEnabled = defaults.object(forKey: Keys.aggregateRoamingTasteBoostEnabled) as? Bool ?? true
        listeningStatsEnabled = defaults.object(forKey: Keys.listeningStatsEnabled) as? Bool ?? true
        compactFeaturedCards = defaults.object(forKey: Keys.compactFeaturedCards) as? Bool ?? false
        featuredCardOrder = defaults.stringArray(forKey: Keys.featuredCardOrder) ?? []
        mergedCollectionEnabled = defaults.object(forKey: Keys.mergedCollectionEnabled) as? Bool ?? true
        mergedCollectionIncludeAllLiked = defaults.object(forKey: Keys.mergedCollectionIncludeAllLiked) as? Bool ?? true
        mergedCollectionDedupSameSong = defaults.object(forKey: Keys.mergedCollectionDedupSameSong) as? Bool ?? true
        mergedCollectionSortModeRaw = defaults.string(forKey: Keys.mergedCollectionSortMode) ?? "interleaved"
    }
}

/// Customizable items available for the Now Playing bottom action/utility bar.
/// Users can add, remove, and reorder any combination in Settings.
enum PlayerActionBarItem: String, CaseIterable, Identifiable, Codable, Sendable {
    case comments
    case queue
    case lyrics
    case audioStudio
    case playbackSpeed
    case abLoop
    case addToPlaylist
    case mv

    var id: String { rawValue }

    /// Default toolbar: the original buttons plus the Studio EQ entry and MV.
    static let defaultItems: [PlayerActionBarItem] = [
        .comments, .queue, .lyrics, .audioStudio, .mv,
    ]

    var title: String {
        switch self {
        case .comments: return "歌曲评论"
        case .queue: return "待播清单 / 队列"
        case .lyrics: return "经典歌词"
        case .audioStudio: return "专业音效 / EQ"
        case .playbackSpeed: return "倍速调节"
        case .abLoop: return "A-B 片段循环"
        case .addToPlaylist: return "收藏到歌单"
        case .mv: return "播放 MV"
        }
    }

    var subtitle: String {
        switch self {
        case .comments: return "查看当前歌曲热门评论"
        case .queue: return "查看待播队列、定位歌曲与播放历史"
        case .lyrics: return "在专辑封面与滚动歌词之间快速切换"
        case .audioStudio: return "一键打开 38 套音效预设、10 段 EQ 与专业调节"
        case .playbackSpeed: return "快捷切换 0.75x – 1.5x 变速不变调"
        case .abLoop: return "点选 A/B 两点自动复读练唱或扒谱"
        case .addToPlaylist: return "快速将当前歌曲收入个人歌单"
        case .mv: return "点按直接开启全屏 MV，长按一键切换模式与原声音轨"
        }
    }

    var systemImage: String {
        switch self {
        case .comments: return "text.bubble"
        case .queue: return "list.bullet"
        case .lyrics: return "quote.bubble"
        case .audioStudio: return "slider.horizontal.3"
        case .playbackSpeed: return "gauge.with.dots.needle.67percent"
        case .abLoop: return "repeat.1.circle"
        case .addToPlaylist: return "text.badge.plus"
        case .mv: return "play.tv"
        }
    }

    /// Deduplicates while preserving order; falls back to defaults if empty so the user is never stranded.
    static func normalized(_ items: [PlayerActionBarItem]) -> [PlayerActionBarItem] {
        var seen: Set<PlayerActionBarItem> = []
        var result: [PlayerActionBarItem] = []
        for item in items where seen.insert(item).inserted {
            result.append(item)
        }
        return result.isEmpty ? defaultItems : result
    }

    static func decoded(from rawValues: [String]) -> [PlayerActionBarItem] {
        let parsed = rawValues.compactMap(PlayerActionBarItem.init(rawValue:))
        return normalized(parsed)
    }
}

/// Pure policy governing smart audio coexistence with third-party apps (Douyin, Bilibili,
/// WeChat voice, Safari videos, games) while preserving Lock Screen, Control Center, and
/// Dynamic Island playback controls.
enum AudioInterruptionRecoveryPolicy {
    static let maxImplicitAutoResumeSeconds: TimeInterval = 180
    static let requiredSilentWatcherTicks: Int = 2

    static func shouldReclaimNowPlaying(
        smartCoexistence: Bool,
        hasCurrentTrack: Bool,
        otherAudioPlaying: Bool,
        isAudioSessionInterrupted: Bool = false,
        isAppActive: Bool = true,
        hasVoiceMicRoute: Bool = false
    ) -> Bool {
        guard smartCoexistence,
              hasCurrentTrack,
              isAppActive,
              !otherAudioPlaying,
              !isAudioSessionInterrupted,
              !hasVoiceMicRoute else { return false }
        return true
    }

    static func shouldAutoResume(
        smartCoexistence: Bool,
        wasPlayingBeforeInterruption: Bool,
        hasShouldResumeOption: Bool,
        interruptionDuration: TimeInterval,
        otherAudioPlaying: Bool
    ) -> Bool {
        guard wasPlayingBeforeInterruption, !otherAudioPlaying else { return false }
        if hasShouldResumeOption { return true }
        guard smartCoexistence else { return false }
        return interruptionDuration >= 0 && interruptionDuration <= maxImplicitAutoResumeSeconds
    }

    static func shouldTriggerWatcherRecovery(
        consecutiveSilentTicks: Int,
        otherAudioPlaying: Bool,
        smartCoexistence: Bool,
        sawOtherAudioActive: Bool = true,
        isAudioSessionInterrupted: Bool = false
    ) -> Bool {
        guard smartCoexistence, sawOtherAudioActive, !otherAudioPlaying, !isAudioSessionInterrupted else {
            return false
        }
        return consecutiveSilentTicks >= requiredSilentWatcherTicks
    }
}

/// Pure policy preventing Coda from ever stealing or blocking iOS microphone sessions
/// (WeChat/QQ voice messages, voice-to-text input, system keyboard dictation, phone calls, Siri)
/// whether music is paused, idle, or playing in the background.
enum AudioSessionActivationPolicy {
    enum RouteChangeKind: Equatable {
        case newDeviceAvailable
        case oldDeviceUnavailable
        case categoryChange
        case override
        case other
    }

    /// Reacting to `.categoryChange` or `.override` by calling `setCategory(.playback)` + `setActive(true)`
    /// immediately hijacks WeChat/QQ/dictation `.playAndRecord` microphone sessions even when Coda is paused.
    static func shouldReactivateOnRouteChange(
        kind: RouteChangeKind,
        isPlaying: Bool,
        isInterrupted: Bool,
        hasVoiceMicRoute: Bool
    ) -> Bool {
        guard kind == .newDeviceAvailable else { return false }
        return isPlaying && !isInterrupted && !hasVoiceMicRoute
    }

    /// Deactivate the iOS audio session cleanly when entering background while not playing
    /// (unless temporarily paused by headphone ear-detection waiting for automatic ear-in resume).
    static func shouldDeactivateOnBackground(
        isPlaying: Bool,
        hasPendingHeadphoneAutoResume: Bool
    ) -> Bool {
        !isPlaying && !hasPendingHeadphoneAutoResume
    }

    /// Automatic refreshes may only re-activate `AVAudioSession` while actively playing and uninterrupted.
    static func shouldActivateOnCarRefresh(
        userInitiated: Bool,
        isPlaying: Bool,
        isInterrupted: Bool,
        isAppActive: Bool,
        hasVoiceMicRoute: Bool
    ) -> Bool {
        guard !isInterrupted, !hasVoiceMicRoute else { return false }
        if userInitiated {
            return isAppActive
        }
        return isPlaying
    }

    /// Guard interruption-end resumption against active secondary-audio silence hints or active voice-mic routes.
    static func shouldResumeAfterInterruptionEnd(
        smartCoexistence: Bool,
        wasPlayingBeforeInterruption: Bool,
        hasShouldResumeOption: Bool,
        interruptionDuration: TimeInterval,
        otherAudioPlaying: Bool,
        secondaryAudioShouldBeSilenced: Bool,
        hasVoiceMicRoute: Bool
    ) -> Bool {
        guard !secondaryAudioShouldBeSilenced, !hasVoiceMicRoute else { return false }
        return AudioInterruptionRecoveryPolicy.shouldAutoResume(
            smartCoexistence: smartCoexistence,
            wasPlayingBeforeInterruption: wasPlayingBeforeInterruption,
            hasShouldResumeOption: hasShouldResumeOption,
            interruptionDuration: interruptionDuration,
            otherAudioPlaying: otherAudioPlaying
        )
    }
}
