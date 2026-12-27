import SwiftUI

/// A second-level settings page. Pushed as `Destination.settings(_:)` on every
/// platform: the main column's stack on Mac and iPad, the sheet's own on iPhone.
enum SettingsPage: Hashable {
    /// Theme and device behavior on iOS; theme and desktop lyrics on Mac.
    case general
    #if os(macOS)
    case shortcuts
    #endif
    case audioAndCache
    case autoMix
    case mergedRoaming
    case playerActionBar
    case labs
    case customSources
    case plugins
    case storage
    case sync
    case runLog
    case about
    case licenses
}

/// The settings root: account management in place, everything else one level down.
struct SettingsView: View {
    @StateObject private var accountsPresentation = MusicAccountsPresentation()
    @ObservedObject private var settings = SettingsManager.shared
    @State private var showsStudioSheet = false
    #if os(iOS)
    /// Edit mode for the Form, read by the account cards.
    @State private var editMode: EditMode = .inactive
    #endif

    var body: some View {
        // The login sheet hangs off this plain container, not the Form: a sheet on
        // the Form is rebuilt when iOS snapshots the app on the way to the
        // background, which reset a QR login the user was scanning elsewhere.
        VStack(spacing: 0) {
            settingsForm
                .accessibilityIdentifier("settingsForm")
        }
        .modifier(MusicAccountsPresenter(presentation: accountsPresentation))
        .sheet(isPresented: $showsStudioSheet) {
            AudioStudioSheet(initialTab: .effects)
                .environmentObject(PlayerService.shared)
        }
    }

    private var settingsForm: some View {
        SettingsPageForm {
            MusicAccountsSection(presentation: accountsPresentation)

            Section {
                #if os(macOS)
                SettingsPageLink(page: .general, title: "外观", systemImage: "paintbrush")
                SettingsPageLink(page: .shortcuts, title: "快捷键", systemImage: "keyboard")
                #else
                SettingsPageLink(page: .general, title: "通用", systemImage: "gearshape")
                #endif
                SettingsPageLink(page: .audioAndCache, title: "音质与缓存", systemImage: "hifispeaker") {
                    Text(settings.usesCellularQuality ? settings.cellularPlaybackQuality.title : settings.wifiPlaybackQuality.title)
                }
                AutoMixSettingsLink()
                SettingsPageLink(page: .labs, title: "实验性功能", systemImage: "flask")
            }

            Section {
                StudioSettingsLink(showsStudioSheet: $showsStudioSheet)
                MergedRoamingSettingsLink()
                PlayerActionBarSettingsLink()
            }

            Section {
                SettingsPageLink(page: .customSources, title: "自定义源管理", systemImage: "waveform.badge.plus")
                PluginsSettingsLink()
            }

            Section {
                SettingsPageLink(page: .storage, title: "存储空间", systemImage: "internaldrive")
                SyncSettingsLink()
            }

            Section {
                SettingsPageLink(page: .runLog, title: "运行日志", systemImage: "list.bullet.rectangle")
                SettingsPageLink(page: .about, title: "关于", systemImage: "info.circle")
            }
        }
        #if os(iOS)
        .environment(\.editMode, $editMode)
        #endif
        // Leaving settings ends any reordering.
        .onDisappear { SettingsReordering.shared.target = nil }
    }
}

/// The page behind `Destination.settings(_:)`.
struct SettingsPageView: View {
    let page: SettingsPage

    var body: some View {
        switch page {
        case .general: GeneralSettingsPage()
        #if os(macOS)
        case .shortcuts: ShortcutSettingsView()
        #endif
        case .audioAndCache: AudioAndCacheSettingsPage()
        case .autoMix: AutoMixSettingsPage()
        case .mergedRoaming: MergedRoamingSettingsPage()
        case .playerActionBar: PlayerActionBarSettingsPage()
        case .labs: LabsSettingsPage()
        case .customSources: CustomSourcesSettingsPage()
        case .plugins: PluginsView()
        case .storage: StorageSettingsPage()
        case .sync: SyncSettingsPage()
        case .runLog: RunLogView()
        case .about: AboutSettingsPage()
        case .licenses: OpenSourceLicensesView()
        }
    }
}

// MARK: - Root rows

/// A root row that opens a settings page, with an optional state on the trailing side.
struct SettingsPageLink<Status: View>: View {
    let page: SettingsPage
    let title: LocalizedStringKey
    let systemImage: String
    @ViewBuilder var status: Status

    var body: some View {
        NavigationLink(value: Destination.settings(page)) {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer()
                status.foregroundStyle(.secondary)
            }
        }
        .pageFormNavigationRow()
    }
}

extension SettingsPageLink where Status == EmptyView {
    init(page: SettingsPage, title: LocalizedStringKey, systemImage: String) {
        self.init(page: page, title: title, systemImage: systemImage) { EmptyView() }
    }
}

private struct AutoMixSettingsLink: View {
    @EnvironmentObject private var settings: SettingsManager

    var body: some View {
        SettingsPageLink(page: .autoMix, title: "歌曲过渡", systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
            Text(settings.automixEnabled ? "AutoMix" : "已关闭")
        }
    }
}

private struct StudioSettingsLink: View {
    @Binding var showsStudioSheet: Bool

    var body: some View {
        Button {
            showsStudioSheet = true
        } label: {
            HStack {
                Label("音效均衡器与专业调节", systemImage: "slider.horizontal.3")
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pageFormNavigationRow()
    }
}

private struct PlayerActionBarSettingsLink: View {
    @EnvironmentObject private var settings: SettingsManager

    var body: some View {
        SettingsPageLink(page: .playerActionBar, title: "播放页功能栏自定义", systemImage: "square.grid.2x2") {
            Text("已选 \(settings.playerActionBarItems.count) 项")
        }
    }
}

private struct MergedRoamingSettingsLink: View {
    @ObservedObject private var settings = SettingsManager.shared
    @ObservedObject private var store = MergedCollectionStore.shared
    @ObservedObject private var roaming = AggregateRoamingService.shared

    var body: some View {
        SettingsPageLink(page: .mergedRoaming, title: "融合与聚合漫游", systemImage: "music.note.list") {
            Text(summary)
        }
    }

    private var summary: String {
        if store.isSyncing { return "正在同步…" }
        if settings.mergedCollectionEnabled && !store.tracks.isEmpty {
            return "融合 \(store.tracks.count) 首"
        }
        if roaming.isActiveSession { return "漫游中" }
        return "已配置"
    }
}

/// Flags a sync problem, or plugins waiting for approval, that only the page itself can resolve.
private struct SyncSettingsLink: View {
    @ObservedObject private var sync = SyncService.shared
    @ObservedObject private var plugins = PluginManager.shared

    var body: some View {
        SettingsPageLink(page: .sync, title: "iCloud 同步", systemImage: "icloud") {
            if sync.errorMessage != nil || (sync.connected && !plugins.pluginsAwaitingApproval.isEmpty) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityLabel("需要处理")
            }
            Text(sync.enabled ? "已开启" : "已关闭")
        }
    }
}

// MARK: - Pages

/// The grouped form shared by the settings root and its pages.
private struct SettingsPageForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form {
            Group { content }
                .pageFormRows()
        }
        .pageFormStyle()
        .nativeTabBarScrolling()
    }
}

/// Names a page above its first section on Mac, where the window hides the
/// navigation title; iOS already shows it in the navigation bar.
struct SettingsPageHeader: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        #if os(macOS)
        Text(title)
        #endif
    }
}

private extension View {
    func settingsPageTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
    }
}

private struct GeneralSettingsPage: View {
    @EnvironmentObject private var settings: SettingsManager

    var body: some View {
        #if os(macOS)
        SettingsPageForm {
            Section("外观") {
                themePicker
            }
            Section {
                Toggle("桌面歌词", isOn: $settings.showDesktopLyrics)
                if settings.showDesktopLyrics {
                    Toggle("桌面歌词水平居中", isOn: $settings.desktopLyricsCentered)
                    Toggle("锁定桌面歌词", isOn: $settings.desktopLyricsLocked)
                }
                Toggle("专属精选推荐小方块模式", isOn: $settings.compactFeaturedCards)
                if !settings.featuredCardOrder.isEmpty {
                    Button("恢复专属精选推荐默认排序") {
                        settings.resetFeaturedCardOrder()
                        ToastCenter.shared.show("已恢复专属精选推荐默认排序")
                    }
                }
            } footer: {
                Text("在屏幕上悬浮显示当前歌词，可拖动调整位置；锁定后鼠标将直接穿透，可在菜单栏、播放栏右键或此处解锁")
            }
        }
        .settingsPageTitle("外观")
        #else
        SettingsPageForm {
            Section { themePicker }
            Section {
                toggle("播放页常亮", detail: "停留在播放页时屏幕不会自动锁定", isOn: $settings.keepNowPlayingAwake)
                toggle("锁屏歌词", detail: "在锁屏、控制中心与车载歌名位置实时显示当前歌词", isOn: $settings.showLockScreenLyrics)
                toggle("锁屏全屏封面（Heartbeat 同款 · 3:4 人脸构图）", detail: "iOS 26+ 锁屏界面铺满全屏专辑封面；自动按 3:4 人脸/主体智能构图生成高清全屏锁屏封面并预热下一首", isOn: $settings.lockScreenFullScreenArtworkEnabled)
                if settings.lockScreenFullScreenArtworkEnabled {
                    toggle("Vision 人脸/主体智能构图", detail: "自动识别专辑封面中的人物面部或视觉主体，避免锁屏竖版裁剪切到人脸", isOn: $settings.lockScreenFaceFramingEnabled)
                }
                toggle("允许与其他应用智能切换播放", detail: "兼容锁屏与灵动岛；发微信/QQ 语音时绝不抢占麦克风，发完语音自动无缝恢复音乐", isOn: $settings.mixWithOtherApps)
                toggle("专属精选推荐小方块模式", detail: "将首页专属精选推荐卡片改为紧凑小方块横向滑动展示，支持长按拖动排序", isOn: $settings.compactFeaturedCards)
                if !settings.featuredCardOrder.isEmpty {
                    Button("恢复专属精选推荐默认排序") {
                        settings.resetFeaturedCardOrder()
                        ToastCenter.shared.show("已恢复专属精选推荐默认排序")
                    }
                }
                if UIDevice.current.userInterfaceIdiom == .phone {
                    toggle("摇一摇切换横竖屏", detail: "开启系统竖排方向锁定时也可切换", isOn: $settings.shakeToRotate)
                }
            }
            Section {
                let diagnostics = SiriCapabilityDiagnostics.shared
                HStack {
                    Text("控制中心媒体建议")
                    Spacer()
                    HStack(spacing: 6) {
                        Circle()
                            .fill(diagnostics.status == .ready ? Color.green : Color.orange)
                            .frame(width: 8, height: 8)
                        Text(diagnostics.statusLabel)
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text(SiriCapabilityDiagnostics.shared.detailMessage)
            }
        }
        .settingsPageTitle("通用")
        #endif
    }

    private var themePicker: some View {
        Picker("主题", selection: $settings.appearance) {
            ForEach(AppAppearance.allCases) { appearance in
                Text(appearance.displayName).tag(appearance)
            }
        }
    }

    #if os(iOS)
    private func toggle(_ title: LocalizedStringKey, detail: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                Text(title)
                Text(detail)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityLabel(title)
        .accessibilityHint(detail)
    }
    #endif
}

private struct AudioAndCacheSettingsPage: View {
    @ObservedObject private var settings = SettingsManager.shared

    var body: some View {
        SettingsPageForm {
            SettingsPageHeader("音质与缓存")

            PlaybackSourceModeSection()

            Section {
                #if os(macOS)
                Picker("默认播放音质", selection: $settings.wifiPlaybackQuality) {
                    ForEach(PlaybackQualityLevel.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }
                #else
                Picker("Wi-Fi 播放音质", selection: $settings.wifiPlaybackQuality) {
                    ForEach(PlaybackQualityLevel.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }
                Picker("移动网络播放音质", selection: $settings.cellularPlaybackQuality) {
                    ForEach(PlaybackQualityLevel.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }
                #endif
                Toggle(isOn: $settings.preferSpatialAudio) {
                    Label("优先全景声", systemImage: "headphones")
                }
                .accessibilityIdentifier("preferSpatialAudio")
            } header: {
                Text("播放音质")
            } footer: {
                #if os(macOS)
                Text("音源达不到期望音质时，自动选用可播放的最高音质。")
                #else
                Text("按当前网络环境自动选择期望音质；音源达不到期望音质时，自动选用可播放的最高音质。")
                #endif
            }

            Section {
                #if os(macOS)
                Picker("默认预缓存", selection: $settings.wifiPrefetchCount) {
                    ForEach(SettingsManager.prefetchCountChoices, id: \.self) { count in
                        Text(count == 0 ? "关闭" : "\(count) 首").tag(count)
                    }
                }
                .disabled(!settings.enableAudioCache)
                #else
                Picker("Wi-Fi 预缓存", selection: $settings.wifiPrefetchCount) {
                    ForEach(SettingsManager.prefetchCountChoices, id: \.self) { count in
                        Text(count == 0 ? "关闭" : "\(count) 首").tag(count)
                    }
                }
                .disabled(!settings.enableAudioCache)
                Picker("移动网络预缓存", selection: $settings.cellularPrefetchCount) {
                    ForEach(SettingsManager.prefetchCountChoices, id: \.self) { count in
                        Text(count == 0 ? "关闭" : "\(count) 首").tag(count)
                    }
                }
                .disabled(!settings.enableAudioCache)
                #endif
            } header: {
                Text("自动预缓存")
            } footer: {
                #if os(macOS)
                Text("播放时按队列顺序提前缓存接下来的歌曲；关闭音频缓存时不触发。")
                #else
                Text("播放时按队列顺序提前缓存接下来的歌曲；关闭音频缓存或低电量模式下不触发。")
                #endif
            }
        }
        .navigationTitle("音质与缓存")
    }
}

private struct AutoMixSettingsPage: View {
    var body: some View {
        SettingsPageForm { AutoMixSettingsSection() }
            .settingsPageTitle("歌曲过渡")
    }
}

private struct MergedRoamingSettingsPage: View {
    @EnvironmentObject private var settings: SettingsManager
    @EnvironmentObject private var player: PlayerService
    @ObservedObject private var roaming = AggregateRoamingService.shared
    @State private var showRoamingConfig = false

    var body: some View {
        SettingsPageForm {
            Section {
                Toggle(isOn: $settings.aggregateRoamingEnabled) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("启用跨平台聚合漫游电台")
                        Text("把已启用平台的私人 FM、日推与猜你喜欢自动去重混合，在首页一键开启跨平台无限随机漫游")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(Theme.accent)

                if settings.aggregateRoamingEnabled {
                    Button {
                        showRoamingConfig = true
                    } label: {
                        HStack {
                            Label("配置漫游平台与模式", systemImage: "dot.radiowaves.left.and.right")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(roaming.activeSourcesSummary)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("跨平台聚合漫游")
            }

            MergedCollectionSettingsSections()
        }
        .sheet(isPresented: $showRoamingConfig) {
            AggregateRoamingConfigSheet().environmentObject(player)
        }
        .settingsPageTitle("融合与聚合漫游")
    }
}

private struct CustomSourcesSettingsPage: View {
    @ObservedObject private var settings = SettingsManager.shared
    @StateObject private var presentation = CustomSourcesPresentation()
    @StateObject private var fileImporter = FilePicker()

    var body: some View {
        // Alerts hang off the container, not the Form, so they survive List updates.
        VStack(spacing: 0) {
            SettingsPageForm {
                Section {
                    Toggle(isOn: $settings.preferOriginPlatformSource) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("优先使用歌曲所属原平台音源")
                            Text("开启后先请求歌曲原属平台的官方高清流，满足期望音质则直接秒播、不额外消耗自定义源额度；不满足时再并发竞速其他平台与自定义源")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                } header: {
                    Text("音源解析策略")
                }
                CustomSourcesSection(presentation: presentation)
                SourceRepositorySection()
            }
                .filePickerHost(fileImporter)
        }
        .modifier(CustomSourcesPresenter(presentation: presentation))
        .settingsPageTitle("自定义源管理")
    }
}

private struct StorageSettingsPage: View {
    @StateObject private var model = StorageSpaceModel()
    @State private var pendingDeletion: StorageItem?
    @State private var automaticLimitMB: Int?
    #if os(macOS)
    @StateObject private var directoryController = MacDownloadDirectoryController()
    #endif
    @Environment(\.openDestination) private var openDestination

    var body: some View {
        SettingsPageForm {
            // On iPhone the sheet's openDestination closes settings first.
            #if os(macOS)
            StorageSpaceSections(model: model, pendingDeletion: $pendingDeletion,
                                 automaticLimitMB: automaticLimitMB,
                                 directoryController: directoryController) {
                openDestination(.downloaded)
            }
            #else
            StorageSpaceSections(model: model, pendingDeletion: $pendingDeletion,
                                 automaticLimitMB: automaticLimitMB) {
                openDestination(.downloaded)
            }
            #endif
        }
        #if os(macOS)
        .storageSpaceHost(model: model, pendingDeletion: $pendingDeletion,
                          automaticLimitMB: $automaticLimitMB,
                          directoryController: directoryController)
        #else
        .storageSpaceHost(model: model, pendingDeletion: $pendingDeletion,
                          automaticLimitMB: $automaticLimitMB)
        #endif
        .settingsPageTitle("存储空间")
    }
}

private struct SyncSettingsPage: View {
    @StateObject private var fileImporter = FilePicker()

    var body: some View {
        SettingsPageForm { SyncSettingsSection() }
            .filePickerHost(fileImporter)
            .settingsPageTitle("iCloud 同步")
    }
}

private struct AboutSettingsPage: View {
    @State private var showsDisclaimer = false

    var body: some View {
        SettingsPageForm { AboutSections(showsDisclaimer: $showsDisclaimer) }
            .sheet(isPresented: $showsDisclaimer) { DisclaimerView() }
            .settingsPageTitle("关于")
    }
}
