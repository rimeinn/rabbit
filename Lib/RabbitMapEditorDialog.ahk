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
#Include RabbitI18n.ahk
#Include RabbitWindowTheme.ahk

; The domain editors supply validated drafts, row formatting and entry dialogs.
class RabbitMapEditorDialog extends RabbitModalDialog {
    __New(owner, value, layout, dark_mode_reader, theme_factory) {
        local key, item, width := layout.width - 40
        local actions_y := layout.actions_y, buttons_y := layout.buttons_y
        super.__New(owner, layout.title, "w" . layout.width . " h470", theme_factory)
        this.layout := layout
        this.entries := []
        for key, item in value {
            this.entries.Push({key: key, value: item})
        }
        if layout.hint {
            this.AddText("x20 y18 w" . (width - 10) . " h38", layout.hint)
        }
        this.CreateList(this.initial_dark_mode, width)
        this.add_button := this.AddButton("x20 y" . actions_y . " w78 h32 +0x2000", RabbitI18n.Text("controls.add"))
        this.add_button.OnEvent("Click", (*) => this.ApplyEntry(this.PromptEntry()))
        this.edit_button := this.AddButton("x106 y" . actions_y . " w78 h32 +0x2000", RabbitI18n.Text("controls.edit"))
        this.edit_button.OnEvent("Click", (*) => this.EditEntry())
        this.delete_button := this.AddButton(
            "x192 y" . actions_y . " w78 h32 +0x2000", RabbitI18n.Text("controls.delete")
        )
        this.delete_button.OnEvent("Click", (*) => this.DeleteEntry())
        this.status := this.AddText("x20 y" . (actions_y + 44) . " w" . width . " h24 cRed", "")
        this.AddDialogButtons(
            "x" . (layout.width - 188) . " y" . buttons_y . " w80",
            "x" . (layout.width - 100) . " y" . buttons_y . " w80",
            (*) => this.SaveMap()
        )

        this.window_theme := theme_factory(this, dark_mode_reader)
        this.window_theme.RegisterError(this.status)
        if this.initial_dark_mode {
            this.window_theme.RegisterSurface(this.list, this.headers*)
        }
        this.window_theme.Register()
        this.RefreshList()
    }

    CreateList(dark_mode, width) {
        local column, labels := [], layout := this.layout
        local x := 20, y := layout.list_y, height := layout.list_height
        local header_width, index
        this.headers := []
        for index, column in layout.columns {
            labels.Push(column.label)
            if dark_mode {
                ; Fill the scrollbar gutter with the final header's surface.
                header_width := index = layout.columns.Length ? width + 20 - x : column.width
                this.headers.Push(this.AddText(
                    "x" . x . " y" . y . " w" . header_width . " h24 +0x200 c" . RabbitWindowThemeController.DARK_TEXT
                        . " Background" . RabbitWindowThemeController.DARK_SURFACE,
                    "  " . column.label
                ))
                x += column.width
            }
        }
        if dark_mode {
            y += 24
            height -= 24
        }
        this.list := this.AddListView(
            "x20 y" . y . " w" . width . " h" . height . " -Multi NoSort" . (dark_mode ? " -Hdr" : ""), labels
        )
        this.list.OnEvent("DoubleClick", (ctrl, row) => this.EditEntry(row))
    }

    RefreshList(selected_row := 0) {
        local entry, index, column
        this.list.Delete()
        for entry in this.entries {
            this.AddRow(entry)
        }
        for index, column in this.layout.columns {
            this.list.ModifyCol(index, column.width)
        }
        if selected_row && selected_row <= this.entries.Length {
            this.list.Modify(selected_row, "Select Focus Vis")
        }
    }

    SelectedRow(row := 0) {
        if !row {
            row := this.list.GetNext(0)
        }
        if row < 1 || row > this.entries.Length {
            this.status.Value := this.layout.select_message
            return 0
        }
        return row
    }

    EditEntry(row := 0) {
        local entry
        if !(row := this.SelectedRow(row)) {
            return false
        }
        entry := this.entries[row]
        return this.ApplyEntry(this.PromptEntry(entry.key, entry.value), row)
    }

    ApplyEntry(edited, row := 0) {
        local index, entry
        if !edited {
            return false
        }
        for index, entry in this.entries {
            if index != row && entry.key = edited.key {
                this.status.Value := this.layout.duplicate_message
                return false
            }
        }
        if row {
            this.entries[row] := edited
        } else {
            this.entries.Push(edited)
            row := this.entries.Length
        }
        this.status.Value := ""
        this.RefreshList(row)
        return true
    }

    DeleteEntry() {
        local row := this.SelectedRow()
        if !row {
            return false
        }
        this.entries.RemoveAt(row)
        this.status.Value := ""
        this.RefreshList(Min(row, this.entries.Length))
        return true
    }

    SaveMap() {
        local entry, value := Map()
        for entry in this.entries {
            value[entry.key] := entry.value
        }
        try {
            this.result := this.ValidateMap(value)
        } catch as err {
            this.status.Value := err.Message
            return false
        }
        this.Dispose()
        return true
    }
}
