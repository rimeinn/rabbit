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

; Only the active gesture owns capture and a marker. ListViews supply their
; own drag threshold via LVN_BEGINDRAG. Other controls start on mouse down.
class RabbitDrag {
    static active := 0

    static Attach(control, start) {
        static installed := false
        if !installed {
            OnMessage(0x201, this.OnDown.Bind(this)) ; WM_LBUTTONDOWN
            OnMessage(0x2, this.OnDestroy.Bind(this)) ; WM_DESTROY
            installed := true
        }
        control.DefineProp("BeginRabbitDrag", {Call: start})
    }

    static OnDown(w_param, l_param, msg, hwnd) {
        local ctrl := GuiCtrlFromHwnd(hwnd)
        if ctrl && HasMethod(ctrl, "BeginRabbitDrag") && ctrl.BeginRabbitDrag(l_param & 0xFFFF, l_param >> 16) {
            return 0
        }
    }

    static OnDestroy(w_param, l_param, msg, hwnd) {
        local ctrl := GuiCtrlFromHwnd(hwnd)
        if ctrl && ctrl.HasOwnProp("BeginRabbitDrag") {
            ctrl.DeleteProp("BeginRabbitDrag")
        }
    }

    static Start(ctrl, update, finish, click := 0) {
        if this.active {
            this.active.Stop()
        }
        this.active := RabbitDrag(ctrl, update, finish, click)
    }

    __New(ctrl, update, finish, click) {
        this.hwnd := ctrl.Hwnd
        this.root := DllCall("GetAncestor", "Ptr", this.hwnd, "UInt", 2, "Ptr")
        this.update := update
        this.finish := finish
        this.click := click
        this.dragging := !click
        this.marker := 0
        this.origin := this.Point()
        this.tick := this.Track.Bind(this)
        this.release := this.OnRelease.Bind(this)
        this.key_down := this.KeyDown.Bind(this)
        DllCall("SetCapture", "Ptr", this.hwnd, "Ptr")
        OnMessage(0x202, this.release) ; WM_LBUTTONUP
        OnMessage(0x100, this.key_down, -1)
        SetTimer(this.tick, 16)
    }

    Point() {
        local pt := Buffer(8)
        DllCall("GetCursorPos", "Ptr", pt)
        DllCall("ScreenToClient", "Ptr", this.hwnd, "Ptr", pt)
        return {x: NumGet(pt, 0, "Int"), y: NumGet(pt, 4, "Int")}
    }

    KeyDown(vk, *) {
        if vk = 0x1B {
            this.Stop()
            return 0
        }
    }

    OnRelease(w_param, l_param, msg, hwnd) {
        if hwnd = this.hwnd {
            this.Track(true)
            return 0
        }
    }

    Track(drop := false) {
        if RabbitDrag.active != this {
            return
        }
        if DllCall("GetCapture", "Ptr") != this.hwnd || !DllCall("IsWindowVisible", "Ptr", this.hwnd)
            || !WinActive("ahk_id " . this.root) || GetKeyState("Escape", "P") {
            this.Stop()
            return
        }
        local pt := this.Point(), target := 0
        try {
            if !this.dragging && (Abs(pt.x - this.origin.x) >= SysGet(68) || Abs(pt.y - this.origin.y) >= SysGet(69)) {
                this.dragging := true
            }
            if this.dragging {
                target := this.update.Call(this, pt.x, pt.y)
                if !target && this.marker && this.position != "" {
                    this.marker.Hide()
                    this.position := ""
                }
            }
        } catch {
            this.Stop()
            throw
        }
        if drop {
            this.Stop()
            if !this.dragging {
                this.click.Call()
            } else if target {
                this.finish.Call(target)
            }
        }
    }

    Mark(x, y, width, height) {
        local pt := Buffer(8)
        NumPut("Int", x, "Int", y, pt)
        DllCall("ClientToScreen", "Ptr", this.hwnd, "Ptr", pt)
        if !this.marker {
            this.marker := Gui("-Caption -DPIScale +ToolWindow +E0x08000020 +Owner" . this.root)
            this.marker.BackColor := "1683DA"
            this.position := ""
        }
        local position := Format("NA x{} y{} w{} h{}", NumGet(pt, 0, "Int"), NumGet(pt, 4, "Int"), width, height)
        if this.position != position {
            this.marker.Show(position)
            this.position := position
        }
    }

    Stop() {
        if RabbitDrag.active != this {
            return
        }
        RabbitDrag.active := 0
        SetTimer(this.tick, 0)
        OnMessage(0x202, this.release, 0)
        OnMessage(0x100, this.key_down, 0)
        this.tick := this.release := this.key_down := 0
        if DllCall("GetCapture", "Ptr") = this.hwnd {
            DllCall("ReleaseCapture")
        }
        if this.marker {
            this.marker.Destroy()
        }
    }
}
