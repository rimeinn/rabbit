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

#Include RabbitHotkeyEntry.ahk
#Include RabbitI18n.ahk
#Include RabbitListReorder.ahk
#Include RabbitModalDialog.ahk
#Include RabbitRimeHotkey.ahk
#Include RabbitWindowTheme.ahk
#Include RabbitUIStyle.ahk

class RabbitHotkeyListDialog extends RabbitModalDialog {
    restore_owner := false

    __New(owner, items, selected := 1, dark_mode_reader := RabbitIsUserDarkMode) {
        super.__New(owner, RabbitI18n.Text("controls.hotkey_manage"), "w470 h324", RabbitWindowThemeController)
        this.items := items.Clone()
        this.list := this.AddListBox("x20 y18 w328 h188 -Multi")
        RabbitListReorder.Attach(this.list, this.MoveItem.Bind(this))
        this.list.OnEvent("DoubleClick", (*) => this.StartEdit(this.list.Value))
        this.add_button := this.AddButton("x358 y18 w92 h30", RabbitI18n.Text("controls.add"))
        this.edit_button := this.AddButton("x358 y54 w92 h30", RabbitI18n.Text("controls.edit"))
        this.remove_button := this.AddButton("x358 y90 w92 h30", RabbitI18n.Text("controls.delete"))
        this.up := this.AddButton("x358 y136 w92 h30", RabbitI18n.Text("controls.move_up"))
        this.down := this.AddButton("x358 y172 w92 h30", RabbitI18n.Text("controls.move_down"))
        this.add_button.OnEvent("Click", (*) => this.StartEdit(0))
        this.edit_button.OnEvent("Click", (*) => this.StartEdit(this.list.Value))
        this.remove_button.OnEvent("Click", (*) => this.DeleteItem())
        this.up.OnEvent("Click", (*) => this.MoveItem(-1))
        this.down.OnEvent("Click", (*) => this.MoveItem(1))
        this.list.OnEvent("Change", (*) => this.UpdateButtons())
        this.status := this.AddText("x20 y214 w430 h42", "")
        this.AddDialogButtons("x282 y272 w80", "x370 y272 w80", (*) => this.Accept())
        this.entry := RabbitHotkeyEntry(this, 20, 272, this.EndEdit.Bind(this), this.status)
        this.Refresh(selected)
        this.window_theme := RabbitWindowThemeController(this, dark_mode_reader)
        this.window_theme.RegisterMuted(this.status)
        this.window_theme.Register()
    }

    ShowModal() {
        this.restore_owner := DllCall("IsWindowEnabled", "Ptr", this.owner_window.Hwnd)
        if this.restore_owner {
            this.owner_window.Opt("+Disabled")
        }
        return super.ShowModal()
    }

    UpdateButtons() {
        local row := this.list.Value
        this.edit_button.Enabled := this.remove_button.Enabled := !!row
        this.up.Enabled := row > 1
        this.down.Enabled := row && row < this.items.Length
    }

    Refresh(selected) {
        local labels := [], value
        for value in this.items {
            labels.Push(RabbitRimeHotkey.Display(value))
        }
        this.list.Delete()
        this.list.Add(labels)
        if labels.Length {
            this.list.Choose(Min(Max(1, selected), labels.Length))
        }
        this.UpdateButtons()
        this.status.Text := RabbitI18n.Text("controls.hotkey_sort")
    }

    StartEdit(row) {
        local control
        for control in [this.list, this.add_button, this.edit_button, this.remove_button, this.up, this.down] {
            control.Enabled := false
        }
        this.save_button.Visible := this.cancel_button.Visible := false
        this.save_button.Enabled := false
        this.entry.Start(this.items, row)
    }

    EndEdit(draft, row) {
        if draft {
            this.items := draft
        }
        this.list.Enabled := this.add_button.Enabled := this.save_button.Enabled := true
        this.save_button.Visible := this.cancel_button.Visible := true
        this.Refresh(draft ? row : this.list.Value)
        this.list.Focus()
    }

    DeleteItem() {
        local row := this.list.Value
        if row {
            this.items.RemoveAt(row)
            this.Refresh(row)
        }
    }

    MoveItem(offset) {
        local row := this.list.Value, target := row + offset
        if row && target >= 1 && target <= this.items.Length {
            this.items.InsertAt(target, this.items.RemoveAt(row))
            this.Refresh(target)
        }
    }

    Accept() {
        this.result := this.items.Clone()
        this.Dispose()
    }

    Dispose() {
        if !this.disposed {
            this.entry.Dispose()
            if this.restore_owner {
                try this.owner_window.Opt("-Disabled")
            }
            super.Dispose()
        }
    }
}
