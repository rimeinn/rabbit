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

; A custom configuration stores flattened patch keys alongside exact-path overrides.
class RabbitConfigPatch {
    __New(rime_api, levers_api, custom_id) {
        this.rime := rime_api
        this.levers := levers_api
        this.custom_id := custom_id
    }

    ClearSubtree(settings, path) {
        return this.ClearKeys(settings, path, Map(path, true), false)
    }

    ClearListOperations(settings, path, reset_value := false) {
        local keys := Map(path . "/+", true, path . "/-", true)
        if reset_value {
            keys[path] := true
        }
        return this.ClearKeys(settings, path, keys, true)
    }

    ClearKeys(settings, path, keys, list_operations_only) {
        local config, iter, key
        if HasMethod(this.rime, "user_config_open") && (config := this.rime.user_config_open(this.custom_id)) {
            try {
                if (iter := this.rime.config_begin_map(config, "patch")) {
                    try {
                        while this.rime.config_next(iter) {
                            key := iter.key
                            if this.MatchesKey(key, path, list_operations_only) {
                                keys[key] := true
                            }
                        }
                    } finally {
                        this.rime.config_end(iter)
                    }
                }
            } finally {
                this.rime.config_close(config)
            }
        }
        ; Finish reading and close the user configuration before staging any changes.
        for key in keys {
            if !this.levers.customize_item(settings, key, 0) {
                return false
            }
        }
        return true
    }

    MatchesKey(key, path, list_operations_only) {
        local operation
        if SubStr(key, 1, StrLen(path) + 1) != path . "/" {
            return !list_operations_only && key = path
        }
        if !list_operations_only {
            return true
        }
        operation := SubStr(key, StrLen(path) + 2)
        return operation = "+" || operation = "-" || SubStr(operation, 1, 1) = "@"
    }
}
