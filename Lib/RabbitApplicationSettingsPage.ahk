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

#Include RabbitApplicationAsciiRules.ahk
#Include RabbitConfigToolTip.ahk
#Include RabbitI18n.ahk
#Include RabbitModelSettingsPage.ahk

class RabbitApplicationSettingsPage extends RabbitModelSettingsPage {
    save_error_key := "controls.applications_save_error"
    factory_method := "CreateApplicationSettingsModel"
    unavailable_key := "controls.applications_unavailable"
    rules := Map()
    changes := Map()
    loading := false

    RegisterTheme(theme) {
        theme.RegisterSurface(
            this.process_header,
            this.mode_header
        )
    }

    CreateControls() {
        local surface_options := this.owner.initial_dark_mode ? " cF0F0F0 Background2B2B2B" : ""
        this.group := this.owner.AddGroupBox("x230 y136 w570 h290 Hidden", RabbitI18n.Text("pages.applications"))
        this.process_header := this.owner.AddText(
            "x254 y174 w210 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.process")
        )
        this.mode_header := this.owner.AddText(
            "x464 y174 w110 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.default_mode")
        )
        this.list := this.owner.AddListView(
            (this.owner.initial_dark_mode ? "x254 y198 w320 h150 -Hdr" : "x254 y174 w320 h174")
                . " -Multi NoSort Hidden",
            [RabbitI18n.Text("controls.process"), RabbitI18n.Text("controls.default_mode")]
        )
        this.list.OnEvent(
            "ItemSelect",
            (ctrl, row, selected) => this.OnApplicationSelection(row, selected)
        )
        this.process_label := this.owner.AddText("x596 y176 w178 h22 Hidden",
            RabbitI18n.Text("controls.process_filename"))
        this.process := this.owner.AddEdit("x596 y200 w178 r1 -Multi Hidden")
        this.mode_label := this.owner.AddText("x596 y238 w178 h22 Hidden", RabbitI18n.Text("controls.input_mode"))
        this.mode := this.owner.AddDropDownList("x596 y262 w178 Choose2 Hidden", [RabbitI18n.Text("controls.chinese"), RabbitI18n.Text("controls.english")])
        this.update_button := this.owner.AddButton("x596 y304 w178 h32 Hidden +0x2000",
            RabbitI18n.Text("controls.update_rule"))
        this.update_button.OnEvent("Click", (*) => this.StageApplicationRule())
        this.reset_button := this.owner.AddButton("x596 y346 w178 h32 Hidden +0x2000",
            RabbitI18n.Text("controls.reset_rule"))
        this.reset_button.OnEvent("Click", (*) => this.ResetSelectedApplicationRule())
        this.status := this.owner.AddText("x254 y390 w320 h24 Hidden", "")
        this.UpdateApplicationConfigToolTips()
    }

    SetVisible(visible) {
        this.group.Visible := visible
        this.process_header.Visible := visible && this.owner.initial_dark_mode
        this.mode_header.Visible := visible && this.owner.initial_dark_mode
        this.list.Visible := visible
        this.process_label.Visible := visible
        this.process.Visible := visible
        this.mode_label.Visible := visible
        this.mode.Visible := visible
        this.update_button.Visible := visible
        this.reset_button.Visible := visible
        this.status.Visible := visible
    }

    PopulateSettings() {
        local ascii_mode, process_name
        local first_row := 0
        this.loading := true
        try {
            this.list.Delete()
            this.rules := Map()
            this.changes := Map()
            for process_name, ascii_mode in this.model.rules {
                this.rules[process_name] := ascii_mode
                if !first_row {
                    first_row := this.list.Add("", process_name, this.ApplicationModeText(ascii_mode))
                } else {
                    this.list.Add("", process_name, this.ApplicationModeText(ascii_mode))
                }
            }
            this.list.ModifyCol(1, 210)
            this.list.ModifyCol(2, 86)
            this.process.Value := ""
            this.mode.Choose(2)
            this.dirty := false
            this.owner.UpdateApplyButton()
            this.status.Value := this.rules.Count ? "" : RabbitI18n.Text("controls.no_rules")
        } finally {
            this.loading := false
        }
        if first_row {
            this.list.Modify(first_row, "Select Focus")
            this.OnApplicationSelection(first_row, true)
        }
    }

    ApplicationModeText(ascii_mode) {
        return ascii_mode ? RabbitI18n.Text("controls.english") : RabbitI18n.Text("controls.chinese")
    }

    OnApplicationSelection(row, selected) {
        local process_name
        if this.loading || !selected || row < 1 {
            return
        }
        process_name := this.list.GetText(row, 1)
        if !this.rules.Has(process_name) {
            return
        }
        this.process.Value := process_name
        this.mode.Choose(this.rules[process_name] ? 2 : 1)
        this.UpdateApplicationConfigToolTips(process_name)
    }

    StageApplicationRule() {
        local ascii_mode, process_name, row
        if !this.model {
            return false
        }
        process_name := RabbitApplicationAsciiRules.NormalizeProcessName(this.process.Value)
        if !RabbitApplicationAsciiRules.IsValidProcessName(process_name) {
            this.status.Value := RabbitI18n.Text("controls.process_required")
            return false
        }
        ascii_mode := this.mode.Value = 2
        row := this.FindApplicationRow(process_name)
        if row {
            this.list.Modify(row, "", process_name, this.ApplicationModeText(ascii_mode))
        } else {
            row := this.list.Add("", process_name, this.ApplicationModeText(ascii_mode))
        }
        this.rules[process_name] := ascii_mode
        this.changes[process_name] := { reset: false, ascii_mode: ascii_mode }
        this.process.Value := process_name
        this.list.Modify(row, "Select Focus Vis")
        this.UpdateApplicationConfigToolTips(process_name)
        this.MarkApplicationDirty(RabbitI18n.Text("controls.rules_dirty"))
        return true
    }

    ResetSelectedApplicationRule() {
        local process_name
        local row := this.list.GetNext(0)
        if !this.model {
            return false
        }
        if !row {
            this.status.Value := RabbitI18n.Text("controls.select_rule")
            return false
        }
        process_name := this.list.GetText(row, 1)
        this.changes[process_name] := { reset: true }
        this.rules.Delete(process_name)
        this.list.Delete(row)
        this.process.Value := ""
        this.mode.Choose(2)
        this.UpdateApplicationConfigToolTips()
        this.MarkApplicationDirty(RabbitI18n.Text("controls.reset_pending"))
        return true
    }

    UpdateApplicationConfigToolTips(process_name := "<程序名>") {
        local path := RabbitApplicationAsciiRules.Path(process_name)
        RabbitConfigToolTip.Apply("rabbit", path, this.list, this.process_label,
            this.process, this.mode_label, this.mode,
            this.update_button, this.reset_button)
    }

    FindApplicationRow(process_name) {
        Loop this.list.GetCount() {
            if this.list.GetText(A_Index, 1) = process_name {
                return A_Index
            }
        }
        return 0
    }

    MarkApplicationDirty(message) {
        this.dirty := true
        this.status.Value := message
        this.owner.footer_status.Value := RabbitI18n.Text("controls.applications_dirty")
        this.owner.UpdateApplyButton()
    }

    PrepareSave(plan) {
        plan.RequireRabbitConfig()
        return this.changes
    }

    Save(changes) {
        return this.model.Save(changes)
    }

    AcceptSave() {
        this.dirty := false
        this.changes := Map()
        this.status.Value := RabbitI18n.Text("controls.applications_saved")
        return true
    }

    Reload() {
        if !this.model.Load() {
            throw Error(RabbitI18n.Text("controls.rules_reload_error"))
        }
        this.PopulateSettings()
        this.status.Value := RabbitI18n.Text("controls.applications_saved")
    }
}
