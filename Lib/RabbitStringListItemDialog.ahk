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

#Include RabbitModalDialog.ahk
#Include RabbitWindowTheme.ahk

#Include RabbitI18n.ahk
#Include RabbitUIStyle.ahk

class RabbitStringListItemDialog extends RabbitModalDialog {
    __New(
        owner,
        value := "",
        editing := false,
        dark_mode_reader := RabbitIsUserDarkMode,
        theme_factory := RabbitWindowThemeController
    ) {
        local title := editing ? RabbitI18n.Text("controls.edit") : RabbitI18n.Text("controls.add")
        super.__New(owner, title, "w440 h116", theme_factory)
        this.AddText("x20 y22 w72 h22", RabbitI18n.Text("controls.list_item"))
        this.value_edit := this.AddEdit("x100 y18 w320 r1 -Multi", value)
        this.AddDialogButtons("x252 y60 w80", "x340 y60 w80", (*) => this.SaveItem())

        this.window_theme := theme_factory(this, dark_mode_reader)
        this.window_theme.Register()
    }

    SaveItem() {
        this.result := Map("value", this.value_edit.Value)
        this.Dispose()
        return true
    }
}
