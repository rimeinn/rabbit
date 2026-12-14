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

#Include RabbitHotkeyTag.ahk
#Include RabbitI18n.ahk
#Include RabbitKeyCapture.ahk
#Include RabbitSuspendHotkey.ahk

class RabbitHotkeyRecorder extends RabbitKeyCapture {
    visible := false
    current := ""

    __New(owner, x, y, on_change, suspension := 0) {
        super.__New(suspension, RabbitSuspendHotkey)
        this.x := x
        this.on_change := on_change
        this.edit := owner.AddEdit(Format("x{} y{} w278 r1 -Multi ReadOnly Disabled Hidden", x, y))
        this.tag := RabbitHotkeyTag(owner, x, y, (*) => this.Toggle(), (*) => this.Commit(""))
        this.record := owner.AddButton(Format("x{} y{} w88 h28 Hidden", x + 284, y))
        this.record.OnEvent("Click", (*) => this.Toggle())
        this.record.OnEvent("LoseFocus", (*) => this.Cancel())
        this.Refresh()
    }

    Value {
        get => this.current
        set {
            this.Cancel()
            this.current := value
            this.Refresh()
        }
    }

    SetVisible(visible) {
        this.visible := visible
        if !visible {
            this.Cancel()
        }
        this.record.Visible := visible
        this.ShowPreview(this.hook || this.current = "")
    }

    ShowPreview(show) {
        this.edit.Visible := this.visible && show
        this.tag.SetVisible(this.visible && !show)
    }

    Refresh() {
        this.record.Text := RabbitI18n.Text(this.current != "" ? "controls.hotkey_again" : "controls.hotkey_record")
        if this.current != "" {
            local width := this.tag.SetKey(this.current)
            this.tag.Place(this.x, Min(width, 278 - RabbitHotkeyTag.REMOVE_WIDTH))
        } else {
            this.edit.Value := RabbitI18n.Text("controls.hotkey_empty")
        }
        this.ShowPreview(this.current = "")
    }

    BeginPreview() {
        this.ShowPreview(true)
        super.BeginPreview()
    }

    Commit(combo) {
        this.Cancel()
        if combo !== this.current {
            this.Value := combo
            this.on_change.Call()
        }
    }

    Dispose() {
        this.Cancel()
        this.on_change := 0
        this.suspension := 0
    }
}
