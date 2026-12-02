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

class RabbitApplicationAsciiRules {
    static Read(rime_api, config) {
        local iter, process_name, value, rules := Map()
        if !(iter := rime_api.config_begin_map(config, "app_options")) {
            return rules
        }
        try {
            while rime_api.config_next(iter) {
                process_name := StrLower(iter.key)
                if rime_api.config_test_get_bool(config, this.Path(process_name), &value) {
                    rules[process_name] := !!value
                }
            }
        } finally {
            rime_api.config_end(iter)
        }
        return rules
    }

    static Path(process_name) {
        return "app_options/" . process_name . "/ascii_mode"
    }

    static NormalizeProcessName(process_name) {
        return StrLower(Trim(process_name))
    }

    static IsValidProcessName(process_name) {
        return process_name != "." && process_name != ".." && SubStr(process_name, -1) != "." &&
            RegExMatch(process_name, '^[^\\/:*?"<>|]+$')
    }
}
