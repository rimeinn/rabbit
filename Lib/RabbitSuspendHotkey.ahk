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

class RabbitSuspendHotkey {
    static escape_cancels := true
    static Standalone(key) => ""

    static IsMainKey(key) {
        return KeyDef.plain_keycode.Has(StrLower(key)) || KeyDef.other_keycode.Has(key)
    }

    static IsReserved(mask, key) {
        local alt := KeyDef.mask["Alt"]
        return (mask = alt && (key = "Tab" || key = "F4"))
            || (mask = (alt | KeyDef.mask["Shift"]) && key = "Tab")
            || (mask = (alt | KeyDef.mask["Ctrl"]) && key = "Delete")
    }

    static Validate(mask, key) {
        if mask & KeyDef.mask["Win"] || !this.IsMainKey(key) {
            return "controls.hotkey_unsupported"
        }
        if !(mask & (KeyDef.mask["Ctrl"] | KeyDef.mask["Alt"])) {
            return "controls.hotkey_modifier"
        }
        if this.IsReserved(mask, key) {
            return "controls.hotkey_reserved"
        }
        return ""
    }

    static Format(mask, key := "") {
        return (mask & KeyDef.mask["Ctrl"] ? "Control+" : "")
            . (mask & KeyDef.mask["Alt"] ? "Alt+" : "")
            . (mask & KeyDef.mask["Shift"] ? "Shift+" : "")
            . key
    }
}
