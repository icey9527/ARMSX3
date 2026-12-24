// SPDX-License-Identifier: GPL-2.0-or-later
// Adapted from ARMSX2's iOS app.

import CoreGraphics
import Foundation
import ImageIO
import SwiftUI

struct GameCoverThemePreview: Equatable {
    let gameID: String
    let backgroundPalette: SavedPaletteColor
    let accentPalette: SavedPaletteColor
    let primaryTextPalette: SavedPaletteColor
    let secondaryTextPalette: SavedPaletteColor

    var accentColor: Color { accentPalette.color }
    var primaryTextColor: Color { primaryTextPalette.color }
    var secondaryTextColor: Color { secondaryTextPalette.color }
}

/// Owns a single transient preview without mutating the user's saved theme.
@MainActor
final class GameCoverThemePreviewStore: ObservableObject {
    static let shared = GameCoverThemePreviewStore()

    @Published private(set) var preview: GameCoverThemePreview?

    private init() {}
}
