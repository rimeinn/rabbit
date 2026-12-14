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

#Include RabbitKeyTable.ahk

class RabbitRimeHotkey {
    static escape_cancels := false
    static standalone_keys := Map(
        "LCtrl", "Control_L", "RCtrl", "Control_R", "LShift", "Shift_L", "RShift", "Shift_R"
    )

    static Standalone(key) => this.standalone_keys.Get(key, "")

    static Validate(mask, key) {
        if mask & KeyDef.mask["Win"] || KeyDef.modifier_code.Has(key) || KeyDef.lock_keycode.Has(key)
            || !KeyDef.GetKeyCode(key) {
            return "controls.hotkey_unsupported"
        }
        return ""
    }

    static Format(mask, key) {
        local name, mapped
        ; Prefer the first canonical spelling (grave over quoteleft, etc.).
        for name, mapped in KeyDef.rime_to_ahk {
            if mapped == key {
                key := name
                break
            }
        }
        return (mask & KeyDef.mask["Ctrl"] ? "Control+" : "")
            . (mask & KeyDef.mask["Alt"] ? "Alt+" : "")
            . (mask & KeyDef.mask["Shift"] ? "Shift+" : "")
            . key
    }

    static Display(value) {
        local token, result := ""
        for token in StrSplit(value, "+") {
            if token = "Control" {
                token := "Ctrl"
            } else if KeyDef.rime_to_ahk.Has(token) {
                token := KeyDef.rime_to_ahk[token]
            } else if StrLen(token) = 1 {
                token := StrUpper(token)
            }
            result .= (result = "" ? "" : " + ") . token
        }
        return result
    }
}
