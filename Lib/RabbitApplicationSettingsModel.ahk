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

#Include RabbitApplicationRules.ahk
#Include RabbitCommon.ahk
#Include RabbitI18n.ahk

class RabbitApplicationSettingsModel {
    __New(levers_api, rime_api) {
        this.api := levers_api
        this.rime := rime_api
        this.settings := 0
        this.rules := Map()
        this.disposed := false

        try {
            this.settings := this.api.custom_settings_init("rabbit", RABBIT_CUSTOMIZATION_GENERATOR_ID)
            if !this.settings || !this.Load() {
                throw Error(RabbitI18n.Text("models.application_read"))
            }
        } catch {
            this.Dispose()
            throw
        }
    }

    Load() {
        local config, value
        if !this.api.load_settings(this.settings) {
            return false
        }
        if !(config := this.api.settings_get_config(this.settings)) {
            return false
        }

        this.send_by_clipboard_length := this.rime.config_test_get_int(config, "send_by_clipboard_length", &value)
            ? value : 8
        this.source_names := Map()
        this.rules := RabbitApplicationRules.Read(this.rime, config, this.source_names)
        return true
    }

    Save(changes) {
        local change, field, key, process_name, source_name, sources, value
        if changes.Count = 0 {
            return false
        }
        if !this.api.load_settings(this.settings) {
            return false
        }
        for process_name, change in changes {
            process_name := RabbitApplicationRules.NormalizeProcessName(process_name)
            if !RabbitApplicationRules.IsValidProcessName(process_name) || !change.Count {
                return false
            }
            for field, value in change {
                if field !== "ascii_mode" && field !== "send_by_clipboard_length" {
                    return false
                }
                sources := this.source_names.Has(process_name)
                    ? this.source_names[process_name][field] : [process_name]
                ; Remove only this override. Both false and zero are explicit settings.
                if value = "" {
                    for source_name in sources {
                        key := RabbitApplicationRules.Path(source_name, field)
                        if !this.api.customize_item(this.settings, key, 0) {
                            return false
                        }
                    }
                    continue
                }
                key := RabbitApplicationRules.Path(sources[1], field)
                if field = "ascii_mode" {
                    if !this.api.customize_bool(this.settings, key, value) {
                        return false
                    }
                } else if !this.api.customize_int(this.settings, key, value) {
                    return false
                }
            }
        }
        return !!this.api.save_settings(this.settings)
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
        this.rules := Map()
        this.source_names := Map()
    }

    __Delete() {
        this.Dispose()
    }
}
