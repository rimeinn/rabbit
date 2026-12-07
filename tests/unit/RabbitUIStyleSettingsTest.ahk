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
 */

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitUIStyleSettings.ahk

RunTest("UI style settings save typography and layout", TestUIStyleSettingsSaveTypographyAndLayout.Bind())
RunTest("UI style settings patch individual color schemes", TestUIStyleSettingsPatchColorSchemes.Bind())
RunTest("UI style settings restore dark scheme following", TestUIStyleSettingsRestoreDarkFollowing.Bind())
RunTest("UI style settings reuse common style fields across color schemes", TestUIStyleSettingsReuseBaseStyle.Bind())
RunTest("UI style settings clear preedit fallback overrides", TestUIStyleSettingsClearPreeditFallbacks.Bind())
RunTest("style drafts preserve field and write contracts", TestUIStyleFieldContracts.Bind())

TestUIStyleSettingsSaveTypographyAndLayout() {
    local calls := []
    local levers := RabbitUIStyleSettingsLeversProbe(calls)
    local settings := UIStyleSettings(0, levers)
    try {
        AssertTrue(settings.SelectColorScheme("aqua"), "The settings model rejected a light color scheme.")
        settings.SetStyleValues(Map(
            "font_face", "Test Candidate Font",
            "preedit_font_face", "Test Preedit Font",
            "font_point", 18,
            "preedit_type", "preview",
            "layout_type", "flow",
            "flow_rows", 4,
            "candidate_padding_x", 3,
            "candidate_padding_y", 4,
            "candidate_spacing", 7,
            "shadow_radius", 8,
            "shadow_offset_x", -12,
            "shadow_offset_y", 3,
            "floating_preedit", true,
            "floating_preedit_opacity", 0.65,
            "floating_preedit_min_height", 24,
            "preedit_border_width", 2,
            "preedit_corner_radius", 4,
            "preedit_round_corner", 2,
            "preedit_margin_x", 2,
            "preedit_margin_y", 2
        ))
        AssertTrue(settings.Save(), "The settings model failed to save appearance values.")
    } finally {
        settings.Dispose()
    }
    local joined := JoinUIStyleSettingsCalls(calls)
    for expected in [
        "string:style/font_face:Test Candidate Font",
        "string:style/preedit_font_face:Test Preedit Font",
        "string:style/preedit_type:preview",
        "string:style/layout/type:flow",
        "int:style/font_point:18",
        "int:style/layout/flow_rows:4",
        "int:style/layout/candidate_padding_x:3",
        "int:style/layout/candidate_padding_y:4",
        "int:style/layout/candidate_spacing:7",
        "int:style/layout/shadow_radius:8",
        "int:style/layout/shadow_offset_x:-12",
        "int:style/layout/shadow_offset_y:3",
        "int:style/floating_preedit_min_height:24",
        "int:style/layout/preedit_border_width:2",
        "int:style/layout/preedit_corner_radius:4",
        "int:style/layout/preedit_round_corner:2",
        "int:style/layout/preedit_margin_x:2",
        "int:style/layout/preedit_margin_y:2",
        "bool:style/floating_preedit:1",
        "double:style/floating_preedit_opacity:0.65",
    ] {
        AssertTrue(InStr(joined, expected), "The settings model omitted " . expected . ".")
    }
    AssertEqual("save", calls[calls.Length - 1], "The settings model did not save before disposal.")
    AssertEqual("destroy", calls[calls.Length], "The settings model did not dispose after saving.")
}

TestUIStyleSettingsPatchColorSchemes() {
    local calls := []
    local rime := RabbitUIStyleSettingsRimeProbe(calls)
    local levers := RabbitUIStyleSettingsLeversProbe(calls)
    local settings := UIStyleSettings(rime, levers)
    try {
        settings.SelectColorScheme("aqua")
        settings.UpsertColorScheme(RabbitColorScheme.CreateDefault("custom_blue", "Custom Blue"))
        settings.DeleteColorScheme("old_custom")
        levers.throw_item := true
        AssertThrows(settings.Save.Bind(settings), "The native customization error did not reach the caller.")
        AssertEqual("close:73", calls[calls.Length], "The failed write retained its temporary config handle.")
        AssertEqual(2, settings.color_scheme_changes.Count, "The failed write discarded the pending edits.")
        levers.throw_item := false
        AssertTrue(settings.Save(), "The settings model failed to save color-scheme changes.")
    } finally {
        settings.Dispose()
    }
    local joined := JoinUIStyleSettingsCalls(calls)
    AssertTrue(
        InStr(joined, "item:preset_color_schemes/custom_blue:73"),
        "The custom scheme was not written at its individual path."
    )
    AssertTrue(
        InStr(joined, "item:preset_color_schemes/old_custom:0"),
        "The deleted scheme path was not removed."
    )
    AssertTrue(
        !InStr(joined, "item:preset_color_schemes:73"),
        "The settings model replaced the whole color-scheme map."
    )
    AssertTrue(InStr(joined, "Custom Blue"), "The scheme map was not serialized.")
}

TestUIStyleSettingsRestoreDarkFollowing() {
    local calls := []
    local settings := UIStyleSettings(0, RabbitUIStyleSettingsLeversProbe(calls))
    try {
        settings.SelectColorScheme("aqua")
        AssertTrue(settings.FollowLightColorScheme(), "The settings model rejected dark-mode following.")
        AssertTrue(settings.Save(), "The settings model failed to save dark-mode following.")
    } finally {
        settings.Dispose()
    }
    local joined := JoinUIStyleSettingsCalls(calls)
    AssertTrue(
        InStr(joined, "item:style/color_scheme_dark:0"),
        "Dark-mode following did not remove the explicit dark scheme."
    )
}

TestUIStyleSettingsClearPreeditFallbacks() {
    local calls := []
    local settings := UIStyleSettings(0, RabbitUIStyleSettingsLeversProbe(calls))
    try {
        settings.SelectColorScheme("aqua")
        settings.SetStyleValues(Map(
            "preedit_border_width", "",
            "preedit_corner_radius", "",
            "preedit_round_corner", "",
            "preedit_margin_x", "",
            "preedit_margin_y", ""
        ))
        AssertTrue(settings.Save(), "The settings model failed to clear preedit fallback values.")
    } finally {
        settings.Dispose()
    }
    local joined := JoinUIStyleSettingsCalls(calls)
    for key in [
        "preedit_border_width",
        "preedit_corner_radius",
        "preedit_round_corner",
        "preedit_margin_x",
        "preedit_margin_y"
    ] {
        AssertTrue(
            InStr(joined, "item:style/layout/" . key . ":0"),
            "The settings model did not remove " . key . " when it was left blank."
        )
    }
}

TestUIStyleFieldContracts() {
    local calls := [], levers := RabbitUIStyleSettingsLeversProbe(calls)
    local settings := UIStyleSettings(0, levers), reads := []
    local draft := {base: {font_face: "Inherited"}, preedit_margin_x: "", floating_preedit: false}
    draft.DefineProp("font_point", {Get: ReadStyleField.Bind(reads, "font_point", 0)})
    draft.DefineProp("label_format", {Get: ReadStyleField.Bind(reads, "label_format", "")})
    draft.DefineProp("unknown", {Get: ReadStyleField.Bind(reads, "unexpected", 1)})
    try {
        settings.SetStyleValues(draft)
        draft.font_face := "Changed"
        AssertEqual("font_point,label_format", JoinUIStyleSettingsCalls(reads), "Draft reads changed.")
        calls.Length := 0
        levers.rejected_int := "style/font_point"
        AssertTrue(!settings.CustomizeStyleValues(), "A failed integer write was ignored.")
        AssertEqual("string:style/font_face:Inherited,string:style/label_format:,int:style/font_point:0",
            JoinUIStyleSettingsCalls(calls), "Writes continued beyond the failure or used a modified draft.")
        calls.Length := 0
        levers.rejected_int := ""
        AssertTrue(settings.CustomizeStyleValues(), "Retrying a style write failed.")
        AssertEqual("string:style/font_face:Inherited,string:style/label_format:,int:style/font_point:0,"
            . "item:style/layout/preedit_margin_x:0,bool:style/floating_preedit:0", JoinUIStyleSettingsCalls(calls),
            "Retry changed the staged field order, empty fallback, or explicit zero.")
        calls.Length := 0
        settings.SetStyleValues(Map("margin_x", "", "unknown", 42))
        AssertTrue(!settings.CustomizeStyleValues(), "A required integer accepted a blank value.")
        AssertEqual(0, calls.Length, "Replacing the staged set retained an earlier field.")
    } finally {
        settings.Dispose()
    }
}

ReadStyleField(reads, name, value, *) {
    reads.Push(name)
    return value
}

TestUIStyleSettingsReuseBaseStyle() {
    local calls := []
    local rime := RabbitUIStyleSettingsReadRimeProbe()
    local settings := UIStyleSettings(rime, RabbitUIStyleSettingsLeversProbe(calls))
    try {
        AssertTrue(settings.Load(), "The settings model failed to load its style config.")
        local current := settings.GetCurrentStyle()
        local reads_after_current := rime.shared_reads
        local color_reads := rime.color_reads
        local presets := settings.ListColorSchemes()
        AssertEqual(color_reads, rime.color_reads, "The list eagerly read the color palettes.")
        AssertEqual("Scheme azure", presets[2].name, "The list lost the preset name.")
        AssertEqual("Tester", presets[1].author, "The list lost the author.")
        presets[1] := settings.ReadColorScheme(presets[1])
        AssertEqual(color_reads + 1, rime.color_reads, "Reading one preset resolved unrelated palettes.")
        presets[2] := settings.ReadColorScheme(presets[2])
        AssertEqual(2, presets.Length, "The settings model loaded the wrong preset count.")
        AssertEqual(
            reads_after_current,
            rime.shared_reads,
            "Enumerating color schemes reread the common typography and layout fields."
        )
        AssertEqual("preserved", presets[2].CopyAs("copy", "Copy").values["extra"],
            "A deferred read lost an unknown field when copying the scheme.")
        AssertEqual(0xff101010, current.back_color, "The active scheme lost its background color.")
        AssertEqual(0xff101010, presets[1].style.back_color, "The first preset used the wrong background color.")
        AssertEqual(0xff202020, presets[2].style.back_color, "The second preset used the wrong background color.")
        AssertEqual(
            presets[2].style.back_color,
            presets[2].style.candidate_back_color,
            "The optimized preset path changed dependent color fallbacks."
        )
    } finally {
        settings.Dispose()
    }
}

JoinUIStyleSettingsCalls(calls) {
    local result := ""
    for call in calls {
        result .= (result ? "," : "") . call
    }
    return result
}

class RabbitUIStyleSettingsLeversProbe {
    __New(calls) {
        this.calls := calls
    }

    custom_settings_init(config_id, generator_id) {
        this.calls.Push("init")
        return 42
    }

    custom_settings_destroy(settings) {
        this.calls.Push("destroy")
    }

    load_settings(settings) {
        this.calls.Push("load")
        return true
    }

    settings_get_config(settings) {
        return "config"
    }

    save_settings(settings) {
        this.calls.Push("save")
        return true
    }

    customize_string(settings, key, value) {
        this.calls.Push("string:" . key . ":" . value)
        return true
    }

    customize_int(settings, key, value) {
        this.calls.Push("int:" . key . ":" . value)
        return !HasProp(this, "rejected_int") || this.rejected_int != key
    }

    customize_bool(settings, key, value) {
        this.calls.Push("bool:" . key . ":" . value)
        return true
    }

    customize_double(settings, key, value) {
        this.calls.Push("double:" . key . ":" . value)
        return true
    }

    customize_item(settings, key, value) {
        this.calls.Push("item:" . key . ":" . value)
        if value && HasProp(this, "throw_item") && this.throw_item {
            throw Error("Injected item customization failure.")
        }
        return true
    }
}

class RabbitUIStyleSettingsRimeProbe {
    __New(calls) {
        this.calls := calls
    }

    config_load_string(yaml) {
        this.calls.Push("yaml:" . yaml)
        return 73
    }

    config_close(config) {
        this.calls.Push("close:" . config)
    }
}

class RabbitUIStyleSettingsReadRimeProbe {
    __New() {
        this.shared_reads := 0
        this.color_reads := 0
        this.preset_keys := ["aqua", "azure"]
    }

    user_config_open(config_id) {
        return 0
    }

    config_begin_map(config, path) {
        if path = "preset_color_schemes" {
            return { index: 0, key: "", path: "", keys: this.preset_keys, prefix: path }
        }
        if InStr(path, "preset_color_schemes/") = 1 {
            return { index: 0, key: "", path: "", keys: ["extra"], prefix: path }
        }
        return 0
    }

    config_next(iter) {
        iter.index += 1
        if iter.index > iter.keys.Length {
            return false
        }
        iter.key := iter.keys[iter.index]
        iter.path := iter.prefix . "/" . iter.key
        return true
    }

    config_end(iter) {
    }

    config_get_item(config, key) => key
    config_close(*) => 0
    config_begin_list(*) => 0

    config_get_cstring(config, key) {
        if RegExMatch(key, "^preset_color_schemes/([^/]+)/name$", &match) {
            return "Scheme " . match[1]
        }
        if InStr(key, "/author") {
            return "Tester"
        }
        return ""
    }

    config_get_string(config, key) {
        if InStr(key, "style/") = 1 {
            this.shared_reads += 1
        }
        switch key {
            case "style/font_face", "style/preedit_font_face", "style/label_font_face", "style/comment_font_face":
                return "Test Font"
            case "style/color_scheme":
                return "aqua"
        }
        if InStr(key, "/color_format") {
            return "argb"
        }
        return ""
    }

    config_get_int(config, key) {
        if InStr(key, "style/") = 1 {
            this.shared_reads += 1
        }
        return 14
    }

    config_test_get_string(config, key, &value) {
        if InStr(key, "style/") = 1 {
            this.shared_reads += 1
            return false
        }
        if key = "/" && InStr(config, "/extra") {
            value := "preserved"
            return true
        }
        if RegExMatch(key, "^preset_color_schemes/[^/]+/back_color$") {
            this.color_reads += 1
        }
        if InStr(key, "preset_color_schemes/aqua/back_color") {
            value := "0xff101010"
            return true
        }
        if InStr(key, "preset_color_schemes/azure/back_color") {
            value := "0xff202020"
            return true
        }
        return false
    }

    config_test_get_int(config, key, &value) {
        this.shared_reads += 1
        return false
    }

    config_test_get_bool(config, key, &value) {
        this.shared_reads += 1
        return false
    }

    config_test_get_double(config, key, &value) {
        this.shared_reads += 1
        return false
    }
}
