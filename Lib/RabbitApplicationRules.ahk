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

class RabbitApplicationRules {
    static Read(rime_api, config, source_names := 0) {
        local iter, process_key, process_name, field, key, value, rule, rules := Map()
        if !(iter := rime_api.config_begin_map(config, "app_options")) {
            return rules
        }
        try {
            while rime_api.config_next(iter) {
                ; Windows process names ignore case, but Rime paths are case-sensitive.
                ; Prefer the lowercase spelling per field when both spellings exist.
                process_key := iter.key
                process_name := this.NormalizeProcessName(process_key)
                rule := rules.Get(process_name, Map())
                for field in ["ascii_mode", "send_by_clipboard_length"] {
                    key := this.Path(process_key, field)
                    if field = "ascii_mode" {
                        if !rime_api.config_test_get_bool(config, key, &value) {
                            continue
                        }
                        value := !!value
                    } else if !rime_api.config_test_get_int(config, key, &value) {
                        continue
                    }
                    if !rule.Has(field) || process_key == process_name {
                        rule[field] := value
                    }
                    if source_names {
                        this.RecordSource(source_names, process_name, process_key, field)
                    }
                }
                if rule.Count {
                    rules[process_name] := rule
                }
            }
        } finally {
            rime_api.config_end(iter)
        }
        return rules
    }

    ; Update the winning spelling, but reset all spellings so shadowed values cannot reappear.
    static RecordSource(source_names, process_name, process_key, field) {
        if !source_names.Has(process_name) {
            source_names[process_name] := Map()
            source_names[process_name].Default := [process_key]
        }
        local sources := source_names[process_name]
        if !sources.Has(field) {
            sources[field] := []
        }
        if process_key == process_name {
            sources[field].InsertAt(1, process_key)
        } else {
            sources[field].Push(process_key)
        }
    }

    static Path(process_name, field) {
        return "app_options/" . process_name . "/" . field
    }

    static NormalizeProcessName(process_name) {
        return StrLower(Trim(process_name))
    }

    static IsValidProcessName(process_name) {
        return process_name != "." && process_name != ".." && SubStr(process_name, -1) != "." &&
            RegExMatch(process_name, '^[^\\/:*?"<>|]+$')
    }
}
