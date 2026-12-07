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

#Include RabbitCommon.ahk
#Include RabbitColorScheme.ahk
#Include RabbitConfigValue.ahk
#Include RabbitUIStyleSnapshot.ahk
#Include RabbitI18n.ahk

class UIStyleSettings {
    static STYLE_FIELDS := this.CreateStyleFields()

    static CreateStyleFields() {
        ; Draft getters run in field order. Each type's path map preserves the native write order.
        local fields := {names: [], paths: Map(), strings: Map(), integers: Map(), booleans: Map(), doubles: Map()}
        Add(paths, name, path) {
            fields.names.Push(name)
            fields.paths[name] := path
            paths[name] := path
        }
        Add(fields.strings, "font_face", "style/font_face")
        Add(fields.strings, "preedit_font_face", "style/preedit_font_face")
        Add(fields.strings, "label_font_face", "style/label_font_face")
        Add(fields.strings, "comment_font_face", "style/comment_font_face")
        Add(fields.integers, "font_point", "style/font_point")
        Add(fields.integers, "label_font_point", "style/label_font_point")
        Add(fields.integers, "comment_font_point", "style/comment_font_point")
        Add(fields.strings, "label_format", "style/label_format")
        Add(fields.strings, "preedit_type", "style/preedit_type")
        Add(fields.strings, "layout_type", "style/layout/type")
        Add(fields.strings, "align_type", "style/layout/align_type")
        Add(fields.integers, "border_width", "style/layout/border_width")
        Add(fields.integers, "shadow_radius", "style/layout/shadow_radius")
        Add(fields.integers, "shadow_offset_x", "style/layout/shadow_offset_x")
        Add(fields.integers, "shadow_offset_y", "style/layout/shadow_offset_y")
        Add(fields.integers, "corner_radius", "style/layout/corner_radius")
        Add(fields.integers, "round_corner", "style/layout/round_corner")
        Add(fields.integers, "preedit_border_width", "style/layout/preedit_border_width")
        Add(fields.integers, "preedit_corner_radius", "style/layout/preedit_corner_radius")
        Add(fields.integers, "preedit_round_corner", "style/layout/preedit_round_corner")
        Add(fields.integers, "margin_x", "style/layout/margin_x")
        Add(fields.integers, "margin_y", "style/layout/margin_y")
        Add(fields.integers, "preedit_margin_x", "style/layout/preedit_margin_x")
        Add(fields.integers, "preedit_margin_y", "style/layout/preedit_margin_y")
        Add(fields.integers, "candidate_padding_x", "style/layout/candidate_padding_x")
        Add(fields.integers, "candidate_padding_y", "style/layout/candidate_padding_y")
        Add(fields.integers, "candidate_spacing", "style/layout/candidate_spacing")
        Add(fields.integers, "min_width", "style/layout/min_width")
        Add(fields.integers, "min_height", "style/layout/min_height")
        Add(fields.integers, "flow_rows", "style/layout/flow_rows")
        Add(fields.booleans, "vertical_text_left_to_right", "style/vertical_text_left_to_right")
        Add(fields.booleans, "floating_preedit", "style/floating_preedit")
        Add(fields.doubles, "floating_preedit_opacity", "style/floating_preedit_opacity")
        Add(fields.integers, "floating_preedit_min_height", "style/floating_preedit_min_height")
        return fields
    }

    rime := 0
    api := 0
    settings := 0
    selected_color_scheme := ""
    selected_color_scheme_dark := ""
    color_scheme_dark_changed := false
    color_scheme_changes := Map()
    style_values := 0
    base_style := 0
    disposed := false

    __New(rime_api, levers_api := 0) {
        this.rime := rime_api
        this.api := levers_api ? levers_api : RimeLeversApi(rime_api)
        this.settings := this.api.custom_settings_init("rabbit", RABBIT_CUSTOMIZATION_GENERATOR_ID)
    }

    Load() {
        this.base_style := 0
        return this.api.load_settings(this.settings)
    }

    ListColorSchemes() {
        local catalog := this.ReadColorSchemeCatalog()
        if !this.color_scheme_changes.Count {
            return catalog
        }
        ; Rebase only explicit edits and deletions onto the current model's catalog.
        local pending := this.color_scheme_changes.Clone(), result := [], info, id
        for info in catalog {
            id := info.color_scheme_id
            if pending.Has(id) {
                info := pending.Delete(id)
            }
            if info {
                result.Push(info)
            }
        }
        for id, info in pending {
            if info {
                result.Push(info)
            }
        }
        return result
    }

    ReadColorSchemeCatalog() {
        local config, preset, name
        local custom_ids := this.GetCustomColorSchemeIds()
        local result := []
        if !(config := this.api.settings_get_config(this.settings))
            || !(preset := this.rime.config_begin_map(config, "preset_color_schemes")) {
            return result
        }
        try {
            while this.rime.config_next(preset) {
                if (name := this.rime.config_get_cstring(config, preset.path . "/name")) {
                    result.Push(RabbitColorSchemeInfo(
                        preset.key, name, this.rime.config_get_cstring(config, preset.path . "/author"),
                        custom_ids.Has(preset.key) ? "custom" : "builtin"
                    ))
                }
            }
        } finally {
            this.rime.config_end(preset)
        }
        return result
    }

    ReadColorScheme(info) {
        local config, values
        if this.disposed || !(config := this.api.settings_get_config(this.settings)) {
            throw Error(RabbitI18n.Text("appearance.appearance_unavailable"))
        }
        ; Keep the complete tree, including unknown fields, for copy and edit operations.
        local path := "preset_color_schemes/" . info.color_scheme_id
        if !RabbitConfigValue.Read(this.rime, config, path, &values) || !(values is Map) {
            throw Error(RabbitI18n.Text("appearance.appearance_unavailable"))
        }
        if !values.Has("name") {
            values["name"] := info.name
        }
        if info.author && !values.Has("author") {
            values["author"] := info.author
        }
        local style := this.GetBaseStyle(config).WithColorSchemeFromConfig(
            this.rime, config, StrLower(info.color_scheme_id))
        return RabbitColorScheme(info.color_scheme_id, values, info.origin, style)
    }

    GetActiveColorScheme() {
        local config, value
        if !(config := this.api.settings_get_config(this.settings)) {
            return ""
        }
        if !(value := this.rime.config_get_cstring(config, "style/color_scheme")) {
            return ""
        }
        this.selected_color_scheme := value
        return value
    }

    GetCustomColorSchemeIds() {
        local config := 0
        local item := 0
        local iter := 0
        local nested := 0
        local match
        local result := Map()
        if !this.rime || !HasMethod(this.rime, "user_config_open") {
            return result
        }
        if !(config := this.rime.user_config_open("rabbit.custom")) {
            return result
        }
        try {
            if !(iter := this.rime.config_begin_map(config, "patch")) {
                return result
            }
            try {
                while this.rime.config_next(iter) {
                    if RegExMatch(iter.key, "^preset_color_schemes/([^/]+)", &match) {
                        result[match[1]] := true
                    } else if iter.key = "preset_color_schemes" {
                        item := this.rime.config_get_item(config, iter.path)
                        if item && (nested := this.rime.config_begin_map(item, "/")) {
                            try {
                                while this.rime.config_next(nested) {
                                    result[nested.key] := true
                                }
                            } finally {
                                this.rime.config_end(nested)
                            }
                        }
                        if item {
                            this.rime.config_close(item)
                            item := 0
                        }
                    }
                }
            } finally {
                this.rime.config_end(iter)
            }
        } finally {
            if item {
                this.rime.config_close(item)
            }
            this.rime.config_close(config)
        }
        return result
    }

    GetActiveColorSchemeDark() {
        local config, value
        if !(config := this.api.settings_get_config(this.settings)) {
            return ""
        }
        if !(value := this.rime.config_get_cstring(config, "style/color_scheme_dark")) {
            return ""
        }
        this.selected_color_scheme_dark := value
        return value
    }

    GetCurrentStyle() {
        local color_scheme, config, style
        if !(config := this.api.settings_get_config(this.settings)) {
            return RabbitUIStyleSnapshot()
        }
        style := this.GetBaseStyle(config)
        color_scheme := this.rime.config_get_string(config, "style/color_scheme")
        return color_scheme ? style.WithColorSchemeFromConfig(this.rime, config, color_scheme) : style
    }

    GetBaseStyle(config) {
        if !this.base_style {
            this.base_style := RabbitUIStyleSnapshot.FromConfig(this.rime, config, false, "")
        }
        return this.base_style
    }

    SelectColorScheme(color_scheme_id) {
        this.selected_color_scheme := color_scheme_id
        return !!this.api.customize_string(this.settings, "style/color_scheme", color_scheme_id)
    }

    SelectDarkColorScheme(color_scheme_id) {
        this.selected_color_scheme_dark := color_scheme_id
        this.color_scheme_dark_changed := true
        return !!this.api.customize_string(this.settings, "style/color_scheme_dark", color_scheme_id)
    }

    FollowLightColorScheme() {
        this.selected_color_scheme_dark := ""
        this.color_scheme_dark_changed := true
        return !!this.api.customize_item(this.settings, "style/color_scheme_dark", 0)
    }

    StageColorSchemeSelection(light_color_scheme_id, dark_color_scheme_id := "") {
        this.selected_color_scheme := light_color_scheme_id
        this.selected_color_scheme_dark := dark_color_scheme_id
        this.color_scheme_dark_changed := true
    }

    UpsertColorScheme(color_scheme) {
        if !(color_scheme is RabbitColorScheme) || !color_scheme.IsCustom() {
            throw TypeError(RabbitI18n.Text("models.custom_color_only"))
        }
        RabbitColorScheme.ValidateId(color_scheme.color_scheme_id)
        this.color_scheme_changes[color_scheme.color_scheme_id] := color_scheme
    }

    DeleteColorScheme(color_scheme_id) {
        RabbitColorScheme.ValidateId(color_scheme_id)
        this.color_scheme_changes[color_scheme_id] := 0
    }

    ExportColorSchemeChanges() {
        return this.color_scheme_changes.Clone()
    }

    RestoreColorSchemeChanges(changes) {
        this.color_scheme_changes := changes.Clone()
    }

    SetStyleValues(values) {
        local name
        this.base_style := 0
        this.style_values := Map()
        for name in UIStyleSettings.STYLE_FIELDS.names {
            if values is Map {
                if values.Has(name) {
                    this.style_values[name] := values[name]
                }
            } else if HasProp(values, name) {
                this.style_values[name] := values.%name%
            }
        }
    }

    CustomizeStyleValues() {
        local key, name
        if !this.style_values {
            return true
        }
        for name, key in UIStyleSettings.STYLE_FIELDS.strings {
            if this.style_values.Has(name)
                && !this.api.customize_string(this.settings, key, this.style_values[name]) {
                return false
            }
        }
        for name, key in UIStyleSettings.STYLE_FIELDS.integers {
            if this.style_values.Has(name) {
                if this.style_values[name] = "" {
                    if !RegExMatch(name, "^preedit_")
                        || !this.api.customize_item(this.settings, key, 0) {
                        return false
                    }
                } else if !this.api.customize_int(this.settings, key, this.style_values[name]) {
                    return false
                }
            }
        }
        for name, key in UIStyleSettings.STYLE_FIELDS.booleans {
            if this.style_values.Has(name)
                && !this.api.customize_bool(this.settings, key, this.style_values[name]) {
                return false
            }
        }
        for name, key in UIStyleSettings.STYLE_FIELDS.doubles {
            if this.style_values.Has(name)
                && !this.api.customize_double(this.settings, key, this.style_values[name]) {
                return false
            }
        }
        return true
    }

    Save() {
        if !this.selected_color_scheme || !this.api.load_settings(this.settings) {
            return false
        }
        if !this.api.customize_string(this.settings, "style/color_scheme", this.selected_color_scheme) {
            return false
        }
        if this.color_scheme_dark_changed {
            if this.selected_color_scheme_dark {
                if !this.api.customize_string(
                    this.settings,
                    "style/color_scheme_dark",
                    this.selected_color_scheme_dark
                ) {
                    return false
                }
            } else if !this.api.customize_item(this.settings, "style/color_scheme_dark", 0) {
                return false
            }
        }
        if !this.CustomizeStyleValues() {
            return false
        }
        if !this.CustomizeColorSchemes() {
            return false
        }
        if !this.api.save_settings(this.settings) {
            return false
        }
        this.color_scheme_changes := Map()
        return true
    }

    CustomizeColorSchemes() {
        local color_scheme, color_scheme_id, path
        for color_scheme_id, color_scheme in this.color_scheme_changes {
            path := "preset_color_schemes/" . color_scheme_id
            if !color_scheme {
                if !this.api.customize_item(this.settings, path, 0) {
                    return false
                }
                continue
            }
            if !RabbitConfigValue.Customize(this.rime, this.api, this.settings, path, color_scheme.values) {
                return false
            }
        }
        return true
    }

    Dispose() {
        if this.disposed {
            return
        }
        this.disposed := true
        if this.settings {
            this.api.custom_settings_destroy(this.settings)
            this.settings := 0
        }
    }

    __Delete() {
        this.Dispose()
    }
}
