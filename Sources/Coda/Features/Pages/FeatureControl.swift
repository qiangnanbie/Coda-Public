import SwiftUI

/// Searchable index of the features available in this build.
enum FeatureControl: String, CaseIterable {
    case enhanced = "增强版功能总开关 纯净原版 模式"
    case power = "轻量省电模式 低电量 耗电 发热"
    case quickQuality = "音质快捷浮层 徽标 档位"
    case fileSize = "显示音质文件大小 估算 MB 音源优选"
    case network = "Wi-Fi 与蜂窝分档音质 分网络 流量"
    case autoQuery = "打开音源优选自动查询自定义源 额度"
    case recovery = "连续卡顿时自动换源或降级 缓冲"
    case fallback = "自定义源未命中时回退原平台 官方"
    case effects = "专业音效与均衡器 EQ 预设"
    case simpleEQ = "简化 3 段均衡器视图 3段 EQ 三段"
    case autoMix = "AutoMix 自动过渡 歌曲过渡 智能混音"
    case verbatim = "经典歌词逐字高亮"
    case mv = "多平台 MV 视频"
    case merge = "跨平台融合收藏"
    case roaming = "聚合漫游"
    case downloadLyrics = "下载歌曲时同步保存 .lrc 歌词 翻译"
    case collectionDownload = "歌单与专辑批量 多选下载"
    case batch = "下载任务批量管理"
    case ambient = "主界面跟随封面染色 强度 氛围色"
    case recenter = "封面流停留 5 秒回到当前歌 归位"
    #if os(macOS)
    case desktop = "桌面歌词"
    #else
    case resume = "从后台回来也自动续播 启动时继续播放"
    case focus = "再点探索自动聚焦搜索框 底栏"
    case artwork = "锁屏全屏动态封面"
    case siri = "允许 Siri 和快捷指令控制播放"
    #endif

    struct Group {
        let title: String
        let symbol: String
        let summary: String
        let items: [FeatureControl]
    }

    static let modes: [Self] = [.enhanced, .power]
    static let groups: [Group] = {
        var sound: [Self] = [.autoMix, .effects, .simpleEQ]
        var lyrics: [Self] = [.verbatim, .mv]
        var layout: [Self] = [.ambient, .recenter]
        #if os(macOS)
        lyrics.insert(.desktop, at: 1)
        #else
        sound += [.resume, .siri]
        lyrics += [.artwork]
        layout.append(.focus)
        #endif
        return [
            Group(title: "播放与音效", symbol: "waveform", summary: "歌曲过渡、均衡器", items: sound),
            Group(title: "音质与音源", symbol: "headphones", summary: "分档音质、卡顿换源", items: [.quickQuality, .fileSize, .network, .recovery, .autoQuery, .fallback]),
            Group(title: "歌词与视频", symbol: "quote.bubble.fill", summary: "逐字歌词、MV", items: lyrics),
            Group(title: "界面与导航", symbol: "rectangle.3.group", summary: "封面染色、封面流", items: layout),
            Group(title: "音乐库与歌单", symbol: "music.note.list", summary: "收藏、漫游", items: [.merge, .roaming]),
            Group(title: "下载管理", symbol: "arrow.down.circle.fill", summary: "批量下载、同步保存歌词", items: [.collectionDownload, .batch, .downloadLyrics])
        ]
    }()

    static func hasMatch(_ search: SettingsSearch) -> Bool {
        allCases.contains { search.matches($0.rawValue) }
    }
}
