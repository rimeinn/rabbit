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
#Include RabbitKeyCapture.ahk
#Include RabbitRimeHotkey.ahk

; Leave the actual Rime expression editable, including Release+ and custom names.
class RabbitRimeKeyRecorder extends RabbitKeyCapture {
    __New(owner, edit, button, on_capture := 0) {
        local window := owner
        while !HasProp(window, "input_suspension") && HasProp(window, "owner_window") {
            window := window.owner_window
        }
        super.__New(HasProp(window, "input_suspension") ? window.input_suspension : 0, RabbitRimeHotkey)
        this.edit := edit
        this.record := button
        this.on_capture := on_capture
        if !on_capture {
            this.record.OnEvent("Click", (*) => this.Toggle())
        }
        this.record.OnEvent("LoseFocus", (*) => this.Cancel())
    }

    BeginPreview() {
        this.original := this.edit.Value
        super.BeginPreview()
    }

    Refresh() {
        this.edit.Value := this.original
        if !this.on_capture {
            this.record.Text := RabbitI18n.Text("controls.hotkey_record")
        }
    }

    Commit(combo) {
        this.original := combo
        this.Cancel()
        if this.on_capture {
            this.on_capture.Call()
        }
    }
}
