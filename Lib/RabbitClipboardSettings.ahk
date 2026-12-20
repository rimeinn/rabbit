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

#Include RabbitI18n.ahk

; The application editor prepends "follow global" to these same three choices.
class RabbitClipboardSettings {
    static Choices() {
        return [
            RabbitI18n.Text("controls.clipboard_never"),
            RabbitI18n.Text("controls.clipboard_always"),
            RabbitI18n.Text("controls.clipboard_threshold")
        ]
    }

    static Mode(length) {
        return length < 0 ? 1 : length = 0 ? 2 : 3
    }

    static Describe(length) {
        return length > 0
            ? RabbitI18n.Text("controls.clipboard_at_length", Map("length", length))
            : this.Choices()[this.Mode(length)]
    }

    static Read(mode, length) {
        if mode = 1 {
            return -1
        }
        if mode = 2 {
            return 0
        }
        length := Trim(length)
        if !RegExMatch(length, "^\d+$") || Number(length) < 1 || Number(length) > 2147483647 {
            throw ValueError(RabbitI18n.Text("controls.clipboard_invalid"))
        }
        return Number(length)
    }
}
