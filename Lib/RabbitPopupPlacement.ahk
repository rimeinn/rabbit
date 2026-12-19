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

#Include RabbitCaret.ahk
#Include RabbitMonitors.ahk

class RabbitPopupPlacement {
    static GAP := 4
    static DWMWA_EXTENDED_FRAME_BOUNDS := 9
    static GA_ROOT := 2
    static START_COMPANION_PROBE_DIP := 32

    static GetVisibleWindowBounds(hwnd) {
        local bounds := Rect()
        try {
            if DllCall(
                "dwmapi\DwmGetWindowAttribute",
                "Ptr",
                hwnd,
                "UInt",
                this.DWMWA_EXTENDED_FRAME_BOUNDS,
                "Ptr",
                bounds,
                "UInt",
                Rect.struct_size,
                "Int"
            ) = 0 {
                return bounds
            }
        }
        if DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", bounds, "Int") {
            return bounds
        }
        return 0
    }

    static GetActiveStartMenuInfo() {
        local start_menu := DllCall("GetForegroundWindow", "Ptr")
        local process_name, hmon, monitor_info, anchor_rect, usable
        if !start_menu {
            return 0
        }
        try {
            if WinGetClass(start_menu) !== "Windows.UI.Core.CoreWindow" {
                return 0
            }
            process_name := WinGetProcessName(start_menu)
        } catch TargetError, OSError {
            ; The window may disappear or its process may be inaccessible.
            return 0
        }
        if process_name != "StartMenuExperienceHost.exe" && process_name != "SearchHost.exe"
            && process_name != "SearchApp.exe" {
            return 0
        }
        if !WinActive(start_menu) || !(hmon := MonitorManage.MonitorFromWindow(start_menu))
            || !(monitor_info := MonitorManage.GetMonitorInfo(hmon)) {
            return 0
        }
        anchor_rect := this.GetVisibleWindowBounds(start_menu)
        usable := this.IsUsableAnchorRect(anchor_rect, monitor_info)
        if usable {
            anchor_rect := this.GetStartMenuBounds(start_menu, anchor_rect, monitor_info)
        }
        return {
            hwnd: start_menu,
            anchor_rect: anchor_rect,
            monitor_info: monitor_info,
            usable: usable
        }
    }

    static GetActiveStartMenuAnchor(use_caret_hook, find_caret := RabbitGetCaretPos) {
        local info := this.GetActiveStartMenuInfo()
        local x, y, w, h, caret := 0
        if !info {
            return 0
        }
        if !info.usable {
            return {
                mode: "top_left",
                x: info.monitor_info.work.left + this.GAP,
                y: info.monitor_info.work.top + this.GAP,
                monitor_info: info.monitor_info
            }
        }
        if find_caret.Call(&x, &y, &w, &h, use_caret_hook) {
            caret := { x: x, y: y, w: w, h: h }
        }
        return { mode: "start_menu", anchor_rect: info.anchor_rect, caret: caret, monitor_info: info.monitor_info }
    }

    static GetStartMenuBounds(hwnd, menu, monitor_info) {
        local work := monitor_info.work
        local dpi := 0
        try {
            dpi := DllCall("GetDpiForWindow", "Ptr", hwnd, "UInt")
        }
        ; Step past the frame gap and rounded corners without assuming a panel width.
        local inset := Ceil(this.START_COMPANION_PROBE_DIP * (dpi ? dpi : A_ScreenDPI) / 96)
        local x := menu.right + inset
        local y := (menu.top + menu.bottom) // 2
        local host, mid, right := work.right
        if x >= right || y < work.top || y >= work.bottom || menu.bottom - menu.top <= 2 * inset {
            return menu
        }
        host := this.WindowAtPoint(x, y)
        if !host || !this.IsStartCompanionHost(host)
            || this.WindowAtPoint(x, menu.top + inset) != host
            || this.WindowAtPoint(x, menu.bottom - inset) != host {
            return menu
        }

        ; During the opening animation the host can intercept the entire work area.
        if this.WindowAtPoint(right - 1, y) = host && this.WindowAtPoint(work.left, work.top) = host {
            return menu
        }
        ; Search owns the foreground HWND while Start draws the companion in a
        ; work-area-sized CoreWindow. Find its first non-hit pixel along the middle row.
        while right - x > 1 {
            mid := x + (right - x) // 2
            if this.WindowAtPoint(mid, y) = host {
                x := mid
            } else {
                right := mid
            }
        }
        return Rect(menu.left, menu.top, right, menu.bottom)
    }

    static WindowAtPoint(x, y) {
        local point := (x & 0xFFFFFFFF) | (y << 32)
        local hit := DllCall("WindowFromPoint", "Int64", point, "Ptr")
        return hit ? DllCall("GetAncestor", "Ptr", hit, "UInt", this.GA_ROOT, "Ptr") : 0
    }

    static IsStartCompanionHost(hwnd) {
        try {
            return WinGetClass(hwnd) == "Windows.UI.Core.CoreWindow"
                && WinGetProcessName(hwnd) = "StartMenuExperienceHost.exe"
        } catch TargetError, OSError {
            ; Start can close or hand off to Search during the query.
            return false
        }
    }

    static IsUsableAnchorRect(anchor, monitor_info) {
        local work
        if !anchor || !monitor_info {
            return false
        }
        work := monitor_info.work
        if anchor.right <= anchor.left || anchor.bottom <= anchor.top {
            return false
        }
        if anchor.right <= work.left || anchor.left >= work.right
            || anchor.bottom <= work.top || anchor.top >= work.bottom {
            return false
        }
        ; A full-work-area CoreWindow is a composition host, not the visible
        ; Start surface that can safely anchor a non-overlapping popup.
        return anchor.left > work.left || anchor.top > work.top
            || anchor.right < work.right || anchor.bottom < work.bottom
    }

    static GetWorkAreaAt(x, y) {
        local hmon := MonitorManage.MonitorFromPoint(
            Point(x, y),
            MONITOR_DEFAULTTONEAREST
        )
        return hmon ? MonitorManage.GetMonitorInfo(hmon) : 0
    }

    static PlaceBelowCaret(caret_x, caret_y, caret_w, caret_h, box_w, box_h, monitor_info, content_bottom?) {
        local x := caret_x + caret_w
        local lower_edge := caret_y + caret_h
        if IsSet(content_bottom) {
            lower_edge := Max(lower_edge, content_bottom)
        }
        local y := lower_edge + this.GAP
        local above := false
        if monitor_info && y + box_h > monitor_info.work.bottom {
            y := caret_y - this.GAP - box_h
            above := true
        }
        local position := this.ClampToWorkArea(x, y, box_w, box_h, monitor_info)
        position.above := above
        return position
    }

    static PlaceAtPoint(x, y, box_w, box_h, monitor_info) {
        return this.ClampToWorkArea(x, y, box_w, box_h, monitor_info)
    }

    static PlaceOutsideRect(anchor, box_w, box_h, monitor_info, caret := 0) {
        local work := monitor_info.work
        local gap := this.GAP
        local choices
        local best_choice := 0
        local choice
        local position
        local align_x := anchor.left
        local align_y := anchor.top
        local align_bottom := anchor.bottom
        if this.IsCaretInsideRect(caret, anchor) {
            align_x := caret.x
            align_y := caret.y
            align_bottom := caret.y
            ; Measure the top from the caret bottom and the bottom from its top.
            choices := [
                { side: "left", distance: caret.x - anchor.left },
                { side: "right", distance: anchor.right - caret.x },
                { side: "above", distance: caret.y + caret.h - anchor.top },
                { side: "below", distance: anchor.bottom - caret.y }
            ]
        } else {
            choices := [
                { side: "right", distance: 0 },
                { side: "left", distance: 1 },
                { side: "above", distance: 2 },
                { side: "below", distance: 3 }
            ]
        }

        for choice in choices {
            if !this.CanPlaceOutsideRect(choice.side, anchor, box_w, box_h, work) {
                continue
            }
            if !best_choice || choice.distance < best_choice.distance {
                best_choice := choice
            }
        }

        if !best_choice {
            position := this.PlaceAtPoint(work.left + gap, work.top + gap, box_w, box_h, monitor_info)
            position.side := "fallback"
            position.above := false
            return position
        }

        switch best_choice.side {
            case "right":
                position := this.PlaceBesideRect(
                    anchor.right + gap,
                    align_y,
                    align_bottom,
                    box_w,
                    box_h,
                    monitor_info
                )
                position.side := "right"
                return position
            case "left":
                position := this.PlaceBesideRect(
                    anchor.left - gap - box_w,
                    align_y,
                    align_bottom,
                    box_w,
                    box_h,
                    monitor_info
                )
                position.side := "left"
                return position
            case "above":
                position := this.ClampToWorkArea(
                    align_x,
                    anchor.top - gap - box_h,
                    box_w,
                    box_h,
                    monitor_info
                )
                position.side := "above"
                position.above := true
                return position
            case "below":
                position := this.ClampToWorkArea(
                    align_x,
                    anchor.bottom + gap,
                    box_w,
                    box_h,
                    monitor_info
                )
                position.side := "below"
                position.above := false
                return position
        }
    }

    static CanPlaceOutsideRect(side, anchor, box_w, box_h, work) {
        switch side {
            case "right":
                return work.right - anchor.right >= box_w + this.GAP
            case "left":
                return anchor.left - work.left >= box_w + this.GAP
            case "above":
                return anchor.top - work.top >= box_h + this.GAP
            case "below":
                return work.bottom - anchor.bottom >= box_h + this.GAP
        }
        return false
    }

    static IsCaretInsideRect(caret, anchor) {
        return caret
            && caret.x >= anchor.left && caret.x < anchor.right
            && caret.y >= anchor.top && caret.y < anchor.bottom
    }

    static PlaceBesideRect(x, align_y, align_bottom, box_w, box_h, monitor_info) {
        local work := monitor_info.work
        local y := align_y
        local above := false
        if y + box_h > work.bottom {
            ; Keep the lower edge at the caret y as a flow layout grows upward.
            y := Min(align_bottom, work.bottom) - box_h
            above := true
        }
        local position := this.ClampToWorkArea(x, y, box_w, box_h, monitor_info)
        position.above := above
        return position
    }

    static ClampToWorkArea(x, y, box_w, box_h, monitor_info) {
        local work
        if !monitor_info {
            return { x: x, y: y }
        }
        work := monitor_info.work
        x := Max(work.left, Min(x, work.right - box_w))
        y := Max(work.top, Min(y, work.bottom - box_h))
        return { x: x, y: y }
    }
}
