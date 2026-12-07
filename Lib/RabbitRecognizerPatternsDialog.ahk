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

#Include RabbitDialogPlacement.ahk
#Include RabbitMapEditorDialog.ahk
#Include RabbitRecognizerPatterns.ahk
#Include RabbitWindowTheme.ahk

#Include RabbitI18n.ahk
#Include RabbitUIStyle.ahk

class RabbitRecognizerPatternsDialog extends RabbitMapEditorDialog {
    __New(
        owner,
        value := 0,
        dark_mode_reader := RabbitIsUserDarkMode,
        theme_factory := RabbitWindowThemeController
    ) {
        local layout
        value := this.ValidateMap(value is Map ? value : Map())
        layout := {
            title: RabbitI18n.Text("recognizer.editor_title"),
            hint: "",
            width: 700, list_y: 18, list_height: 300, actions_y: 326, buttons_y: 420,
            columns: [
                {label: RabbitI18n.Text("recognizer.pattern_tag"), width: 180},
                {label: RabbitI18n.Text("recognizer.pattern"), width: 460}
            ],
            select_message: RabbitI18n.Text("recognizer.select_pattern"),
            duplicate_message: RabbitI18n.Text("recognizer.pattern_tag_duplicate")
        }
        super.__New(owner, value, layout, dark_mode_reader, theme_factory)
    }

    ValidateMap(value) {
        return RabbitRecognizerPatterns.Validate(value)
    }

    AddRow(entry) {
        this.list.Add("", entry.key, RabbitRecognizerPatterns.DisplayValue(entry.value))
    }

    PromptEntry(tag := "", pattern := "") {
        return RabbitRecognizerPatternEntryDialog(this, tag, pattern, this.window_theme.dark_mode_reader).ShowModal()
    }
}

class RabbitRecognizerPatternEntryDialog extends Gui {
    static WINDOW_WIDTH := 700
    static WINDOW_HEIGHT := 250

    __New(
        owner,
        tag := "",
        pattern := "",
        dark_mode_reader := RabbitIsUserDarkMode,
        theme_factory := RabbitWindowThemeController
    ) {
        local initial_dark_mode := false, factory
        if HasMethod(theme_factory, "Prepare") {
            initial_dark_mode := !!theme_factory.Prepare()
        }
        super.__New(
            "+Owner" . owner.Hwnd . " -MinimizeBox -MaximizeBox",
            tag ? RabbitI18n.Text("recognizer.edit_pattern") : RabbitI18n.Text("recognizer.add_pattern"),
            this
        )
        this.owner_window := owner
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
        this.AddText("x20 y22 w132 h22", RabbitI18n.Text("recognizer.pattern_tag"))
        this.tag_edit := this.AddEdit("x164 y18 w516 r1 -Multi", tag)
        this.AddText("x20 y62 w132 h22", RabbitI18n.Text("recognizer.pattern"))
        this.pattern_edit := this.AddEdit("x164 y58 w516 r4", pattern)
        this.status := this.AddText("x20 y170 w660 h24 cRed", "")
        this.save_button := this.AddButton("x512 y208 w80 h32 Default +0x2000", RabbitI18n.Text("common.ok"))
        this.save_button.OnEvent("Click", (*) => this.SaveEntry())
        this.cancel_button := this.AddButton("x600 y208 w80 h32 +0x2000", RabbitI18n.Text("common.cancel"))
        this.cancel_button.OnEvent("Click", (*) => this.Dispose())
        this.OnEvent("Close", (*) => this.Dispose())
        this.OnEvent("Escape", (*) => this.Dispose())

        factory := theme_factory
        this.window_theme := factory(this, dark_mode_reader)
        this.window_theme.RegisterError(this.status)
        this.window_theme.Register()
    }

    ShowModal() {
        RabbitDialogPlacement.ShowOnOwnerMonitor(
            this,
            this.owner_window.Hwnd,
            "w" . RabbitRecognizerPatternEntryDialog.WINDOW_WIDTH
                . " h" . RabbitRecognizerPatternEntryDialog.WINDOW_HEIGHT
        )
        WinWaitClose("ahk_id " . this.Hwnd)
        return this.result
    }

    SaveEntry() {
        try {
            RabbitRecognizerPatterns.ValidateTag(this.tag_edit.Value)
            this.result := {
                key: this.tag_edit.Value,
                value: this.pattern_edit.Value,
            }
        } catch as err {
            this.status.Value := err.Message
            return false
        }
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
}
