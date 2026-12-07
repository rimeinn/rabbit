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

#Include RabbitCommon.ahk
#Include RabbitIcon.ahk
#Include RabbitUIStyle.ahk

class RabbitWindowThemeController {
    static DARK_BACKGROUND := "202020"
    static DARK_SURFACE := "2B2B2B"
    static DARK_TEXT := "F0F0F0"
    static DARK_MUTED_TEXT := "A0A0A0"
    static DARK_ERROR_TEXT := "FF8080"
    static LIGHT_LINK_TEXT := "0067C0"
    static DARK_LINK_TEXT := "4CC2FF"

    static Prepare() {
        ; Native common controls select their dark resources when they are created.
        local dark_mode := RabbitIsUserDarkMode()
        RabbitWindowThemeNative.SetPreferredAppMode(dark_mode)
        return dark_mode
    }

    __New(window, dark_mode_reader := RabbitIsUserDarkMode, native_api := RabbitWindowThemeNative) {
        this.window := window
        this.dark_mode_reader := dark_mode_reader
        this.native := native_api
        this.roles := Map()
        this.applied_roles := Map()
        this.combo_list_hwnds := Map()
        this.dark_mode := false
        this.registered := false
        this.list_brush := 0
        this.command_callback := this.OnCommand.Bind(this)
        this.static_color_callback := this.OnCtlColorStatic.Bind(this)
        this.list_color_callback := this.OnCtlColorListBox.Bind(this)
    }

    RegisterMuted(controls*) {
        for control in controls {
            this.roles[control.Hwnd] := "muted"
        }
    }

    RegisterError(controls*) {
        for control in controls {
            this.roles[control.Hwnd] := "error"
        }
    }

    RegisterSurface(controls*) {
        for control in controls {
            this.roles[control.Hwnd] := "surface"
        }
    }

    RegisterLink(controls*) {
        for control in controls {
            this.roles[control.Hwnd] := "link"
        }
    }

    Register() {
        if this.registered {
            return
        }
        RabbitIcon.SetWindowIcons(this.window.Hwnd)
        ; Keep one theme for the window lifetime; reopening follows a later system theme change.
        OnMessage(WM_COMMAND, this.command_callback)
        OnMessage(WM_CTLCOLORSTATIC, this.static_color_callback)
        OnMessage(WM_CTLCOLORLISTBOX, this.list_color_callback)
        this.registered := true
        this.Apply()
    }

    Dispose() {
        if this.registered {
            OnMessage(WM_COMMAND, this.command_callback, 0)
            OnMessage(WM_CTLCOLORSTATIC, this.static_color_callback, 0)
            OnMessage(WM_CTLCOLORLISTBOX, this.list_color_callback, 0)
        }
        if this.list_brush {
            this.native.DeleteObject(this.list_brush)
            this.list_brush := 0
        }
        this.combo_list_hwnds.Clear()
        this.applied_roles.Clear()
        this.registered := false
    }

    OnCommand(w_param, l_param, msg, hwnd) {
        static CBN_DROPDOWN := 7
        local list_hwnd
        if hwnd != this.window.Hwnd || ((w_param >> 16) & 0xFFFF) != CBN_DROPDOWN {
            return
        }
        if (list_hwnd := this.native.ApplyComboBoxList(l_param, this.dark_mode)) {
            this.combo_list_hwnds[list_hwnd] := true
        }
    }

    OnCtlColorListBox(w_param, l_param, msg, hwnd) {
        if hwnd != this.window.Hwnd || !this.dark_mode || !this.list_brush
            || !this.combo_list_hwnds.Has(l_param) {
            return
        }
        this.native.SetListBoxColors(w_param, 0x00F0F0F0, 0x002B2B2B)
        return this.list_brush
    }

    OnCtlColorStatic(w_param, l_param, msg, hwnd) {
        if hwnd != this.window.Hwnd || this.roles.Get(l_param, "") != "link" {
            return
        }
        this.native.SetLinkColors(
            w_param,
            this.dark_mode
                ? 0x00FFC24C
                : 0x00C06700
        )
    }

    ApplyNewControls() {
        if !this.registered {
            return
        }
        local dark_mode := !!this.dark_mode_reader.Call()
        if dark_mode != this.dark_mode {
            this.Apply(dark_mode)
        } else {
            this.UpdateControls()
        }
    }

    Apply(dark_mode := unset) {
        this.dark_mode := dark_mode ?? !!this.dark_mode_reader.Call()
        if this.dark_mode && !this.list_brush {
            this.list_brush := this.native.CreateSolidBrush(0x002B2B2B)
        }
        this.native.SetPreferredAppMode(this.dark_mode)
        this.native.ApplyWindow(this.window.Hwnd, this.dark_mode)
        ; Reassigning a light Gui background after creation breaks transparent Text backgrounds in AutoHotkey.
        if this.dark_mode {
            this.window.BackColor := RabbitWindowThemeController.DARK_BACKGROUND
        }
        this.applied_roles.Clear()
        this.UpdateControls()
        this.native.Redraw(this.window.Hwnd)
    }

    UpdateControls() {
        local control, hwnd, role
        ; Lazy tabs may insert controls anywhere. Revisit an existing control
        ; only if its semantic role changed since the last successful update.
        for hwnd, control in this.window {
            role := this.roles.Get(hwnd, "normal")
            if this.applied_roles.Get(control, "") != role {
                this.ApplyControl(control, this.dark_mode, role)
                this.applied_roles[control] := role
            }
        }
    }

    ApplyControl(control, dark_mode, role) {
        local background, color
        color := this.ControlTextColor(control.Type, role, dark_mode)
        if role = "link" {
            this.native.SetLinkDefaultColors(control.Hwnd)
        }
        if !dark_mode {
            if role = "muted" || role = "error" || role = "link" {
                control.SetFont("c" . color)
            }
            return
        }
        background := RabbitWindowThemeController.DARK_SURFACE
        this.native.ApplyControl(control.Hwnd, control.Type, dark_mode)
        ; AutoHotkey rejects SetFont for Progress controls.  They still need
        ; the native dark theme above, but do not render text of their own.
        if control.Type != "Progress" {
            control.SetFont("c" . color)
        }

        if role = "surface" {
            control.Opt("Background" . background)
        } else {
            switch control.Type {
                case "Edit", "ListBox", "ListView", "ComboBox", "DDL":
                    control.Opt("Background" . background)
                case "Tab3":
                    control.Opt("Background" . RabbitWindowThemeController.DARK_BACKGROUND)
            }
        }
    }

    ControlTextColor(control_type, role, dark_mode) {
        if !dark_mode {
            switch role {
                case "muted":
                    return "Gray"
                case "error":
                    return "Red"
                case "link":
                    return RabbitWindowThemeController.LIGHT_LINK_TEXT
                default:
                    return "Default"
            }
        }
        switch role {
            case "muted":
                return RabbitWindowThemeController.DARK_MUTED_TEXT
            case "error":
                return RabbitWindowThemeController.DARK_ERROR_TEXT
            case "link":
                return RabbitWindowThemeController.DARK_LINK_TEXT
            default:
                return RabbitWindowThemeController.DARK_TEXT
        }
    }
}

class RabbitWindowThemeNative {
    static SetPreferredAppMode(dark_mode) {
        local proc
        if (proc := this.GetUxThemeProc(135)) {
            DllCall(proc, "Int", dark_mode ? 1 : 0, "Int")
        }
        if (proc := this.GetUxThemeProc(104)) {
            DllCall(proc)
        }
        if (proc := this.GetUxThemeProc(136)) {
            DllCall(proc)
        }
    }

    static ApplyWindow(hwnd, dark_mode) {
        local caption_color, result, text_color
        this.AllowDarkModeForWindow(hwnd, dark_mode)
        if dark_mode {
            DllCall("UxTheme\SetWindowTheme", "Ptr", hwnd, "WStr", "DarkMode_Explorer", "Ptr", 0)
        } else {
            DllCall("UxTheme\SetWindowTheme", "Ptr", hwnd, "Ptr", 0, "Ptr", 0)
        }
        try {
            result := DllCall(
                "Dwmapi\DwmSetWindowAttribute",
                "Ptr",
                hwnd,
                "UInt",
                20,
                "Int*",
                dark_mode,
                "UInt",
                4,
                "Int"
            )
            if result < 0 {
                DllCall(
                    "Dwmapi\DwmSetWindowAttribute",
                    "Ptr",
                    hwnd,
                    "UInt",
                    19,
                    "Int*",
                    dark_mode,
                    "UInt",
                    4,
                    "Int"
                )
            }
            caption_color := dark_mode ? 0x202020 : 0xFFFFFFFF
            text_color := dark_mode ? 0xF0F0F0 : 0xFFFFFFFF
            DllCall(
                "Dwmapi\DwmSetWindowAttribute",
                "Ptr",
                hwnd,
                "UInt",
                35,
                "UInt*",
                caption_color,
                "UInt",
                4,
                "Int"
            )
            DllCall(
                "Dwmapi\DwmSetWindowAttribute",
                "Ptr",
                hwnd,
                "UInt",
                36,
                "UInt*",
                text_color,
                "UInt",
                4,
                "Int"
            )
        }
    }

    static ApplyControl(hwnd, control_type, dark_mode) {
        local theme
        this.AllowDarkModeForWindow(hwnd, dark_mode)
        if dark_mode {
            if control_type = "Text" || control_type = "Link" || control_type = "GroupBox"
                || control_type = "Tab3" {
                DllCall("UxTheme\SetWindowTheme", "Ptr", hwnd, "WStr", "", "WStr", "")
                DllCall("User32\SendMessageW", "Ptr", hwnd, "UInt", WM_THEMECHANGED, "Ptr", 0, "Ptr", 0)
                return
            }
            theme := control_type = "Edit" || control_type = "ComboBox" || control_type = "DDL"
                ? "DarkMode_CFD"
                : "DarkMode_Explorer"
            DllCall("UxTheme\SetWindowTheme", "Ptr", hwnd, "WStr", theme, "Ptr", 0)
            if control_type = "ComboBox" || control_type = "DDL" {
                this.ApplyComboBoxList(hwnd, true)
            }
        } else {
            DllCall("UxTheme\SetWindowTheme", "Ptr", hwnd, "Ptr", 0, "Ptr", 0)
        }
        DllCall("User32\SendMessageW", "Ptr", hwnd, "UInt", WM_THEMECHANGED, "Ptr", 0, "Ptr", 0)
    }

    static ApplyComboBoxList(combo_hwnd, dark_mode) {
        local list_hwnd := this.GetComboBoxListHwnd(combo_hwnd)
        if !list_hwnd {
            return 0
        }
        this.AllowDarkModeForWindow(list_hwnd, dark_mode)
        if dark_mode {
            DllCall("UxTheme\SetWindowTheme", "Ptr", list_hwnd, "WStr", "DarkMode_Explorer", "Ptr", 0)
        } else {
            DllCall("UxTheme\SetWindowTheme", "Ptr", list_hwnd, "Ptr", 0, "Ptr", 0)
        }
        DllCall("User32\SendMessageW", "Ptr", list_hwnd, "UInt", WM_THEMECHANGED, "Ptr", 0, "Ptr", 0)
        return list_hwnd
    }

    static GetComboBoxListHwnd(combo_hwnd) {
        local info := Buffer(40 + A_PtrSize * 3, 0)
        NumPut("UInt", info.Size, info)
        if !DllCall("User32\GetComboBoxInfo", "Ptr", combo_hwnd, "Ptr", info, "Int") {
            return 0
        }
        return NumGet(info, 40 + A_PtrSize * 2, "Ptr")
    }

    static CreateSolidBrush(color) {
        return DllCall("Gdi32\CreateSolidBrush", "UInt", color, "Ptr")
    }

    static DeleteObject(handle) {
        return DllCall("Gdi32\DeleteObject", "Ptr", handle, "Int")
    }

    static SetListBoxColors(hdc, text_color, background_color) {
        DllCall("Gdi32\SetTextColor", "Ptr", hdc, "UInt", text_color, "UInt")
        DllCall("Gdi32\SetBkColor", "Ptr", hdc, "UInt", background_color, "UInt")
    }

    static SetLinkColors(hdc, text_color) {
        DllCall("Gdi32\SetTextColor", "Ptr", hdc, "UInt", text_color, "UInt")
        DllCall("Gdi32\SetBkMode", "Ptr", hdc, "Int", 1, "Int")
    }

    static SetLinkDefaultColors(hwnd) {
        static LM_SETITEM := 0x0702
        static LIF_ITEMINDEX := 0x00000001
        static LIF_STATE := 0x00000002
        static LIS_DEFAULTCOLORS := 0x00000010
        local item := Buffer(4280, 0)
        NumPut("UInt", LIF_ITEMINDEX | LIF_STATE, item, 0)
        NumPut("Int", 0, item, 4)
        NumPut("UInt", LIS_DEFAULTCOLORS, item, 8)
        NumPut("UInt", LIS_DEFAULTCOLORS, item, 12)
        return DllCall(
            "User32\SendMessageW",
            "Ptr",
            hwnd,
            "UInt",
            LM_SETITEM,
            "Ptr",
            0,
            "Ptr",
            item,
            "Ptr"
        )
    }

    static AllowDarkModeForWindow(hwnd, dark_mode) {
        local proc
        if (proc := this.GetUxThemeProc(133)) {
            DllCall(proc, "Ptr", hwnd, "Int", dark_mode, "Int")
        }
    }

    static Redraw(hwnd) {
        static RDW_INVALIDATE := 0x0001
        static RDW_FRAME := 0x0400
        static RDW_ALLCHILDREN := 0x0080
        DllCall(
            "User32\RedrawWindow",
            "Ptr",
            hwnd,
            "Ptr",
            0,
            "Ptr",
            0,
            "UInt",
            RDW_INVALIDATE | RDW_FRAME | RDW_ALLCHILDREN
        )
    }

    static GetUxThemeProc(ordinal) {
        local module := DllCall("Kernel32\GetModuleHandleW", "WStr", "uxtheme.dll", "Ptr")
        return module
            ? DllCall("Kernel32\GetProcAddress", "Ptr", module, "Ptr", ordinal, "Ptr")
            : 0
    }
}
