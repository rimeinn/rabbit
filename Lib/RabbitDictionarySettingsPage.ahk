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

#Include RabbitI18n.ahk
#Include RabbitModelSettingsPage.ahk

class RabbitDictionarySettingsPage extends RabbitModelSettingsPage {
    factory_method := "CreateDictionarySettingsModel"
    unavailable_key := "controls.dictionaries_unavailable"

    CreateControls() {
        this.group := this.owner.AddGroupBox("x230 y136 w570 h290 Hidden", RabbitI18n.Text("pages.dictionary"))
        this.list_label := this.owner.AddText("x254 y170 w218 h22 Hidden",
            RabbitI18n.Text("controls.dictionary_list"))
        this.list := this.owner.AddListBox("x254 y194 w218 h204 -Multi Hidden")
        this.list.OnEvent("Change", (*) => this.OnDictionarySelectionChange())
        this.snapshot_text := this.owner.AddText(
            "x496 y170 w278 h44 Hidden",
            RabbitI18n.Text("controls.snapshot_hint")
        )
        this.backup := this.owner.AddButton("x496 y220 w134 h32 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.backup"))
        this.backup.OnEvent("Click", (*) => this.BackupSelectedDictionary())
        this.restore := this.owner.AddButton("x640 y220 w134 h32 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.restore"))
        this.restore.OnEvent("Click", (*) => this.RestoreDictionarySnapshot())
        this.table_text := this.owner.AddText(
            "x496 y270 w278 h44 Hidden",
            RabbitI18n.Text("controls.text_table_hint")
        )
        this.export := this.owner.AddButton("x496 y320 w134 h32 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.export"))
        this.export.OnEvent("Click", (*) => this.ExportSelectedDictionary())
        this.import := this.owner.AddButton("x640 y320 w134 h32 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.import"))
        this.import.OnEvent("Click", (*) => this.ImportSelectedDictionary())
        this.status := this.owner.AddText("x496 y370 w278 h32 Hidden", "")
    }

    SetVisible(visible) {
        this.group.Visible := visible
        this.list_label.Visible := visible
        this.list.Visible := visible
        this.snapshot_text.Visible := visible
        this.backup.Visible := visible
        this.restore.Visible := visible
        this.table_text.Visible := visible
        this.export.Visible := visible
        this.import.Visible := visible
        this.status.Visible := visible
    }

    EnsureSettings() {
        local loaded := super.EnsureSettings()
        this.restore.Enabled := loaded
        return loaded
    }

    PopulateSettings() {
        local dict_name
        this.list.Delete()
        for dict_name in this.model.dictionaries {
            this.list.Add([dict_name])
        }
        this.list.Choose(0)
        this.OnDictionarySelectionChange()
        this.status.Value := this.model.dictionaries.Length ? "" : RabbitI18n.Text("controls.no_dictionaries")
    }

    OnDictionarySelectionChange() {
        local enabled := this.list.Value > 0
        this.backup.Enabled := enabled
        this.export.Enabled := enabled
        this.import.Enabled := enabled
    }

    SelectedDictionaryName() {
        local index := this.list.Value
        if !this.model {
            this.status.Value := RabbitI18n.Text("controls.dictionary_access_error")
            return ""
        }
        if index <= 0 || index > this.model.dictionaries.Length {
            this.status.Value := RabbitI18n.Text("controls.select_dictionary")
            return ""
        }
        return this.list.Text
    }

    BackupSelectedDictionary() {
        local dict_name, file, path
        if this.owner.IsRimeDepotBusy() {
            this.owner.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if !(dict_name := this.SelectedDictionaryName()) {
            return false
        }
        try {
            path := this.model.GetUserDataSyncDir()
            if !DirExist(path) {
                DirCreate(path)
            }
            file := path . "\" . dict_name . ".userdb.txt"
            this.status.Value := RabbitI18n.Text("controls.backing_up")
            if HasMethod(this.owner.workflow, "RunDictionaryMaintenance") {
                return this.SubmitDictionaryMaintenance(
                    "backup",
                    dict_name,
                    "",
                    RabbitI18n.Text("controls.backup_done"),
                    RabbitI18n.Text("controls.backup_error"),
                    file
                )
            }
            if !this.model.Backup(dict_name) {
                throw Error(RabbitI18n.Text("controls.backup_error"))
            }
            if !FileExist(file) {
                throw Error(RabbitI18n.Text("controls.backup_missing"))
            }
            this.status.Value := RabbitI18n.Text("controls.backup_done")
            Run("explorer.exe /select,`"" . file . "`"")
            return true
        } catch as err {
            this.status.Value := err.Message
            return false
        }
    }

    RestoreDictionarySnapshot() {
        local selected_path
        local filter := RabbitI18n.Text("controls.snapshot_filter")
        if this.owner.IsRimeDepotBusy() {
            this.owner.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if !this.model {
            this.status.Value := RabbitI18n.Text("controls.dictionary_access_error")
            return false
        }
        if !(selected_path := this.owner.SelectFile("1", "", RabbitI18n.Text("controls.open"), filter)) {
            return false
        }
        try {
            this.status.Value := RabbitI18n.Text("controls.restoring")
            if HasMethod(this.owner.workflow, "RunDictionaryMaintenance") {
                return this.SubmitDictionaryMaintenance(
                    "restore",
                    "",
                    selected_path,
                    RabbitI18n.Text("controls.restore_done"),
                    RabbitI18n.Text("controls.restore_error")
                )
            }
            if !this.model.Restore(selected_path) {
                throw Error(RabbitI18n.Text("controls.restore_error"))
            }
            this.status.Value := RabbitI18n.Text("controls.restore_done")
            return true
        } catch as err {
            this.status.Value := err.Message
            return false
        }
    }

    ExportSelectedDictionary() {
        local dict_name, result, selected_path
        local filter := RabbitI18n.Text("controls.text_filter")
        if this.owner.IsRimeDepotBusy() {
            this.owner.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if !(dict_name := this.SelectedDictionaryName()) {
            return false
        }
        if !(selected_path := this.owner.SelectFile("S18", dict_name . "_export.txt", RabbitI18n.Text("controls.save_as"), filter)) {
            return false
        }
        if StrLower(SubStr(selected_path, -4)) != ".txt" {
            selected_path .= ".txt"
        }
        try {
            this.status.Value := RabbitI18n.Text("controls.exporting")
            if HasMethod(this.owner.workflow, "RunDictionaryMaintenance") {
                return this.SubmitDictionaryMaintenance(
                    "export",
                    dict_name,
                    selected_path,
                    RabbitI18n.Text("frontend.maintenance_done"),
                    RabbitI18n.Text("controls.export_error"),
                    selected_path
                )
            }
            result := this.model.Export(dict_name, selected_path)
            if result < 0 {
                throw Error(RabbitI18n.Text("controls.export_error"))
            }
            if !FileExist(selected_path) {
                throw Error(RabbitI18n.Text("controls.export_missing"))
            }
            this.status.Value := RabbitI18n.Text("messages.exported", Map("count", result))
            Run("explorer.exe /select,`"" . selected_path . "`"")
            return true
        } catch as err {
            this.status.Value := err.Message
            return false
        }
    }

    ImportSelectedDictionary() {
        local dict_name, result, selected_path
        local filter := RabbitI18n.Text("controls.text_filter")
        if this.owner.IsRimeDepotBusy() {
            this.owner.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if !(dict_name := this.SelectedDictionaryName()) {
            return false
        }
        if !(selected_path := this.owner.SelectFile("1", dict_name . "_export.txt", RabbitI18n.Text("controls.open"), filter)) {
            return false
        }
        try {
            this.status.Value := RabbitI18n.Text("controls.importing")
            if HasMethod(this.owner.workflow, "RunDictionaryMaintenance") {
                return this.SubmitDictionaryMaintenance(
                    "import",
                    dict_name,
                    selected_path,
                    RabbitI18n.Text("frontend.maintenance_done"),
                    RabbitI18n.Text("controls.import_error")
                )
            }
            result := this.model.Import(dict_name, selected_path)
            if result < 0 {
                throw Error(RabbitI18n.Text("controls.import_error"))
            }
            this.status.Value := RabbitI18n.Text("messages.imported", Map("count", result))
            return true
        } catch as err {
            this.status.Value := err.Message
            return false
        }
    }

    SubmitDictionaryMaintenance(
        action,
        dictionary_name,
        path,
        success_message,
        failure_message,
        reveal_path := ""
    ) {
        local completion_callback := this.OnDictionaryMaintenanceComplete.Bind(
            this,
            success_message,
            failure_message,
            reveal_path
        )
        if !this.owner.workflow.RunDictionaryMaintenance(
            action,
            dictionary_name,
            path,
            completion_callback
        ) {
            this.status.Value := RabbitI18n.Text("models.maintenance_busy")
            return false
        }
        return true
    }

    OnDictionaryMaintenanceComplete(success_message, failure_message, reveal_path, result, resumed) {
        if !this.owner || this.owner.disposed {
            return
        }
        if result = 0 && resumed {
            this.status.Value := success_message
            if reveal_path && FileExist(reveal_path) {
                Run("explorer.exe /select,`"" . reveal_path . "`"")
            }
        } else {
            this.status.Value := failure_message
        }
    }
}
