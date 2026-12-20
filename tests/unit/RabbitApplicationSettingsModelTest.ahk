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
#Include ..\..\Lib\RabbitApplicationRules.ahk
#Include ..\..\Lib\RabbitApplicationSettingsModel.ahk

RunTest("application settings model lifecycle", TestApplicationSettingsModelLifecycle.Bind())
RunTest("application overrides retain per-field casing", TestApplicationRuleCasing.Bind())
RunTest("application settings process validation", TestApplicationSettingsProcessValidation.Bind())

TestApplicationSettingsModelLifecycle() {
    local calls := []
    local model := RabbitApplicationSettingsModel(
        RabbitApplicationSettingsLeversProbe(calls),
        RabbitApplicationSettingsRimeProbe(calls)
    )
    try {
        AssertEqual(8, model.send_by_clipboard_length, "The missing global threshold did not default to 8.")
        AssertTrue(!model.rules.Has("unset.exe"), "An unknown field created a rule.")
        AssertEqual(3, model.rules.Count, "The application model loaded the wrong rule count.")
        AssertTrue(model.rules["cmd.exe"]["ascii_mode"], "The application model loaded the wrong English rule.")
        AssertTrue(!model.rules["cmd.exe"].Has("send_by_clipboard_length"), "A global value became an override.")
        AssertTrue(!model.rules["notepad.exe"]["ascii_mode"], "An explicit Chinese rule was lost.")
        AssertEqual(-3, model.rules["notepad.exe"]["send_by_clipboard_length"], "A signed threshold changed.")
        AssertTrue(!model.rules["weixin.exe"].Has("ascii_mode"), "A clipboard-only rule forced an input mode.")
        AssertEqual(0, model.rules["weixin.exe"]["send_by_clipboard_length"], "An explicit zero was lost.")
        AssertTrue(model.Save(Map(
            "cmd.exe", Map("ascii_mode", ""),
            "notepad.exe", Map("send_by_clipboard_length", 0),
            "weixin.exe", Map("ascii_mode", false)
        )), "The application model failed to save valid changes.")
    } finally {
        model.Dispose()
        model.Dispose()
    }
    local expected := "init,load,config,begin,end,load,reset:app_options/CMD.EXE/ascii_mode,"
        . "int:app_options/notepad.exe/send_by_clipboard_length:0,bool:app_options/Weixin.exe/ascii_mode:0,"
        . "save,destroy"
    AssertTrue(JoinApplicationSettingsCalls(calls) == expected,
        "Unexpected application settings calls: " . JoinApplicationSettingsCalls(calls))
}

TestApplicationRuleCasing() {
    local calls := [], rime := RabbitApplicationSettingsRimeProbe(calls)
    rime.values["send_by_clipboard_length"] := -2
    rime.items.Push("weixin.exe")
    rime.values["app_options/Weixin.exe/ascii_mode"] := true
    rime.values["app_options/weixin.exe/ascii_mode"] := false
    local model := RabbitApplicationSettingsModel(RabbitApplicationSettingsLeversProbe(calls), rime)
    try {
        AssertEqual(-2, model.send_by_clipboard_length, "The global threshold was normalized in the editor.")
        AssertTrue(!model.rules["weixin.exe"]["ascii_mode"], "The lowercase rule did not take priority.")
        AssertEqual(0, model.rules["weixin.exe"]["send_by_clipboard_length"], "A mixed-case field disappeared.")
        AssertTrue(model.Save(Map(
            "weixin.exe", Map("send_by_clipboard_length", "", "ascii_mode", true)
        )), "The model failed to update a rule with two path spellings.")
        AssertTrue(InStr(JoinApplicationSettingsCalls(calls), "reset:app_options/Weixin.exe/send_by_clipboard_length",
            true), "The reset missed the original mixed-case patch key.")
        AssertTrue(InStr(JoinApplicationSettingsCalls(calls), "bool:app_options/weixin.exe/ascii_mode:1", true),
            "The update missed the existing lowercase patch key.")
        AssertTrue(model.Save(Map("weixin.exe", Map("ascii_mode", ""))), "The duplicate rule reset failed.")
        AssertTrue(InStr(JoinApplicationSettingsCalls(calls), "reset:app_options/weixin.exe/ascii_mode", true)
            && InStr(JoinApplicationSettingsCalls(calls), "reset:app_options/Weixin.exe/ascii_mode", true),
            "A shadowed input mode would reappear after resetting the rule.")
        AssertTrue(!model.Save(Map("weixin.exe", Map("unknown", ""))), "An unknown patch key was removed.")
    } finally {
        model.Dispose()
    }
}

TestApplicationSettingsProcessValidation() {
    AssertEqual(
        "code.exe",
        RabbitApplicationRules.NormalizeProcessName("  CODE.EXE "),
        "The application model did not normalize a process name."
    )
    AssertTrue(
        RabbitApplicationRules.IsValidProcessName("nxplayer.bin"),
        "The application model rejected a valid process name."
    )
    AssertTrue(
        !RabbitApplicationRules.IsValidProcessName("C:\Windows\notepad.exe"),
        "The application model accepted a process path."
    )
    AssertTrue(!RabbitApplicationRules.IsValidProcessName(".."), "The application model accepted dots.")
}

JoinApplicationSettingsCalls(calls) {
    local call, result := ""
    for call in calls {
        result .= (result ? "," : "") . call
    }
    return result
}

class RabbitApplicationSettingsLeversProbe {
    __New(calls) {
        this.calls := calls
    }

    custom_settings_init(config_id, generator_id) {
        this.calls.Push("init")
        return 42
    }

    load_settings(settings) {
        this.calls.Push("load")
        return true
    }

    settings_get_config(settings) {
        this.calls.Push("config")
        return 84
    }

    customize_bool(settings, key, value) {
        this.calls.Push("bool:" . key . ":" . value)
        return true
    }

    customize_int(settings, key, value) {
        this.calls.Push("int:" . key . ":" . value)
        return true
    }

    customize_item(settings, key, value) {
        this.calls.Push("reset:" . key)
        return value = 0
    }

    save_settings(settings) {
        this.calls.Push("save")
        return true
    }

    custom_settings_destroy(settings) {
        this.calls.Push("destroy")
    }
}

class RabbitApplicationSettingsRimeProbe {
    __New(calls) {
        this.calls := calls
        this.items := ["CMD.EXE", "notepad.exe", "Weixin.exe", "unset.exe"]
        this.values := Map(
            "app_options/CMD.EXE/ascii_mode", true,
            "app_options/notepad.exe/ascii_mode", false,
            "app_options/notepad.exe/send_by_clipboard_length", -3,
            "app_options/Weixin.exe/send_by_clipboard_length", 0,
            "app_options/unset.exe/unknown", true
        )
    }

    config_begin_map(config, key) {
        AssertEqual("app_options", key, "The application model read the wrong configuration section.")
        this.calls.Push("begin")
        return { items: this.items, index: 0, key: "" }
    }

    config_next(iter) {
        iter.index += 1
        if iter.index > iter.items.Length {
            return false
        }
        iter.key := iter.items[iter.index]
        return true
    }

    config_test_get_bool(config, key, &value) {
        AssertTrue(InStr(key, "/ascii_mode"), "Unexpected boolean field.")
        return this.ReadValue(key, &value)
    }

    config_test_get_int(config, key, &value) {
        AssertTrue(InStr(key, "send_by_clipboard_length"), "Unexpected integer field.")
        return this.ReadValue(key, &value)
    }

    ReadValue(key, &value) {
        if !this.values.Has(key) {
            return false
        }
        value := this.values[key]
        return true
    }

    config_end(iter) {
        this.calls.Push("end")
    }
}
