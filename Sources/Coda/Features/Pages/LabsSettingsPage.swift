import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Dedicated second-level Settings page for experimental features.
/// Only includes non-Karaoke visual experiments in this build.
struct LabsSettingsPage: View {
    @EnvironmentObject private var settings: SettingsManager

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Group {
                    SettingsPageHeader("实验性功能")

                    #if os(iOS)
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        Section {
                            Toggle(isOn: $settings.motionCoverEnabled) {
                                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                                    Text("动态封面")
                                    Text("用歌名、歌手与专辑名在 Apple Music 网页匹配动态封面，在播放页大封面中全屏显示")
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityLabel("动态封面")

                            if settings.motionCoverEnabled {
                                Toggle(isOn: $settings.motionCoverDataSaverEnabled) {
                                    VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                                        Text("省流模式")
                                        Text("移动网络下不下载新的动态封面，已缓存的仍可正常播放")
                                            .font(Theme.Typography.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .accessibilityLabel("省流模式")
                                .accessibilityIdentifier("motionCoverDataSaverToggle")
                            }
                        } header: {
                            Text("视觉体验")
                        } footer: {
                            Text("每张专辑的视频约 10 MB，仅下载一次，低数据模式下不下载。匹配不到时显示静态封面。")
                        }
                    }
                    #endif
                }
                .pageFormRows()
            }
            .pageFormStyle()
            .nativeTabBarScrolling()
        }
        .navigationTitle("实验性功能")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
