#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Copyright 2026 thebcd69 (BCD)
# BCD Material: additional terms under GPL-3.0-only section 7 apply; see LICENSE-BCD.md.

"""BCD's language choice (app/Madeira/BCDFoldableSettings.swift, Settings > Appearance > Language).

The real code is compiled: the language module is cut out of the source file (the markers
"// MARK: - Language choice" ... "// MARK: - End of the language choice") and built with a driver.
Nothing is copied and no logic is re-written here. The driver's preferences are a temporary,
isolated suite (a UUID), so the real settings of the Mac are never touched.

  1. Startup: no choice stored, the language follows the system.
  2. An explicit choice (English, Simplified Chinese) is in force at once.
  3. A later choice overrides the one before.
  4. The choice is still there when it is read again (a new store, the same preferences).
  5. An unknown stored value falls back to the system.
  6. The system's own language: simplified Chinese asks for Chinese, traditional Chinese and
     every other language keep the English words.
  7. A word without a translation falls back to the English one.
  8. The sources: the Appearance row, the controllers row's own words and the display layer.

    tests/host/check-language.py
"""
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

R = Path(__file__).resolve().parents[2]
APP = R / "app" / "Madeira"
SOURCE = APP / "BCDFoldableSettings.swift"
failures = []


def check(cond, what, detail=""):
    print(("ok   " if cond else "FAIL ") + what + (("\n     " + detail) if detail and not cond else ""))
    if not cond:
        failures.append(what)


def read(path):
    return Path(path).read_text()


def module_source():
    """The language module, cut out of the real file (not copied here)."""
    text = read(SOURCE)
    start = text.index("// MARK: - Language choice")
    end = text.index("// MARK: - End of the language choice")
    return "import Foundation\nimport Combine\n" + text[start:end]


DRIVER = r"""
import Foundation
var failed = false
func check(_ cond: Bool, _ what: String) {
    print((cond ? "ok   " : "FAIL ") + what)
    if !cond { failed = true }
}
let suite = "bcd-language-check-" + UUID().uuidString
let defaults = UserDefaults(suiteName: suite)!
defaults.removePersistentDomain(forName: suite)

// 1. Startup: nothing stored, the language follows the system.
let store = BCDLanguageStore(defaults: defaults)
check(store.language == .system, "startup: no choice stored, the language follows the system")
check(store.effective == BCDLanguageStore.systemLanguage(), "startup: the language in force is the system's own")

// 2. An explicit choice is in force at once.
store.select(.simplifiedChinese)
check(store.language == .simplifiedChinese && store.effective == .simplifiedChinese,
      "an explicit choice (Simplified Chinese) is in force at once")
check(BCDLanguageStrings.title("settings.controls.controller-screen", "Controllers", language: store.effective) == "手柄",
      "the controllers row shows its Chinese words at once")
store.select(.english)
check(store.effective == .english
      && BCDLanguageStrings.title("settings.controls.controller-screen", "Controllers", language: store.effective) == "Controllers",
      "an explicit choice (English) is in force at once")

// 3. A later choice overrides the one before.
store.select(.simplifiedChinese)
store.select(.english)
check(store.effective == .english, "a later choice overrides the one before")

// 4. The choice is still there when it is read again.
let again = BCDLanguageStore(defaults: defaults)
check(again.language == .english && again.effective == .english,
      "the choice is kept and is read again by a new store")

// 5. An unknown stored value falls back to the system.
defaults.set("fr-FR", forKey: BCDLanguageStore.key)
let odd = BCDLanguageStore(defaults: defaults)
check(odd.language == .system && odd.effective == BCDLanguageStore.systemLanguage(),
      "an unknown stored value falls back to the system")

// 6. The system's own language.
check(BCDLanguageStore.systemLanguage(preferredLanguages: ["zh-Hans-CN"]) == .simplifiedChinese,
      "a simplified Chinese system asks for Simplified Chinese")
check(BCDLanguageStore.systemLanguage(preferredLanguages: ["zh-CN"]) == .simplifiedChinese,
      "Chinese in a simplified region asks for Simplified Chinese")
check(BCDLanguageStore.systemLanguage(preferredLanguages: ["zh-Hant-TW"]) == .english,
      "a traditional Chinese system keeps the English words")
check(BCDLanguageStore.systemLanguage(preferredLanguages: ["zh-TW"]) == .english,
      "Chinese in a traditional region keeps the English words")
check(BCDLanguageStore.systemLanguage(preferredLanguages: ["en-US"]) == .english,
      "any other system keeps the English words")

// 7. A word without a translation falls back to the English one.
check(BCDLanguageStrings.pick(english: "Off", simplifiedChinese: nil) == "Off",
      "a word without a Chinese translation falls back to the English one")
check(BCDLanguageStrings.title("settings.controls.nothing", "Nothing here") == "Nothing here",
      "a row without its own words keeps the ones it was given")

defaults.removePersistentDomain(forName: suite)
exit(failed ? 1 : 0)
"""

swiftc = shutil.which("swiftc")
if not swiftc:
    check(sys.platform != "darwin", "swiftc to compile the real language module")
else:
    with tempfile.TemporaryDirectory(prefix="bcd-language-") as work:
        work = Path(work)
        (work / "language.swift").write_text(module_source())
        (work / "main.swift").write_text(DRIVER)
        r = subprocess.run([swiftc, "-o", str(work / "drive"), str(work / "language.swift"), str(work / "main.swift")],
                           capture_output=True, text=True)
        check(r.returncode == 0, "the real language module compiles on its own (Foundation, Combine)", r.stderr[-2000:])
        if r.returncode == 0:
            r = subprocess.run([str(work / "drive")], capture_output=True, text=True)
            print(r.stdout.rstrip())
            check(r.returncode == 0, "the language choice behaves as it should", r.stdout[-1200:] + r.stderr[-400:])

# 8. The sources: the row, the controllers row and the display layer.
appearance = read(APP / "BCDSettingsAppearance.swift")
sections = read(APP / "BCDSettingsSections.swift")
settings = read(APP / "BCDSettings.swift")
check('title: "Language / 语言"' in appearance and 'id("language")' in appearance
      and "BCDLanguage.system.rawValue" in appearance and "BCDLanguage.english.rawValue" in appearance
      and "BCDLanguage.simplifiedChinese.rawValue" in appearance,
      "Appearance: a Language / language row with the system, English and Simplified Chinese")
check("BCDLanguageStore.shared" in appearance and "store.select(" in appearance,
      "Appearance: the row keeps the choice (and it is shared with the rest of Settings)")
check('BCDSettingsActionRow(id: id("controller-screen"), title: "Controllers"' in sections,
      "Controls: the controllers row keeps its own title (the official check looks for it)")
check('"settings.controls.controller-screen": ("Controllers", "手柄")' in read(SOURCE),
      "the controllers row is translated by its stable id, in the display layer")
check("BCDLanguageStrings.title(id, title)" in settings and "BCDLanguageStrings.note(id, note)" in settings,
      "the display layer (the rows themselves) draws the words of the language in force")
foldable = read(SOURCE)
check("zh(" in sections and "Duo enhancements (experimental)" in foldable
      and "Foldable iPhone support (experimental)" in foldable and "Touchpad below the fold" in foldable
      and "折叠屏 iPhone 支持（实验性）" in foldable and "手柄" in sections,
      "the words of the earlier batches (the foldable switches, the pointer, mouse and controller rows) are still there")
check("language.effective == .simplifiedChinese ? simplified : english" in foldable
      and "language.effective == .simplifiedChinese ? simplified : english" in sections,
      "the earlier batches follow the same language choice (one choice for the whole app)")


# 9. No BCDFoldable-prefixed symbol outside the foldable files (the official foldable check):
# the language must be reached through the common helper, not through the foldable file's words.
ALLOWED = {"ContentView.swift": 5, "GuestDisplay.swift": 1, "BCDSettingsSections.swift": 2}


def code_lines(text):
    """The file without its comments (a // inside a string cuts the line short: harmless here)."""
    out, in_block = [], False
    for line in text.split("\n"):
        if in_block:
            end = line.find("*/")
            if end < 0:
                continue
            line = line[end + 2:]
            in_block = False
        while "/*" in line:
            start = line.find("/*")
            end = line.find("*/", start + 2)
            if end < 0:
                line = line[:start]
                in_block = True
                break
            line = line[:start] + " " + line[end + 2:]
        i = line.find("//")
        if i >= 0:
            line = line[:i]
        out.append(line)
    return out


over = []
for path in sorted(APP.glob("*.swift")):
    if path.name.startswith("BCDFoldable"):
        continue
    # The official foldable check counts the code lines that carry a BCDFoldable-prefixed symbol,
    # not the symbols themselves: one line with two of them counts once.
    found = sum(1 for line in code_lines(read(path)) if re.search(r"\bBCDFoldable[A-Za-z0-9_]*", line))
    allowed = ALLOWED.get(path.name, 0)
    if found > allowed:
        over.append(f"{path.name}: {found} (allowed {allowed})")
check(not over, "no code line with a BCDFoldable-prefixed symbol outside the foldable files (the language "
                "is reached through the common helper)", "; ".join(over))

print("check-language:", "FAIL" if failures else "PASS")
sys.exit(1 if failures else 0)
