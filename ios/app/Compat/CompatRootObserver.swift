// SPDX-License-Identifier: GPL-2.0-only
// iOS 15.2 回移植垫片：根部整集订阅所有单例模型（见 backport_transform.py 说明）。
// 代价：任一单例的 @Published 变化都会让整棵视图树重算；真机若卡顿，先从这里拆分。

import SwiftUI

private struct CompatRootObserverModifier: ViewModifier {
    @ObservedObject private var singleton0 = PadLayoutStore.shared
    @ObservedObject private var singleton1 = SkinStore.shared
    @ObservedObject private var singleton2 = RecordingStore.shared
    @ObservedObject private var singleton3 = EmulatorSession.shared
    @ObservedObject private var singleton4 = JitNoticeModel.shared
    @ObservedObject private var singleton5 = JitDeviceModel.shared
    @ObservedObject private var singleton6 = DiscordPresence.shared
    @ObservedObject private var singleton7 = RpcnModel.shared
    @ObservedObject private var singleton8 = SaveProgress.shared
    @ObservedObject private var singleton9 = SettingsStore.shared
    @ObservedObject private var singleton10 = UIFrameRateSettings.shared
    @ObservedObject private var singleton11 = AppState.shared
    @ObservedObject private var singleton12 = DuoHinge.shared
    @ObservedObject private var singleton13 = ControllerPrompt.shared
    @ObservedObject private var singleton14 = ARMSX2LogoStore.shared
    @ObservedObject private var singleton15 = GameCoverThemePreviewStore.shared
    @ObservedObject private var singleton16 = ThemeLibraryModel.shared
    @ObservedObject private var singleton17 = UpdateStore.shared
    @ObservedObject private var singleton18 = XmbVisualizerChooser.shared
    @ObservedObject private var singleton19 = XmbConsoleSettingsStore.shared
    @ObservedObject private var singleton20 = XmbFirmware.shared
    @ObservedObject private var singleton21 = XmbControlsStore.shared
    @ObservedObject private var singleton22 = XmbAvatarPictures.shared
    @ObservedObject private var singleton23 = XmbGameMedia.shared
    @ObservedObject private var singleton24 = XmbInGame.shared
    @ObservedObject private var singleton25 = XmbBootClock.shared
    @ObservedObject private var singleton26 = XmbLibraryCover.shared
    @ObservedObject private var singleton27 = XmbPhotos.shared
    @ObservedObject private var singleton28 = XmbPhotoViewing.shared
    @ObservedObject private var singleton29 = XmbReading.shared
    @ObservedObject private var singleton30 = XmbCoreVersion.shared
    @ObservedObject private var singleton31 = XmbMusicColumn.shared
    @ObservedObject private var singleton32 = XmbGameSettings.shared
    @ObservedObject private var singleton33 = XmbNotices.shared
    @ObservedObject private var singleton34 = XmbMedia.shared
    @ObservedObject private var singleton35 = XmbNews.shared
    @ObservedObject private var singleton36 = XmbVideos.shared
    @ObservedObject private var singleton37 = XmbPortals.shared
    @ObservedObject private var singleton38 = XmbToolsStore.shared
    @ObservedObject private var singleton39 = XmbVideoPlayback.shared

    func body(content: Content) -> some View {
        content
    }
}

extension View {
    func compatObserveSingletons() -> some View {
        modifier(CompatRootObserverModifier())
    }
}
