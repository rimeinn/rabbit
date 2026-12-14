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

#Include RabbitConfigToolTip.ahk
#Include RabbitI18n.ahk
#Include RabbitRimeHotkey.ahk

; The label and its remove button share a single row in both shortcut editors.
class RabbitHotkeyTag {
    static REMOVE_WIDTH := 22

    __New(owner, x, y, on_edit, on_remove) {
        this.button := owner.AddButton(Format("x{} y{} w36 h27 Hidden", x, y))
        this.remove := owner.AddButton(Format("x{} y{} w{} h27 Hidden", x, y, RabbitHotkeyTag.REMOVE_WIDTH), "×")
        this.button.OnEvent("Click", on_edit)
        this.remove.OnEvent("Click", on_remove)
        RabbitConfigToolTip.Attach(this.remove, RabbitI18n.Text("controls.delete"))
    }

    SetVisible(visible) {
        this.button.Visible := this.remove.Visible := visible
    }

    Measure(label, limit := 0, &fit := 0) {
        local hwnd := this.button.Hwnd, dc := DllCall("GetDC", "Ptr", hwnd, "Ptr")
        local font := SendMessage(0x31, 0, 0, hwnd) ; WM_GETFONT
        local previous := DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", font, "Ptr")
        local size := Buffer(8, 0)
        try {
            DllCall("gdi32\GetTextExtentExPointW", "Ptr", dc, "Str", label, "Int", StrLen(label),
                "Int", Floor(limit * A_ScreenDPI / 96), "Int*", &fit, "Ptr", 0, "Ptr", size)
            return Ceil(NumGet(size, 0, "Int") * 96 / A_ScreenDPI)
        } finally {
            DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", previous)
            DllCall("ReleaseDC", "Ptr", hwnd, "Ptr", dc)
        }
    }

    SetKey(key) {
        this.label := RabbitRimeHotkey.Display(key)
        this.text_width := this.Measure(this.label)
        RabbitConfigToolTip.Attach(this.button, key)
        return Max(36, this.text_width + 18)
    }

    Place(x, width, partial := false) {
        local label := this.label, fit := 0
        if partial || this.text_width + 10 > width {
            this.Measure(label, Max(0, width - 12 - this.Measure("…")), &fit)
            label := RTrim(SubStr(label, 1, Max(1, fit))) . "…"
        }
        this.button.Text := StrReplace(label, "&", "&&")
        this.button.Move(x, , width)
        this.remove.Move(x + width)
    }
}
