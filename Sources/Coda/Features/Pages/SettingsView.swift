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
    case customBackground
    #if os(iOS)
    case widget
    #endif
    case listenTogether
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
                SettingsPageLink(page: .customBackground, title: "自定义背景", systemImage: "photo.on.rectangle.angled") {
                    Text(CustomBackgroundStore.shared.isActive ? "已开启" : "已关闭")
                }
                #if os(iOS)
                SettingsPageLink(page: .widget, title: "桌面小组件", systemImage: "square.grid.2x2")
                #endif
                Button {
                    ListenTogetherService.shared.isSheetPresented = true
                } label: {
                    HStack {
                        Label("一起听", systemImage: "person.2.wave.2")
                        Spacer()
                        Text(ListenTogetherService.shared.isActive ? "房间中" : "局域网/远程")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .pageFormNavigationRow()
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
        case .customBackground: CustomBackgroundSettingsPage()
        #if os(iOS)
        case .widget: WidgetSettingsPage()
        #endif
        case .listenTogether: ListenTogetherSheet()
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
struct SettingsPageForm<Content: View>: View {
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

extension View {
    func settingsPageTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
    }
}

#if os(iOS)
private enum AutoPlayModeOption: Int, CaseIterable, Identifiable {
    case off = 0
    case firstLaunch = 1
    case everyOpen = 2

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .off: return "关闭"
        case .firstLaunch: return "首次进入自动播放"
        case .everyOpen: return "每次打开自动播放"
        }
    }
    var summary: String {
        switch self {
        case .off: return "打开应用后等待手动播放。"
        case .firstLaunch: return "仅杀掉重开那一次自动继续播放，切后台回来不触发。"
        case .everyOpen: return "杀掉重开或从后台回到前台时都会自动继续播放（通话或麦克风占用时跳过）。"
        }
    }
}

private struct AutoPlayModePickerRow: View {
    @ObservedObject var settings: SettingsManager
    @AppStorage(HostFeature.resumeOnReturn.key) private var resumeOnReturn = false

    private var selection: Binding<AutoPlayModeOption> {
        Binding {
            if !settings.autoPlayOnLaunchEnabled { return .off }
            return resumeOnReturn ? .everyOpen : .firstLaunch
        } set: { mode in
            switch mode {
            case .off:
                settings.autoPlayOnLaunchEnabled = false
                resumeOnReturn = false
            case .firstLaunch:
                settings.autoPlayOnLaunchEnabled = true
                resumeOnReturn = false
            case .everyOpen:
                settings.autoPlayOnLaunchEnabled = true
                resumeOnReturn = true
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("自动播放", selection: selection) {
                ForEach(AutoPlayModeOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            Text(selection.wrappedValue.summary)
                .font(Theme.Typography.caption)
                .foregroundStyle(.secondary)
        }
    }
}
#endif

private struct GeneralSettingsPage: View {
    @EnvironmentObject private var settings: SettingsManager

    var body: some View {
        #if os(macOS)
        SettingsPageForm {
            Section("外观") {
                themePicker
            }
            Section("启动与续播") {
                Toggle("打开应用自动继续播放", isOn: $settings.autoPlayOnLaunchEnabled)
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
                AutoPlayModePickerRow(settings: settings)
            } header: {
                Text("启动与续播")
            } footer: {
                Text("自动继续上次的歌曲与进度；通话或使用麦克风时跳过。")
            }
            Section {
                toggle("新版快捷歌单与统一播放模式按钮", detail: "开启后左侧为快捷歌单切换，右侧为统一 5 模式按钮；关闭则使用经典随机/循环按钮。", isOn: $settings.unifiedPlaybackControlsEnabled)
                Picker("锁屏播控栏左侧按钮", selection: $settings.lockScreenLeftActionStyle) {
                    ForEach(LockScreenLeftActionStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                toggle("锁屏额外实时活动卡片", detail: "在锁屏底部显示额外的播放控制卡片。", isOn: $settings.lockScreenLiveActivityControlsEnabled)
            } header: {
                Text("锁屏播控")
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

            PlaybackEnhancementSettingsSection()

            Section {
                Toggle("多平台原生 MV", isOn: $settings.mvFeatureEnabled)
                if settings.mvFeatureEnabled {
                    Picker("MV 默认画质", selection: $settings.mvPreferredQuality) {
                        ForEach(MVPreferredQuality.allCases) { q in
                            Text(q.displayName).tag(q)
                        }
                    }
                    Picker("MV 呈现方式", selection: $settings.mvPresentationStyle) {
                        ForEach(MVPresentationStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    Picker("MV 音频源", selection: $settings.mvAudioSourceMode) {
                        ForEach(MVAudioSourceMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    Toggle("MV 作为播放页动态背景", isOn: $settings.mvAsDynamicBackgroundEnabled)
                    Toggle("MV 跟随歌曲进度", isOn: $settings.mvSyncWithLyricsAndProgress)
                    Toggle("切歌自动跟随播放下一首 MV", isOn: $settings.mvAutoFollowNextTrack)
                }
            } header: {
                Text("多平台 MV")
            } footer: {
                Text("默认关闭以省电；开启后在播放页功能栏、歌曲菜单与全屏播放器中可用。关闭会释放 MV 播放器与缓存。")
            }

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
    @ObservedObject private var trackSourcePrefs = TrackSourcePreferenceStore.shared
    @StateObject private var presentation = CustomSourcesPresentation()
    @StateObject private var fileImporter = FilePicker()

    var body: some View {
        // Alerts hang off the container, not the Form, so they survive List updates.
        VStack(spacing: 0) {
            SettingsPageForm {
                Section {
                    Toggle(isOn: $settings.preferHighestQualityOverSpeed) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("最高音质优先（多源比对择优 + 单曲记忆）")
                            Text("请求高音质时等待自定义源返回结果，并记住你手动选过的高音质音源。")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                    Toggle(isOn: $settings.preferOriginPlatformSource) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("优先使用歌曲所属原平台音源")
                            Text("开启后先请求歌曲原属平台的官方高清流，满足期望音质则直接秒播、不额外消耗自定义源额度；不满足时再并发竞速其他平台与自定义源")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                    if trackSourcePrefs.count > 0 {
                        Button(role: .destructive) {
                            trackSourcePrefs.clearAll()
                            ToastCenter.shared.show("已清除所有单曲音源记忆")
                        } label: {
                            Label("清除单曲音源记忆（\(trackSourcePrefs.count) 首）", systemImage: "arrow.counterclockwise")
                        }
                    }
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
            StorageBudgetSection(model: model)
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
