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

#Include RabbitApplicationRules.ahk
#Include RabbitClipboardSettings.ahk
#Include RabbitConfigToolTip.ahk
#Include RabbitI18n.ahk
#Include RabbitModelSettingsPage.ahk

class RabbitApplicationSettingsPage extends RabbitModelSettingsPage {
    static HEIGHT := 640
    save_error_key := "controls.applications_save_error"
    factory_method := "CreateApplicationSettingsModel"
    unavailable_key := "controls.applications_unavailable"
    rules := Map()
    changes := Map()
    editing := ""
    loading := false

    RegisterTheme(theme) {
        theme.RegisterSurface(this.process_header, this.mode_header, this.clipboard_header)
    }

    CreateControls() {
        local dark := this.owner.initial_dark_mode
        local surface_options := dark ? " cF0F0F0 Background2B2B2B" : ""
        local columns := [RabbitI18n.Text("controls.process"), RabbitI18n.Text("controls.default_mode"),
            RabbitI18n.Text("controls.clipboard_header")]
        this.group := this.owner.AddGroupBox("x230 y136 w570 h430 Hidden", RabbitI18n.Text("pages.applications"))
        this.process_header := this.owner.AddText("x248 y162 w228 h24 +0x200 Hidden" . surface_options,
            "  " . columns[1])
        this.mode_header := this.owner.AddText("x476 y162 w126 h24 +0x200 Hidden" . surface_options,
            "  " . columns[2])
        this.clipboard_header := this.owner.AddText("x602 y162 w180 h24 +0x200 Hidden" . surface_options,
            "  " . columns[3])
        this.list := this.owner.AddListView(
            (dark ? "x248 y186 w534 h144 -Hdr" : "x248 y162 w534 h168") . " -Multi NoSort Hidden", columns
        )
        this.list.OnEvent("ItemSelect", (ctrl, row, selected) => this.OnApplicationSelection(row, selected))
        this.new_button := this.owner.AddButton("x248 y340 w98 h32 Hidden Disabled", RabbitI18n.Text("controls.new_rule"))
        this.new_button.OnEvent("Click", (*) => this.NewApplicationRule())
        this.reset_button := this.owner.AddButton("x356 y340 w180 h32 Hidden Disabled +0x2000",
            RabbitI18n.Text("controls.reset_rule"))
        this.reset_button.OnEvent("Click", (*) => this.ResetSelectedApplicationRule())
        this.divider := this.owner.AddText("x248 y384 w534 h1 +0x10 Hidden")

        this.process_label := this.owner.AddText("x248 y394 w258 h22 Hidden",
            RabbitI18n.Text("controls.process_filename"))
        this.process := this.owner.AddEdit("x248 y416 w258 r1 -Multi Hidden")
        this.mode_label := this.owner.AddText("x524 y394 w258 h22 Hidden", RabbitI18n.Text("controls.input_mode"))
        this.mode := this.owner.AddDropDownList("x524 y416 w258 Choose1 Hidden", [
            RabbitI18n.Text("controls.mode_unspecified"), RabbitI18n.Text("controls.chinese"),
            RabbitI18n.Text("controls.english")])
        this.clipboard_label := this.owner.AddText("x248 y454 w258 h22 Hidden", RabbitI18n.Text("controls.clipboard"))
        this.clipboard_mode := this.owner.AddDropDownList("x248 y476 w258 Hidden")
        this.length_label := this.owner.AddText("x524 y454 w258 h22 Hidden",
            RabbitI18n.Text("controls.clipboard_length"))
        this.clipboard_length := this.owner.AddEdit("x524 y476 w258 r1 Number -Multi Hidden")
        this.status := this.owner.AddText("x248 y514 w388 h42 Hidden", "")
        this.update_button := this.owner.AddButton("x646 y516 w136 h32 Hidden Disabled +0x2000",
            RabbitI18n.Text("controls.add_rule"))
        this.update_button.OnEvent("Click", (*) => this.StageApplicationRule())
        local control
        for control in [this.process, this.mode, this.clipboard_length] {
            control.OnEvent("Change", (*) => this.OnEditorChanged())
        }
        this.clipboard_mode.OnEvent("Change", (*) => this.OnClipboardModeChanged())
        this.UpdateApplicationConfigToolTips()
    }

    SetVisible(visible) {
        local control
        for control in [this.group, this.list, this.new_button, this.reset_button, this.divider, this.process_label,
            this.process, this.mode_label, this.mode, this.clipboard_label, this.clipboard_mode, this.length_label,
            this.clipboard_length, this.update_button, this.status] {
            control.Visible := visible
        }
        for control in [this.process_header, this.mode_header, this.clipboard_header] {
            control.Visible := visible && this.owner.initial_dark_mode
        }
        if visible && this.model {
            this.RefreshClipboardChoices()
        }
    }

    RefreshClipboardChoices() {
        local selected := this.clipboard_mode.Value
        local length := this.owner.GlobalClipboardLength(this.model.send_by_clipboard_length)
        local choices := RabbitClipboardSettings.Choices()
        choices.InsertAt(1, RabbitI18n.Text("controls.clipboard_global_value",
            Map("value", RabbitClipboardSettings.Describe(length))))
        this.clipboard_mode.Delete()
        this.clipboard_mode.Add(choices)
        this.clipboard_mode.Choose(selected ? selected : 1)
    }

    PopulateSettings() {
        local rule, process_name
        this.loading := true
        try {
            this.RefreshClipboardChoices()
            this.list.Delete()
            ; Draft edits replace whole rules so the loaded values stay available for comparison.
            this.rules := this.model.rules.Clone()
            this.changes := Map()
            for process_name, rule in this.rules {
                this.list.Add("", process_name, this.ModeText(rule), this.ClipboardText(rule))
            }
            this.list.ModifyCol(1, 228)
            this.list.ModifyCol(2, 126)
            this.list.ModifyCol(3, 156)
            this.dirty := false
            this.owner.UpdateApplyButton()
        } finally {
            this.loading := false
        }
        if this.rules.Count {
            this.list.Modify(1, "Select Focus")
            this.OnApplicationSelection(1, true)
        } else {
            this.EditRule("", Map())
            this.status.Value := RabbitI18n.Text("controls.no_rules")
        }
    }

    ModeText(rule) {
        if !rule.Has("ascii_mode") {
            return RabbitI18n.Text("controls.mode_unspecified")
        }
        return rule["ascii_mode"] ? RabbitI18n.Text("controls.english") : RabbitI18n.Text("controls.chinese")
    }

    ClipboardText(rule) {
        return rule.Has("send_by_clipboard_length")
            ? RabbitClipboardSettings.Describe(rule["send_by_clipboard_length"])
            : RabbitI18n.Text("controls.clipboard_global")
    }

    OnApplicationSelection(row, selected) {
        local process_name
        if this.loading || !selected || row < 1 {
            return
        }
        process_name := this.list.GetText(row, 1)
        if this.rules.Has(process_name) {
            this.EditRule(process_name, this.rules[process_name])
        }
    }

    NewApplicationRule() {
        if !this.model {
            return
        }
        this.list.Modify(0, "-Select -Focus")
        this.EditRule("", Map())
        this.process.Focus()
    }

    EditRule(process_name, rule) {
        local existing := process_name != ""
        local length := rule.Get("send_by_clipboard_length", "")
        this.editing := process_name
        this.process.Opt(existing ? "+ReadOnly" : "-ReadOnly")
        this.process.Value := process_name
        this.mode.Choose(rule.Has("ascii_mode") ? (rule["ascii_mode"] ? 3 : 2) : 1)
        this.clipboard_mode.Choose(length = "" ? 1 : 1 + RabbitClipboardSettings.Mode(length))
        this.clipboard_length.Value := length != "" && length > 0 ? length : ""
        this.new_button.Enabled := existing
        this.reset_button.Enabled := existing
        this.update_button.Text := RabbitI18n.Text(existing ? "controls.update_rule" : "controls.add_rule")
        this.UpdateApplicationConfigToolTips(existing ? process_name : "<app.exe>")
        this.OnClipboardModeChanged()
    }

    OnClipboardModeChanged() {
        local enabled := this.clipboard_mode.Value = 4
        this.length_label.Enabled := enabled
        this.clipboard_length.Enabled := enabled
        if this.model && enabled && this.clipboard_length.Value = "" {
            local length := this.owner.GlobalClipboardLength(this.model.send_by_clipboard_length)
            this.clipboard_length.Value := length > 0 ? length : 8
        }
        this.OnEditorChanged()
    }

    OnEditorChanged() {
        if this.loading || !this.model {
            return
        }
        try {
            local rule := this.ReadEditor()
            this.update_button.Enabled := this.editing = "" || this.RuleChanges(this.rules[this.editing], rule).Count > 0
            this.status.Value := ""
        } catch ValueError as err {
            this.update_button.Enabled := false
            this.status.Value := err.Message
        }
    }

    ReadEditor() {
        local rule := Map(), length, original
        local process_name := RabbitApplicationRules.NormalizeProcessName(this.process.Value)
        if !RabbitApplicationRules.IsValidProcessName(process_name) {
            throw ValueError(RabbitI18n.Text("controls.process_required"))
        }
        if this.editing = "" && this.rules.Has(process_name) {
            throw ValueError(RabbitI18n.Text("controls.rule_duplicate"))
        }
        if this.mode.Value > 1 {
            rule["ascii_mode"] := this.mode.Value = 3
        }
        if this.clipboard_mode.Value > 1 {
            length := RabbitClipboardSettings.Read(this.clipboard_mode.Value - 1, this.clipboard_length.Value)
            ; Editing the input mode alone must preserve a manually written negative value.
            original := this.model.rules.Get(process_name, Map()).Get("send_by_clipboard_length", 0)
            rule["send_by_clipboard_length"] := length < 0 && original < 0 ? original : length
        }
        if !rule.Count && this.editing = "" {
            throw ValueError(RabbitI18n.Text("controls.rule_empty"))
        }
        return rule
    }

    RuleChanges(original, rule) {
        local field, changes := Map()
        for field in ["ascii_mode", "send_by_clipboard_length"] {
            if original.Get(field, "") != rule.Get(field, "") {
                changes[field] := rule.Get(field, "")
            }
        }
        return changes
    }

    StageApplicationRule() {
        local rule, process_name, row
        if !this.model {
            return false
        }
        try {
            rule := this.ReadEditor()
        } catch ValueError as err {
            this.status.Value := err.Message
            return false
        }
        process_name := RabbitApplicationRules.NormalizeProcessName(this.process.Value)
        row := this.list.GetNext()
        if this.editing != "" {
            if !row || this.list.GetText(row, 1) != this.editing || process_name != this.editing {
                this.status.Value := RabbitI18n.Text("controls.select_rule")
                return false
            }
            if !rule.Count {
                return this.ResetSelectedApplicationRule()
            }
            this.list.Modify(row, "", process_name, this.ModeText(rule), this.ClipboardText(rule))
        } else {
            row := this.list.Add("", process_name, this.ModeText(rule), this.ClipboardText(rule))
        }
        this.rules[process_name] := rule
        this.list.Modify(row, "Select Focus Vis")
        this.EditRule(process_name, rule)
        this.StageChanges(process_name, rule, RabbitI18n.Text("controls.rules_dirty"))
        return true
    }

    ResetSelectedApplicationRule() {
        local process_name
        local row := this.list.GetNext()
        if !this.model {
            return false
        }
        if !row {
            this.status.Value := RabbitI18n.Text("controls.select_rule")
            return false
        }
        process_name := this.list.GetText(row, 1)
        this.rules.Delete(process_name)
        this.list.Delete(row)
        this.NewApplicationRule()
        this.StageChanges(process_name, Map(), RabbitI18n.Text("controls.reset_pending"))
        return true
    }

    StageChanges(process_name, rule, message) {
        local delta := this.RuleChanges(this.model.rules.Get(process_name, Map()), rule)
        if delta.Count {
            this.changes[process_name] := delta
        } else if this.changes.Has(process_name) {
            this.changes.Delete(process_name)
        }
        this.dirty := this.changes.Count > 0
        this.status.Value := delta.Count ? message : ""
        this.owner.footer_status.Value := this.dirty
            ? RabbitI18n.Text("controls.applications_dirty") : RabbitI18n.Text("controls.save_hint")
        this.owner.UpdateApplyButton()
    }

    UpdateApplicationConfigToolTips(process_name := "<app.exe>") {
        RabbitConfigToolTip.Apply("rabbit", "app_options", this.list, this.new_button, this.process_label,
            this.process, this.update_button, this.reset_button)
        RabbitConfigToolTip.Apply("rabbit", RabbitApplicationRules.Path(process_name, "ascii_mode"),
            this.mode_label, this.mode)
        RabbitConfigToolTip.Apply("rabbit", RabbitApplicationRules.Path(process_name, "send_by_clipboard_length"),
            this.clipboard_label, this.clipboard_mode, this.length_label, this.clipboard_length)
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
