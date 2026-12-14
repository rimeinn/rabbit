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
#Include RabbitModalDialog.ahk
#Include RabbitRimeKeyRecorder.ahk
#Include RabbitUIStyle.ahk
#Include RabbitWindowTheme.ahk

#Include RabbitI18n.ahk

class RabbitKeyBindingDialog extends RabbitModalDialog {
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
        local action_key, action_value
        local title := binding ? RabbitI18n.Text("controls.edit_binding") : RabbitI18n.Text("controls.add_binding")
        super.__New(owner, title, "w460 h222", theme_factory)
        this.binding := binding ? RabbitConfigValue.Clone(binding) : Map()
        this.original_action_key := RabbitKeyBindingDialog.FindAction(this.binding, &action_value)
        action_key := this.original_action_key ? this.original_action_key : "send"
        if !this.original_action_key {
            action_value := ""
        }

        this.AddText("x20 y22 w86 h22", RabbitI18n.Text("controls.binding_key"))
        this.accept := this.AddEdit("x110 y18 w242 r1 -Multi", this.binding.Has("accept") ? this.binding["accept"] : "")
        this.record := this.AddButton("x360 y17 w80 h28", RabbitI18n.Text("controls.hotkey_record"))
        this.recorder := RabbitRimeKeyRecorder(this, this.accept, this.record)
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
        this.AddDialogButtons("x272 y172 w80", "x360 y172 w80", (*) => this.SaveBinding())

        this.window_theme := theme_factory(this, dark_mode_reader)
        this.window_theme.RegisterError(this.status)
        this.window_theme.Register()
    }

    Dispose() {
        if !this.disposed {
            this.recorder.Cancel()
            super.Dispose()
        }
    }

    SaveBinding() {
        this.recorder.Cancel()
        local accept := Trim(this.accept.Value)
        local action_key := Trim(this.action_key.Text)
        local action_value := Trim(this.action_value.Value)
        local when := Trim(this.when.Text)
        if accept = "" {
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
