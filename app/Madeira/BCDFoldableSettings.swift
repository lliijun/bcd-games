// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 thebcd69 (BCD)
// BCD Material: additional terms under GPL-3.0 section 7 apply; see LICENSE-BCD.md.

import SwiftUI
import Foundation
import Combine

// Settings › Graphics › Foldable iPhone › Duo enhancements (thebcd69/bcd-games#43 by Paulo Eduardo Correa / pauloec; modified by BCD,
// 2026-11-11): the switch of the native interface (BCDDuoFeatures in BCDFoldable.swift). Off until a person turns it on; the answer
// applies from the next start of BCD, which the row says once it differs from what is running.
//
// The three rows in this file say their title and their state in the words of the system, when it asks for Simplified Chinese;
// every other language (Traditional Chinese included) keeps the English words. The switches themselves, their answers in
// UserDefaults, the log lines and the identifiers do not change with the language.

// MARK: - Language choice (Settings › Appearance › Language)

// The language BCD draws its words in. One choice for the whole app, made in Settings ›
// Appearance › Language: follow the system (the default), English, or Simplified Chinese.
// Only the words drawn change: the settings, their answers in UserDefaults, the log lines and the
// identifiers keep their names. The choice is kept in UserDefaults, so it is still there after a
// restart of BCD.

/// The language BCD draws its words in.
enum BCDLanguage: String, CaseIterable, Identifiable {
    /// Follow the system's own language (the default).
    case system
    /// English, whatever the system asks for.
    case english
    /// Simplified Chinese, whatever the system asks for.
    case simplifiedChinese

    var id: String { rawValue }
}

/// The choice, kept in UserDefaults. Every translated row draws its words in it, at once.
final class BCDLanguageStore: ObservableObject {
    /// The choice everyone uses (the app's own).
    static let shared = BCDLanguageStore(defaults: .standard)
    /// Where the choice is kept. A key of BCD's own: nothing else reads it.
    static let key = "bcd.ui.language"

    private let defaults: UserDefaults
    /// The choice a person made.
    @Published private(set) var language: BCDLanguage
    /// The language the words are drawn in now.
    @Published private(set) var effective: BCDLanguage

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let chosen = BCDLanguageStore.read(from: defaults)
        self.language = chosen
        self.effective = BCDLanguageStore.effective(for: chosen)
    }

    /// The stored choice: the system's when it is missing, or when it is not one BCD knows.
    private static func read(from defaults: UserDefaults) -> BCDLanguage {
        guard let raw = defaults.string(forKey: key) else { return .system }
        return BCDLanguage(rawValue: raw) ?? .system
    }

    /// The language in force: the choice itself, or the system's own when it follows it.
    static func effective(for chosen: BCDLanguage) -> BCDLanguage {
        switch chosen {
        case .system: return systemLanguage()
        case .english, .simplifiedChinese: return chosen
        }
    }

    /// The choice a person makes; the words follow it at once.
    func select(_ next: BCDLanguage) {
        language = next
        effective = BCDLanguageStore.effective(for: next)
        defaults.set(next.rawValue, forKey: BCDLanguageStore.key)
    }

    /// The system's own language: Simplified Chinese when the system asks for it, English
    /// otherwise. The preferred languages decide it: their script when it is written out, their
    /// region only when it is not. The tests give the preferred languages themselves, to ask about
    /// a system that is not this one.
    static func systemLanguage(preferredLanguages: [String]? = nil) -> BCDLanguage {
        let preferred = preferredLanguages ?? (Locale.preferredLanguages.first.map { [$0] } ?? [Locale.current.identifier])
        guard let first = preferred.first else { return .english }
        let language = Locale.Language(identifier: first)
        guard language.languageCode?.identifier == "zh" else { return .english }
        if let script = language.script?.identifier { return script == "Hans" ? .simplifiedChinese : .english }
        if let region = language.region?.identifier { return traditionalRegions.contains(region) ? .english : .simplifiedChinese }
        return .simplifiedChinese
    }

    /// The regions that write Chinese in traditional characters when the script is not written out.
    static let traditionalRegions: Set<String> = ["TW", "HK", "MO"]
}

/// The words of the rows Settings draws by a stable id, in both languages. The id is the row's own
/// focus id ("settings.controls.controller-screen"), so it does not change with the language. A row
/// with no entry keeps the words it was given (the English words, or the words the row itself
/// chose); a word with no translation falls back to the English one.
enum BCDLanguageStrings {
    /// The title of a row, by its id.
    static let titles: [String: (english: String, simplifiedChinese: String?)] = [
        "settings.controls.controller-screen": ("Controllers", "手柄"),
    ]
    /// The note under a row, by its id.
    static let notes: [String: (english: String, simplifiedChinese: String?)] = [
        "settings.controls.controller-screen": ("The controllers connected, a test of every button, and the controller as keyboard and mouse.",
                                                 "已连接的手柄、每个按键的测试，以及把手柄当作键盘和鼠标使用。"),
    ]

    /// The word in the language in force: the Chinese one when there is one, the English one
    /// otherwise.
    static func pick(english: String, simplifiedChinese: String?, language: BCDLanguage? = nil) -> String {
        let inForce = language ?? BCDLanguageStore.shared.effective
        guard inForce == .simplifiedChinese, let simplifiedChinese else { return english }
        return simplifiedChinese
    }

    /// The title a row shows: its own words when it has them, the ones it was given otherwise.
    static func title(_ id: String, _ fallback: String, language: BCDLanguage? = nil) -> String {
        guard let entry = titles[id] else { return fallback }
        return pick(english: entry.english, simplifiedChinese: entry.simplifiedChinese, language: language)
    }

    /// The note a row shows: its own words when it has them, the one it was given otherwise.
    static func note(_ id: String, _ fallback: String?, language: BCDLanguage? = nil) -> String? {
        guard let fallback else { return nil }
        guard let entry = notes[id] else { return fallback }
        return pick(english: entry.english, simplifiedChinese: entry.simplifiedChinese, language: language)
    }
}

// MARK: - End of the language choice

// The words of the three foldable rows: the language in force (the person's choice in Settings ›
// Appearance › Language, or the system's own language when it follows it). Shared with the Controls
// rows (BCDSettingsSections.swift), so the whole of Settings speaks the same language.
enum BCDFoldableWords {
    /// Simplified Chinese when the language in force says so; Traditional Chinese and every other
    /// language keep the English words.
    static var simplifiedChinese: Bool { BCDLanguageStore.shared.effective == .simplifiedChinese }

    /// The words of a piece of text in the language in force.
    static func text(_ english: String, _ simplified: String) -> String {
        BCDLanguageStore.shared.effective == .simplifiedChinese ? simplified : english
    }
}

struct BCDDuoEnhancementsSettingsRow: View {
    @ObservedObject private var language = BCDLanguageStore.shared
    /// The words of this row in the language in force.
    private func text(_ english: String, _ simplified: String) -> String {
        language.effective == .simplifiedChinese ? simplified : english
    }
    @State private var on = BCDDuoFeatures.enabled(machine: BCDFoldableDevice.machine,
        stored: UserDefaults.standard.string(forKey: BCDDuoFeatures.key))

    var body: some View {
        BCDSettingsToggleRow(id: BCDSettingsID.control(.graphics, "duo-interface"),
            title: text("Duo enhancements (experimental)", "Duo 增强功能（实验性）"), note: note, isOn: on) { value in
            BCDDuoFeatures.store(value)
            on = value
            fputs("[foldable] duo interface switch \(value ? "on" : "off") (applies from the next start of BCD; running now: \(BCDDuoFeatures.active ? "on" : "off"))\n", stderr)
        }
    }

    private var note: String {
        let base = text(
            "Liquid Glass, system tabs and a sidebar, and controller navigation for iPhone Duo. Off: the interface BCD had before.",
            "为 iPhone Duo 提供液态玻璃、系统标签页和侧边栏，以及手柄导航。关闭：使用 BCD 原来的界面。")
        return on == BCDDuoFeatures.active ? base : base + text(" Applies the next time BCD starts.", "下次启动 BCD 时生效。")
    }
}

// Settings › Graphics › Foldable iPhone: the experimental switch (BCDFoldable.swift). Shown on the foldable model only
// (BCDSettingsSections.swift tests BCDFoldableDevice.isThisDevice before it adds the group), so no other device's Settings
// has the row. It keeps its answer in UserDefaults, not in bcd.cfg, and the answer applies from the next start of BCD
// (the gate is read once per run), which the row says once it differs from what is running.

struct BCDFoldableSettingsRow: View {
    @ObservedObject private var language = BCDLanguageStore.shared
    /// The words of this row in the language in force.
    private func text(_ english: String, _ simplified: String) -> String {
        language.effective == .simplifiedChinese ? simplified : english
    }
    @State private var on = BCDFoldableSwitch.resolve(BCDFoldableSwitch.stored)

    var body: some View {
        BCDSettingsToggleRow(id: BCDSettingsID.control(.graphics, "foldable"),
                             title: text("Foldable iPhone support (experimental)", "折叠屏 iPhone 支持（实验性）"),
                             note: note, isOn: on) { value in
            BCDFoldableSwitch.store(value)
            on = value
            fputs("[foldable] switch \(value ? "on" : "off") (applies from the next start of BCD; running now: \(BCDFoldable.active ? "on" : "off"))\n", stderr)
        }
    }

    private var note: String {
        let base = text(
            "While a game runs, the touch controls and the picture follow the screen when the phone is folded or "
                + "unfolded, and new games start with the inner screen's shape. It has not been tried on a real device yet.",
            "游戏运行时，手机折叠或展开，触控操作和画面会跟随屏幕变化；"
                + "新游戏按内屏的形状启动。尚未在真机上验证。")
        return on == BCDFoldable.active ? base : base + text(" Applies the next time BCD starts.", "下次启动 BCD 时生效。")
    }
}

/// The touchpad below the fold (BCDTabletopTouchpad, BCDFoldable.swift; 2026-11-20). Kept in UserDefaults like the two switches above;
/// read at each gesture, so it applies at once.
struct BCDTabletopTouchpadSettingsRow: View {
    @ObservedObject private var language = BCDLanguageStore.shared
    /// The words of this row in the language in force.
    private func text(_ english: String, _ simplified: String) -> String {
        language.effective == .simplifiedChinese ? simplified : english
    }
    @State private var on = BCDTabletopTouchpad.on

    var body: some View {
        BCDSettingsToggleRow(id: BCDSettingsID.control(.graphics, "foldable-touchpad"),
                             title: text("Touchpad below the fold", "折痕下方的触控板"),
                             note: text(
                                "With Foldable iPhone support on, when the phone is half folded with the fold across the screen, the game is above "
                                    + "the fold and the screen below it is a touchpad: one finger moves the pointer, a tap clicks, two fingers "
                                    + "right-click and scroll. The on-screen controls stay where they are. Off: only the controls are below the fold.",
                                "开启“折叠屏 iPhone 支持”后，手机半折且折痕横穿屏幕时，折痕上方是游戏，"
                                    + "下方屏幕变成触控板：单指移动指针，轻点即点击，双指右键并滚动。"
                                    + "屏幕上的虚拟按键位置不变。关闭：折痕下方只有虚拟按键。"),
                             isOn: on) { value in
            BCDTabletopTouchpad.store(value)
            on = value
            fputs("[foldable] touchpad below the fold \(value ? "on" : "off")\n", stderr)
        }
    }
}
