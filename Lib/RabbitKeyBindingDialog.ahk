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

#Include RabbitConfigValue.ahk
#Include RabbitDialogPlacement.ahk
#Include RabbitUIStyle.ahk
#Include RabbitWindowTheme.ahk

#Include RabbitI18n.ahk

class RabbitKeyBindingDialog extends Gui {
    static STANDARD_ACTIONS := [
        "send",
        "toggle",
        "select",
        "send_sequence",
        "set_option",
        "unset_option"
    ]

    __New(
        owner,
        binding := 0,
        dark_mode_reader := RabbitIsUserDarkMode,
        theme_factory := RabbitWindowThemeController
    ) {
        local action_key, action_value, factory, initial_dark_mode := false
        if HasMethod(theme_factory, "Prepare") {
            initial_dark_mode := !!theme_factory.Prepare()
        }
        super.__New(
            "+Owner" . owner.Hwnd . " -MinimizeBox -MaximizeBox",
            binding ? RabbitI18n.Text("controls.edit_binding") : RabbitI18n.Text("controls.add_binding"),
            this
        )
        this.owner_window := owner
        this.binding := binding
            ? RabbitConfigValue.Clone(binding)
            : Map()
        this.original_action_key := RabbitKeyBindingDialog.FindAction(this.binding, &action_value)
        action_key := this.original_action_key ? this.original_action_key : "send"
        if !this.original_action_key {
            action_value := ""
        }
        this.result := 0
        this.disposed := false
        this.MarginX := 20
        this.MarginY := 18
        if initial_dark_mode {
            this.BackColor := RabbitWindowThemeController.DARK_BACKGROUND
        }
        this.SetFont(
            "s10" . (initial_dark_mode ? " c" . RabbitWindowThemeController.DARK_TEXT : ""),
            "Microsoft YaHei UI"
        )

        this.AddText("x20 y22 w86 h22", RabbitI18n.Text("controls.binding_key"))
        this.accept := this.AddEdit("x110 y18 w330 r1 -Multi", this.binding.Has("accept") ? this.binding["accept"] : "")
        this.AddText("x20 y60 w86 h22", RabbitI18n.Text("controls.binding_when"))
        this.when := this.AddComboBox(
            "x110 y56 w330",
            ["composing", "has_menu", "paging", "predicting", "always"]
        )
        this.when.Text := this.binding.Has("when") ? this.binding["when"] : "composing"
        this.AddText("x20 y98 w86 h22", RabbitI18n.Text("controls.binding_action"))
        this.action_key := this.AddComboBox("x110 y94 w150", RabbitKeyBindingDialog.STANDARD_ACTIONS)
        this.action_key.Text := action_key
        this.AddText("x274 y98 w48 h22", RabbitI18n.Text("controls.binding_value"))
        this.action_value := this.AddEdit("x326 y94 w114 r1 -Multi", action_value)

        this.status := this.AddText("x20 y136 w420 h24 cRed", "")
        this.save_button := this.AddButton("x272 y172 w80 h32 Default +0x2000", RabbitI18n.Text("common.ok"))
        this.save_button.OnEvent("Click", (*) => this.SaveBinding())
        this.cancel_button := this.AddButton("x360 y172 w80 h32 +0x2000", RabbitI18n.Text("common.cancel"))
        this.cancel_button.OnEvent("Click", (*) => this.Dispose())
        this.OnEvent("Close", (*) => this.Dispose())
        this.OnEvent("Escape", (*) => this.Dispose())

        factory := theme_factory
        this.window_theme := factory(this, dark_mode_reader)
        this.window_theme.RegisterError(this.status)
        this.window_theme.Register()
    }

    ShowModal() {
        RabbitDialogPlacement.ShowOnOwnerMonitor(this, this.owner_window.Hwnd, "w460 h222")
        WinWaitClose("ahk_id " . this.Hwnd)
        return this.result
    }

    SaveBinding() {
        local accept := Trim(this.accept.Value)
        local action_key := Trim(this.action_key.Text)
        local action_value := Trim(this.action_value.Value)
        local when := Trim(this.when.Text)
        if !accept {
            this.status.Value := RabbitI18n.Text("controls.binding_key_required")
            return false
        }
        if !action_key || action_key = "accept" || action_key = "when" {
            this.status.Value := RabbitI18n.Text("controls.binding_action_invalid")
            return false
        }
        if !action_value {
            this.status.Value := RabbitI18n.Text("controls.binding_value_required")
            return false
        }

        if this.original_action_key && this.original_action_key != action_key {
            this.binding.Delete(this.original_action_key)
        }
        this.binding["accept"] := accept
        if when {
            this.binding["when"] := when
        } else if this.binding.Has("when") {
            this.binding.Delete("when")
        }
        this.binding[action_key] := action_value
        this.result := this.binding
        this.Dispose()
        return true
    }

    Dispose() {
        if this.disposed {
            return
        }
        this.disposed := true
        try {
            if this.window_theme {
                this.window_theme.Dispose()
                this.window_theme := 0
            }
        } finally {
            try this.Destroy()
        }
    }

    static FindAction(binding, &value) {
        local item, key
        for key in RabbitKeyBindingDialog.STANDARD_ACTIONS {
            if binding.Has(key) {
                value := binding[key]
                return key
            }
        }
        for key, item in binding {
            if key != "accept" && key != "when" {
                value := item
                return key
            }
        }
        value := ""
        return ""
    }
}
