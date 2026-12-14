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
#Include RabbitRimeKeyRecorder.ahk

; The cancel button keeps keyboard focus during capture. Focusing the edit
; restores the original expression so advanced names can be entered by hand.
class RabbitHotkeyEntry {
    __New(owner, x, y, on_done, status) {
        this.on_done := on_done
        this.status := status
        this.edit := owner.AddEdit(Format("x{} y{} w258 r1 -Multi Hidden", x, y))
        this.ok := owner.AddButton(Format("x{} y{} w80 h28 Hidden", x + 264, y), RabbitI18n.Text("common.ok"))
        this.cancel := owner.AddButton(Format("x{} y{} w80 h28 Hidden", x + 350, y), RabbitI18n.Text("common.cancel"))
        this.recorder := RabbitRimeKeyRecorder(owner, this.edit, this.cancel, this.Save.Bind(this))
        this.ok.OnEvent("Click", (*) => this.Save())
        this.cancel.OnEvent("Click", (*) => this.Finish(0))
    }

    Start(items, row) {
        this.items := items
        this.row := row
        this.edit.Value := row ? items[row] : ""
        this.edit.Visible := this.ok.Visible := this.cancel.Visible := true
        this.status.Text := RabbitI18n.Text("controls.hotkey_manual")
        this.recorder.Toggle()
    }

    Save() {
        this.recorder.Cancel()
        local value := Trim(this.edit.Value), i, key
        if value = "" || InStr(value, ",") {
            this.status.Text := RabbitI18n.Text("controls.hotkey_one")
            return false
        }
        for i, key in this.items {
            if i != this.row && key == value {
                this.status.Text := RabbitI18n.Text("controls.hotkey_duplicate")
                return false
            }
        }
        local draft := this.items.Clone()
        if this.row {
            draft[this.row] := value
        } else {
            draft.Push(value)
        }
        this.Finish(draft)
        return true
    }

    Finish(draft) {
        this.Hide()
        this.on_done.Call(draft, this.row ? this.row : this.items.Length + 1)
    }

    Hide() {
        this.recorder.Cancel()
        this.edit.Visible := this.ok.Visible := this.cancel.Visible := false
        this.status.Text := ""
    }

    Dispose() {
        this.recorder.Cancel()
        this.recorder.on_capture := 0
        this.on_done := 0
    }
}
