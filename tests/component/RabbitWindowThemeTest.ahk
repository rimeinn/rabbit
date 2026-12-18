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

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitCommon.ahk
#Include ..\..\Lib\RabbitUIStyle.ahk
#Include ..\..\Lib\RabbitWindowTheme.ahk
#Include ..\..\Lib\RabbitSettingsWindow.ahk

RunTest("lazy settings controls avoid reapplying the whole window theme", TestLazySettingsTheme)
RunTest("incremental theme updates respect changed roles and system mode", TestThemeRoleChanges)
RunTest("window theme applies system appearance", TestWindowThemeAppliesSystemAppearance.Bind())
RunTest("light window keeps native control rendering", TestLightWindowKeepsNativeControlRendering.Bind())
RunTest("combo box exposes its drop-down list", TestComboBoxExposesDropDownList.Bind())
RunTest("dark combo box paints only its popup list", TestDarkComboBoxPaintsOnlyItsPopupList.Bind())
RunTest("window theme preserves semantic text roles", TestWindowThemePreservesSemanticTextRoles.Bind())
RunTest("window theme applies link colors", TestWindowThemeAppliesLinkColors.Bind())
RunTest("runtime appearance subscriptions release their owner and can restart", TestAppearanceSubscriptionLifetime)

TestAppearanceSubscriptionLifetime() {
    local window := Gui(), controller := RabbitAppearanceSubscriptionProbe(0, 0, 0, false), message
    RabbitAppearanceSubscriptionProbe.released := false
    controller.target := window.Hwnd
    try {
        controller.Dispose()
        AssertTrue(!controller.color_change_callback, "An unregistered controller retained its callback.")
        Loop 2 {
            controller.Register()
            controller.Register()
            controller.messages := 0
            for message in [WM_SETTINGCHANGE, WM_DWMCOLORIZATIONCOLORCHANGED] {
                DllCall("SendMessageW", "Ptr", window.Hwnd, "UInt", message, "UPtr", 0, "Ptr", 0, "Ptr")
            }
            AssertEqual(2, controller.messages, "Appearance subscription was missing or duplicated.")
            controller.Dispose()
            DllCall("SendMessageW", "Ptr", window.Hwnd, "UInt", WM_SETTINGCHANGE, "UPtr", 0, "Ptr", 0, "Ptr")
            AssertEqual(2, controller.messages, "Disposed controller still received settings changes.")
        }
    } finally {
        controller.Dispose()
        window.Destroy()
    }
    controller := 0
    AssertTrue(RabbitAppearanceSubscriptionProbe.released, "Appearance messages retained the controller.")
}

class RabbitAppearanceSubscriptionProbe extends RabbitAppearanceController {
    static released := false
    messages := 0

    OnColorChange(w_param, l_param, message, hwnd) {
        if hwnd = this.target {
            this.messages++
        }
    }

    __Delete() {
        RabbitAppearanceSubscriptionProbe.released := true
    }
}

TestLazySettingsTheme() {
    local window := RabbitSettingsWindow(, , , , , RabbitLazySettingsThemeProbe)
    local native := window.window_theme.native, themed := Map(), call, hwnd, control, count
    try {
        window.appearance_page.SelectTab(2)
        window.SelectPage(4)
        window.SelectPage(1)
        window.appearance_page.SelectTab(4)
        for call in native.control_modes {
            AssertTrue(!themed.Has(call.hwnd), "An old control received a repeated native theme call.")
            themed[call.hwnd] := true
        }
        for hwnd, control in window {
            AssertTrue(themed.Has(hwnd), "A new " . control.Type . " was never themed.")
        }
        AssertEqual(1, native.window_modes.Length, "Loading a child changed the top-level theme.")
        AssertEqual(1, native.redraw_count, "Loading a child redrew the entire window.")
        count := native.control_modes.Length
        window.window_theme.Apply()
        AssertEqual(2 * count, native.control_modes.Length, "Explicit refresh skipped initialized controls.")
        AssertEqual(2, native.redraw_count, "Explicit refresh did not redraw the window.")
    } finally {
        window.Dispose()
    }
}

class RabbitLazySettingsThemeProbe extends RabbitWindowThemeController {
    static Prepare() => true

    __New(window) {
        super.__New(window, RabbitWindowThemeModeProbe(true), RabbitWindowThemeNativeProbe())
    }
}

TestThemeRoleChanges() {
    local window := Gui(), reader := RabbitWindowThemeModeProbe(true)
    local native := RabbitWindowThemeNativeProbe(), controller := RabbitWindowThemeController(window, reader, native)
    local message := window.AddText(, "Message")
    window.AddEdit()
    try {
        controller.Register()
        controller.RegisterError(message)
        controller.ApplyNewControls()
        AssertEqual(3, native.control_modes.Length, "Changing one role did not update exactly one control.")
        AssertEqual(message.Hwnd, native.control_modes[3].hwnd, "A changed role updated the wrong control.")
        controller.ApplyNewControls()
        AssertEqual(3, native.control_modes.Length, "The role change was applied more than once.")
        reader.dark_mode := false
        controller.ApplyNewControls()
        AssertTrue(!controller.dark_mode && native.window_modes.Length = 2, "The light mode switch was skipped.")
        reader.dark_mode := true
        controller.ApplyNewControls()
        AssertEqual(5, native.control_modes.Length, "Returning to dark mode did not refresh every control.")
        controller.Dispose()
        window.AddText(, "Unregistered")
        controller.ApplyNewControls()
        AssertEqual(5, native.control_modes.Length, "Disposed themes still processed new controls.")
    } finally {
        controller.Dispose()
        window.Destroy()
    }
}

TestWindowThemeAppliesSystemAppearance() {
    local window := Gui()
    local reader := RabbitWindowThemeModeProbe(true)
    local native := RabbitWindowThemeNativeProbe()
    local controller := RabbitWindowThemeController(window, reader, native)
    window.AddText(, "Text")
    window.AddEdit(, "Edit")
    window.AddProgress(, 50)
    try {
        controller.Register()
        AssertTrue(controller.registered, "The theme controller did not register the window.")
        AssertTrue(controller.dark_mode, "The theme controller ignored the initial dark mode.")
        AssertEqual(1, native.app_modes.Length, "The initial theme did not set the preferred app mode.")
        AssertEqual(true, native.app_modes[1], "The initial app mode was not dark.")
        AssertEqual(1, native.window_modes.Length, "The initial theme did not update the window.")
        AssertEqual(3, native.control_modes.Length, "The initial theme did not update every control.")
        AssertEqual("Progress", native.control_modes[3].type,
            "The progress control did not receive its native dark theme.")

        controller.Register()
        AssertEqual(1, native.app_modes.Length, "Registering twice reapplied the window theme.")
    } finally {
        controller.Dispose()
        window.Destroy()
    }
    AssertTrue(!controller.registered, "The theme controller did not dispose its window state.")
}

TestLightWindowKeepsNativeControlRendering() {
    local window := Gui()
    local initial_background := window.BackColor
    local native := RabbitWindowThemeNativeProbe()
    local controller := RabbitWindowThemeController(window, RabbitWindowThemeModeProbe(false), native)
    window.AddText(, "Text")
    window.AddEdit(, "Edit")
    try {
        controller.Register()
        AssertTrue(!controller.dark_mode, "The theme controller ignored the initial light mode.")
        AssertEqual(0, controller.list_brush, "The light theme allocated a dark ComboBox brush.")
        AssertEqual(1, native.window_modes.Length, "The light theme did not update the window.")
        AssertEqual(0, native.control_modes.Length, "The light theme replaced native control rendering.")
        AssertEqual(
            initial_background,
            window.BackColor,
            "The light theme replaced the native window background."
        )
    } finally {
        controller.Dispose()
        window.Destroy()
    }
}

TestComboBoxExposesDropDownList() {
    local window := Gui()
    local dropdown := window.AddDropDownList(, ["First", "Second"])
    try {
        window.Show("Hide")
        local list_hwnd := RabbitWindowThemeNative.GetComboBoxListHwnd(dropdown.Hwnd)
        AssertTrue(list_hwnd, "GetComboBoxInfo did not return the drop-down list window.")
        AssertTrue(
            DllCall("User32\IsWindow", "Ptr", list_hwnd, "Int"),
            "The reported drop-down list handle is not a window."
        )
    } finally {
        window.Destroy()
    }
}

TestDarkComboBoxPaintsOnlyItsPopupList() {
    local window := Gui()
    local dropdown := window.AddDropDownList(, ["First", "Second"])
    local native := RabbitWindowThemeNativeProbe()
    local controller := RabbitWindowThemeController(window, RabbitWindowThemeModeProbe(true), native)
    try {
        controller.Register()
        controller.OnCommand(7 << 16, dropdown.Hwnd, WM_COMMAND, window.Hwnd)
        AssertTrue(
            controller.combo_list_hwnds.Has(native.combo_list_hwnd),
            "The ComboBox popup was not registered for dark painting."
        )
        AssertEqual(
            native.brush,
            controller.OnCtlColorListBox(123, native.combo_list_hwnd, WM_CTLCOLORLISTBOX, window.Hwnd),
            "The dark ComboBox popup did not return its background brush."
        )
        AssertEqual(1, native.list_color_calls.Length, "The dark ComboBox popup colors were not applied.")
        AssertEqual(
            "",
            controller.OnCtlColorListBox(123, native.combo_list_hwnd + 1, WM_CTLCOLORLISTBOX, window.Hwnd),
            "The ComboBox color handler affected an unrelated list."
        )
    } finally {
        controller.Dispose()
        window.Destroy()
    }
    AssertEqual(native.brush, native.deleted_handle, "The ComboBox background brush was not released.")
}

TestWindowThemePreservesSemanticTextRoles() {
    local window := Gui()
    local muted := window.AddText(, "Muted")
    local error_text := window.AddText(, "Error")
    local controller := RabbitWindowThemeController(
        window,
        RabbitWindowThemeModeProbe(true),
        RabbitWindowThemeNativeProbe()
    )
    try {
        controller.RegisterMuted(muted)
        controller.RegisterError(error_text)
        AssertEqual(
            RabbitWindowThemeController.DARK_MUTED_TEXT,
            controller.ControlTextColor("Text", "muted", true),
            "Dark mode lost the muted text role."
        )
        AssertEqual(
            RabbitWindowThemeController.DARK_ERROR_TEXT,
            controller.ControlTextColor("Text", "error", true),
            "Dark mode lost the error text role."
        )
        AssertEqual(
            "Gray",
            controller.ControlTextColor("Text", "muted", false),
            "Light mode did not restore muted text."
        )
        AssertEqual(
            "Red",
            controller.ControlTextColor("Text", "error", false),
            "Light mode did not restore error text."
        )
        controller.Register()
    } finally {
        controller.Dispose()
        window.Destroy()
    }
}

TestWindowThemeAppliesLinkColors() {
    local window := Gui()
    local link := window.AddLink(, '<a href="https://example.com">Link</a>')
    local native := RabbitWindowThemeNativeProbe()
    local controller := RabbitWindowThemeController(window, RabbitWindowThemeModeProbe(true), native)
    try {
        window.Show("Hide")
        AssertTrue(
            RabbitWindowThemeNative.SetLinkDefaultColors(link.Hwnd),
            "The SysLink rejected the custom-color state."
        )
        controller.RegisterLink(link)
        AssertEqual(
            RabbitWindowThemeController.LIGHT_LINK_TEXT,
            controller.ControlTextColor("Link", "link", false),
            "Light mode did not expose the semantic link color."
        )
        AssertEqual(
            RabbitWindowThemeController.DARK_LINK_TEXT,
            controller.ControlTextColor("Link", "link", true),
            "Dark mode did not expose the semantic link color."
        )
        controller.Register()
        controller.OnCtlColorStatic(123, link.Hwnd, WM_CTLCOLORSTATIC, window.Hwnd)
        AssertEqual(1, native.link_default_color_calls.Length,
            "The SysLink did not opt into custom colors.")
        AssertEqual(1, native.link_color_calls.Length, "The link color handler did not run.")
        AssertEqual(0x00FFC24C, native.link_color_calls[1].text_color,
            "The dark link color was not passed to the native control.")
    } finally {
        controller.Dispose()
        window.Destroy()
    }
}

class RabbitWindowThemeModeProbe {
    __New(dark_mode) {
        this.dark_mode := dark_mode
    }

    Call() {
        return this.dark_mode
    }
}

class RabbitWindowThemeNativeProbe {
    __New() {
        this.app_modes := []
        this.window_modes := []
        this.control_modes := []
        this.list_color_calls := []
        this.link_color_calls := []
        this.link_default_color_calls := []
        this.combo_list_hwnd := 4321
        this.brush := 8765
        this.deleted_handle := 0
        this.redraw_count := 0
    }

    SetPreferredAppMode(dark_mode) {
        this.app_modes.Push(dark_mode)
    }

    ApplyWindow(hwnd, dark_mode) {
        this.window_modes.Push(dark_mode)
    }

    ApplyControl(hwnd, control_type, dark_mode) {
        this.control_modes.Push({ hwnd: hwnd, type: control_type, dark_mode: dark_mode })
    }

    ApplyComboBoxList(hwnd, dark_mode) {
        return this.combo_list_hwnd
    }

    CreateSolidBrush(color) {
        return this.brush
    }

    DeleteObject(handle) {
        this.deleted_handle := handle
    }

    SetListBoxColors(hdc, text_color, background_color) {
        this.list_color_calls.Push({ hdc: hdc, text_color: text_color, background_color: background_color })
    }

    SetLinkColors(hdc, text_color) {
        this.link_color_calls.Push({ hdc: hdc, text_color: text_color })
    }

    SetLinkDefaultColors(hwnd) {
        this.link_default_color_calls.Push(hwnd)
    }

    Redraw(hwnd) {
        this.redraw_count += 1
    }
}
