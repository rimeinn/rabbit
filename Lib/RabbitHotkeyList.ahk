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
#Include RabbitDrag.ahk
#Include RabbitHotkeyEntry.ahk
#Include RabbitHotkeyListDialog.ahk
#Include RabbitI18n.ahk
#Include RabbitHotkeyTag.ahk

class RabbitHotkeyList {
    visible := false
    shown := 0
    overflow := false
    items := []
    current := ""
    editing := false

    __New(owner, x, y, status, on_change) {
        this.owner := owner
        this.x := x
        this.on_change := on_change
        this.tags := []
        ; Six minimum-width tags fit. Keep a seventh pair for the clipped preview.
        Loop 7 {
            local tag := RabbitHotkeyTag(owner, x, y, this.EditItem.Bind(this, A_Index),
                this.RemoveItem.Bind(this, A_Index))
            this.tags.Push(tag)
            RabbitDrag.Attach(tag.button, this.BeginDrag.Bind(this, A_Index))
        }
        this.more := owner.AddButton(Format("x{} y{} w40 h27 Hidden", x + 390, y), "+")
        this.more.OnEvent("Click", (*) => this.overflow ? this.Manage() : this.EditItem(0))
        this.entry := RabbitHotkeyEntry(owner, x, y, this.EndEdit.Bind(this), status)
    }

    Value {
        get => this.current
        set {
            if this.editing {
                this.entry.Hide()
                this.editing := false
            }
            this.current := value
            this.items := []
            local key
            for key in StrSplit(value, ",") {
                if Trim(key) != "" {
                    this.items.Push(Trim(key))
                }
            }
            this.Layout()
        }
    }

    SetVisible(visible) {
        if !visible && this.editing {
            this.entry.Hide()
            this.editing := false
        }
        this.visible := visible
        this.Layout()
    }

    ReservePreview(widths, remaining, &gap) {
        local preferred := 52, minimum := 42, i, width, widest := 1
        if remaining >= preferred || !widths.Length {
            return remaining
        }
        ; Compact the gaps and padding before shortening any earlier shortcut.
        remaining += widths.Length * (gap - 2)
        gap := 2
        local padding := Min(8, Max(0, Ceil((preferred - remaining) / widths.Length)))
        for i, width in widths {
            widths[i] -= padding
            remaining += padding
            if widths[i] > widths[widest] {
                widest := i
            }
        }
        if remaining < minimum {
            widths[widest] -= minimum - remaining
            remaining := minimum
        }
        return remaining
    }

    Layout() {
        local widths := [], used := 0, gap := 6, available := 384
        local i, tag, width, left := this.x, remove_width := RabbitHotkeyTag.REMOVE_WIDTH
        this.overflow := false
        for i, tag in this.tags {
            if i > this.items.Length {
                break
            }
            width := tag.SetKey(this.items[i])
            if used + width + remove_width > available {
                this.overflow := true
                widths.Push(this.ReservePreview(widths, available - used - remove_width, &gap))
                break
            }
            widths.Push(width)
            used += width + remove_width + gap
        }
        this.shown := widths.Length
        for i, tag in this.tags {
            if i <= this.shown {
                tag.Place(left, widths[i], this.overflow && i = this.shown)
                left += widths[i] + remove_width + gap
            }
            tag.SetVisible(this.visible && !this.editing && i <= this.shown)
        }
        this.more.Move(this.x + (this.items.Length ? 390 : 0), , this.items.Length ? 40 : 128)
        this.more.Text := this.items.Length ? (this.overflow ? "…" : "+") : RabbitI18n.Text("controls.hotkey_add")
        this.more.Visible := this.visible && !this.editing
        RabbitConfigToolTip.Attach(this.more, this.overflow
            ? RabbitI18n.Text("controls.hotkey_more", Map("count", this.items.Length - this.shown + 1))
            : RabbitI18n.Text("controls.add"))
    }

    EditItem(row, *) {
        this.editing := true
        this.Layout()
        this.entry.Start(this.items, row)
    }

    EndEdit(draft, *) {
        this.editing := false
        if !draft || !this.ApplyItems(draft) {
            this.Layout()
        }
    }

    RemoveItem(row, *) {
        local draft := this.items.Clone()
        draft.RemoveAt(row)
        this.ApplyItems(draft)
    }

    Manage() {
        local dialog := RabbitHotkeyListDialog(this.owner, this.items, this.shown,
            this.owner.window_theme.dark_mode_reader)
        local result := dialog.ShowModal()
        if result && this.owner {
            this.ApplyItems(result)
        }
    }

    ApplyItems(draft) {
        local i, key, text := "", changed := draft.Length != this.items.Length
        for i, key in draft {
            text .= (i > 1 ? ", " : "") . key
            changed := changed || key !== this.items[i]
        }
        if changed {
            this.Value := text
            this.on_change.Call()
        }
        return changed
    }

    BeginDrag(row, ctrl, *) {
        ctrl.Focus()
        RabbitDrag.Start(ctrl, this.TrackDrag.Bind(this, row), this.MoveItem.Bind(this, row),
            this.EditItem.Bind(this, row))
        return true
    }

    TrackDrag(row, drag, x, y) {
        local rect := Buffer(16), i, left, right, target := 0, edge := 0
        DllCall("GetClientRect", "Ptr", drag.hwnd, "Ptr", rect)
        local height := NumGet(rect, 12, "Int")
        if y < 0 || y >= height {
            return 0
        }
        Loop this.shown {
            i := A_Index
            DllCall("GetWindowRect", "Ptr", this.tags[i].button.Hwnd, "Ptr", rect)
            DllCall("MapWindowPoints", "Ptr", 0, "Ptr", drag.hwnd, "Ptr", rect, "UInt", 2)
            left := NumGet(rect, 0, "Int")
            DllCall("GetWindowRect", "Ptr", this.tags[i].remove.Hwnd, "Ptr", rect)
            DllCall("MapWindowPoints", "Ptr", 0, "Ptr", drag.hwnd, "Ptr", rect, "UInt", 2)
            right := NumGet(rect, 8, "Int")
            if i = 1 && x < left {
                return 0
            }
            if x < (left + right) / 2 {
                edge := left
                break
            }
            edge := right
            target := i
        }
        if x > right + 6 {
            return 0
        }
        target += target < row
        if target != row {
            drag.Mark(edge, 0, 2, height)
            return target
        }
        return 0
    }

    MoveItem(from, to) {
        local draft := this.items.Clone()
        draft.InsertAt(to, draft.RemoveAt(from))
        this.ApplyItems(draft)
    }

    Dispose() {
        this.entry.Dispose()
        this.owner := this.on_change := 0
    }
}
