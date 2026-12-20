/*
 * Copyright (c) 2023 - 2026 Xuesong Peng <pengxuesong.cn@gmail.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 */

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitConfigSnapshot.ahk

RunTest("config snapshot collection boundaries", TestConfigSnapshotCollections.Bind())
RunTest("clipboard thresholds inherit independently of ASCII presets", TestClipboardThresholds)
RunTest("caret hook defaults to disabled", TestCaretHookDefaults.Bind())
RunTest("password field bypass defaults to enabled", TestPasswordFieldBypassDefaults.Bind())

TestConfigSnapshotCollections() {
    local rules := Map("code.exe", Map("ascii_mode", true, "send_by_clipboard_length", 0))
    local schema_icons := Map("rabbit", "rabbit.ico")
    local values := Map(
        "suspend_hotkey", "Control+Alt+space",
        "app_options", rules,
        "schema_icon", schema_icons
    )
    local config := RabbitConfigSnapshot(values)

    rules["code.exe"]["ascii_mode"] := false
    rules["code.exe"]["send_by_clipboard_length"] := 10
    schema_icons["rabbit"] := "mutated.ico"
    values["suspend_hotkey"] := "Shift"
    AssertEqual(
        "Control+Alt+space",
        config.suspend_hotkey,
        "The config snapshot retained its scalar source."
    )
    AssertTrue(
        config.GetPresetProcessAscii("code.exe"),
        "The config snapshot retained its process-mode Map."
    )
    AssertEqual(0, config.GetClipboardThreshold("code.exe"), "The clipboard override was not copied.")
    AssertTrue(
        config.TryGetSchemaIcon("rabbit", &icon_path) && icon_path = "rabbit.ico",
        "The config snapshot retained its schema-icon Map."
    )

    AssertTrue(
        !config.GetPresetProcessAscii(""),
        "An unconfigured process did not default to Chinese input."
    )
}

TestClipboardThresholds() {
    local config := RabbitConfigSnapshot(Map(
        "send_by_clipboard_length", 5,
        "app_options", Map(
            "terminal.exe", Map("ascii_mode", true),
            "editor.exe", Map("send_by_clipboard_length", -2)
        )
    ))
    AssertEqual(8, RabbitConfigSnapshot().GetClipboardThreshold(""), "The default threshold changed.")
    AssertEqual(5, config.GetClipboardThreshold(""), "A missing process did not inherit the global threshold.")
    AssertEqual(5, config.GetClipboardThreshold("other.exe"), "An unknown process did not inherit the threshold.")
    AssertEqual(5, config.GetClipboardThreshold("terminal.exe"), "An ASCII-only rule changed the threshold.")
    AssertEqual(-2, config.GetClipboardThreshold("editor.exe"), "A negative override was lost.")
    AssertTrue(!config.GetPresetProcessAscii("editor.exe"), "A clipboard-only rule enabled ASCII mode.")
}

TestCaretHookDefaults() {
    local default_config := RabbitConfigSnapshot()
    local enabled_config := RabbitConfigSnapshot(Map("use_caret_hook", true))

    AssertTrue(
        !default_config.use_caret_hook,
        "The caret hook was enabled without an explicit setting."
    )
    AssertTrue(
        enabled_config.use_caret_hook,
        "An explicit caret-hook opt-in was not preserved."
    )
}

TestPasswordFieldBypassDefaults() {
    local default_config := RabbitConfigSnapshot()
    local disabled_config := RabbitConfigSnapshot(Map("bypass_password_fields", false))

    AssertTrue(
        default_config.bypass_password_fields,
        "Password-field bypass was disabled without an explicit setting."
    )
    AssertTrue(
        !disabled_config.bypass_password_fields,
        "An explicit password-field bypass opt-out was not preserved."
    )
}
