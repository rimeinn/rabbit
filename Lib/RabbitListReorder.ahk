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

#Include RabbitDrag.ahk

; The owner moves its selected model item once, through its existing button
; handler. An optional row provider maps visible rows to movable positions.
class RabbitListReorder {
    static Attach(ctrl, move, rows := 0, enabled := 0) {
        local reorder := RabbitListReorder(move, rows)
        reorder.enabled := enabled
        if ctrl.Type = "ListView" {
            ctrl.OnNotify(-109, reorder.BeginView.Bind(reorder)) ; LVN_BEGINDRAG
        } else {
            RabbitDrag.Attach(ctrl, reorder.BeginBox.Bind(reorder))
        }
    }

    __New(move, rows) {
        this.move := move
        this.rows := rows
        this.last_scroll := 0
    }

    BeginView(ctrl, header) {
        local row := NumGet(header, A_PtrSize * 3, "Int") + 1
        if row && row = ctrl.GetNext() && (!this.enabled || this.enabled.Call()) && (!this.rows || this.Index(row)) {
            this.Start(ctrl, row)
        }
    }

    BeginBox(ctrl, x, y) {
        local hit := SendMessage(0x1A9, 0, x | (y << 16), ctrl.Hwnd) ; LB_ITEMFROMPOINT
        local row := (hit & 0xFFFF) + 1
        if hit >> 16 || row > this.Count(ctrl) || y >= this.Bounds(ctrl, row).bottom {
            return false
        }
        ctrl.Focus()
        if ctrl.Value != row {
            ctrl.Choose(row)
            ; LB_SETCURSEL does not send the usual LBN_SELCHANGE notification.
            local id := DllCall("GetDlgCtrlID", "Ptr", ctrl.Hwnd)
            SendMessage(0x111, id | (1 << 16), ctrl.Hwnd, DllCall("GetParent", "Ptr", ctrl.Hwnd, "Ptr"))
        }
        this.Start(ctrl, row, (*) => 0)
        return true
    }

    Start(ctrl, row, click := 0) {
        RabbitDrag.Start(ctrl, this.Update.Bind(this, ctrl, row), this.Drop.Bind(this, ctrl, row), click)
    }

    Count(ctrl) {
        return ctrl.Type = "ListView" ? ctrl.GetCount() : SendMessage(0x18B, 0, 0, ctrl.Hwnd)
    }

    Bounds(ctrl, row) {
        local rect := Buffer(16, 0)
        if ctrl.Type = "ListView" {
            SendMessage(0x100E, row - 1, rect.Ptr, ctrl.Hwnd) ; LVM_GETITEMRECT
        } else {
            SendMessage(0x198, row - 1, rect.Ptr, ctrl.Hwnd) ; LB_GETITEMRECT
        }
        return {top: NumGet(rect, 4, "Int"), bottom: NumGet(rect, 12, "Int")}
    }

    Index(row) {
        local i, item
        if !this.rows {
            return row
        }
        for i, item in this.rows.Call() {
            if item = row {
                return i
            }
        }
        return 0
    }

    Update(ctrl, source, drag, x, y) {
        local rect := Buffer(16), count := this.Count(ctrl)
        DllCall("GetClientRect", "Ptr", ctrl.Hwnd, "Ptr", rect)
        local width := NumGet(rect, 8, "Int"), height := NumGet(rect, 12, "Int")
        if count < 2 || x < 0 || x >= width || y < 0 || y >= height {
            return 0
        }
        local view := ctrl.Type = "ListView"
        local first := SendMessage(view ? 0x1027 : 0x18E, 0, 0, ctrl.Hwnd) + 1
        local bounds := this.Bounds(ctrl, first), step := bounds.bottom - bounds.top
        if step < 1 || y < bounds.top {
            return 0
        }
        if A_TickCount - this.last_scroll >= 120 {
            local direction := y < bounds.top + 8 ? -1 : y >= height - 8 ? 1 : 0
            if direction {
                this.last_scroll := A_TickCount
                SendMessage(0x115, direction > 0 ? 1 : 0, 0, ctrl.Hwnd) ; WM_VSCROLL
                first := SendMessage(view ? 0x1027 : 0x18E, 0, 0, ctrl.Hwnd) + 1
                bounds := this.Bounds(ctrl, first)
            }
        }
        local slot := Min(count + 1, first + Floor((y - bounds.top) / step + 0.5))
        local target := this.Target(source, slot)
        if target {
            drag.Mark(0, Min(height - 2, Max(0, bounds.top + (slot - first) * step - 1)), width, 2)
        }
        return target
    }

    Target(source, slot) {
        local row, index := this.Index(source), target := slot
        if this.rows {
            target := 1
            for row in this.rows.Call() {
                target += row < slot
            }
        }
        target -= target > index
        return index && target != index ? target : 0
    }

    Drop(ctrl, source, target) {
        local selected := ctrl.Type = "ListView" ? ctrl.GetNext() : ctrl.Value
        local index := this.Index(source)
        if selected = source && index && target != index {
            this.move.Call(target - index)
        }
    }
}
