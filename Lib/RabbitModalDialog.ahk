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
 */

#Include RabbitDialogPlacement.ahk
#Include RabbitI18n.ahk
#Include RabbitWindowTheme.ahk

; Fixed-size editors own their controls and validation. The dialog owns the
; window, close events and the lifetime of the registered theme controller.
class RabbitModalDialog extends Gui {
    __New(owner, title, size, theme_factory) {
        local dark_mode := HasMethod(theme_factory, "Prepare") && theme_factory.Prepare()
        super.__New("+Owner" . owner.Hwnd . " -MinimizeBox -MaximizeBox", title, this)
        this.owner_window := owner
        this.dialog_size := size
        this.initial_dark_mode := dark_mode
        this.window_theme := 0
        this.result := 0
        this.disposed := false
        this.MarginX := 20
        this.MarginY := 18
        if dark_mode {
            this.BackColor := RabbitWindowThemeController.DARK_BACKGROUND
        }
        this.SetFont("s10" . (dark_mode ? " c" . RabbitWindowThemeController.DARK_TEXT : ""), "Microsoft YaHei UI")
        this.OnEvent("Close", (*) => this.Dispose())
        this.OnEvent("Escape", (*) => this.Dispose())
    }

    AddDialogButtons(save_position, cancel_position, on_save) {
        this.save_button := this.AddButton(save_position . " h32 Default +0x2000", RabbitI18n.Text("common.ok"))
        this.save_button.OnEvent("Click", on_save)
        this.cancel_button := this.AddButton(cancel_position . " h32 +0x2000", RabbitI18n.Text("common.cancel"))
        this.cancel_button.OnEvent("Click", (*) => this.Dispose())
    }

    ShowModal() {
        local hwnd
        try {
            hwnd := this.Hwnd
            RabbitDialogPlacement.ShowOnOwnerMonitor(this, this.owner_window.Hwnd, this.dialog_size)
            WinWaitClose("ahk_id " . hwnd)
            return this.result
        } finally {
            ; Destroying an owner can bypass the editor's Close event.
            this.Dispose()
        }
    }

    Dispose() {
        if this.disposed {
            return
        }
        this.disposed := true
        try {
            if this.window_theme {
                this.window_theme.Dispose()
            }
        } finally {
            this.window_theme := 0
            try this.Destroy()
        }
    }
}
