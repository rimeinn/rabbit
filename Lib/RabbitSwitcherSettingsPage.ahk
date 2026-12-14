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

#Include RabbitConfigToolTip.ahk
#Include RabbitDeploymentPlan.ahk
#Include RabbitHotkeyList.ahk
#Include RabbitI18n.ahk
#Include RabbitListReorder.ahk
#Include RabbitModelSettingsPage.ahk
#Include RabbitSchemaSettingsDialog.ahk

class RabbitSwitcherSettingsPage extends RabbitModelSettingsPage {
    save_error_key := "controls.schemes_save_error"
    factory_method := "CreateSwitcherSettingsModel"
    unavailable_key := "controls.schemes_unavailable"
    items := Map()
    option_items := Map()
    option_selection := Map()
    custom_options := Map()
    removed_options := Map()
    loading := false

    ; Leave a padded action row below the switcher tab control.  The nested
    ; downloader tab remains inside the existing input-schemes page so the
    ; root navigation and its persisted page indices stay stable.
    static HEIGHT := 700

    RegisterTheme(theme) {
        theme.RegisterMuted(
            this.schema_help,
            this.preview,
            this.save_help,
            this.option_note
        )
        this.depot_tab.RegisterTheme(theme)
        theme.RegisterSurface(this.list_header)
        theme.RegisterSurface(
            this.option_name_header,
            this.option_source_header
        )
    }

    __New(owner, depot_tab) {
        super.__New(owner)
        this.depot_tab := depot_tab
    }

    Dispose() {
        if HasProp(this, "hotkeys") {
            this.hotkeys.Dispose()
        }
        this.depot_tab := 0
        super.Dispose()
    }

    CreateControls() {
        this.status := this.owner.AddText("x230 y628 w570 h18 Hidden", "")
        local surface_options := this.owner.initial_dark_mode ? " cF0F0F0 Background2B2B2B" : ""
        this.tabs := this.owner.AddTab3(
            "x230 y136 w570 h450 Hidden"
                . (this.owner.initial_dark_mode ? " cF0F0F0 Background202020" : ""),
            [RabbitI18n.Text("controls.schemes"), RabbitI18n.Text("controls.scheme_menu"),
                RabbitI18n.Text("controls.more_schemes")]
        )
        this.tabs.OnEvent("Change", (*) => this.OnTabChanged())

        this.tabs.UseTab(1)
        this.list_header := this.owner.AddText(
            "x254 y174 w250 h24 Center +0x200 Hidden" . surface_options,
            RabbitI18n.Text("controls.scheme_name")
        )
        this.list := this.owner.AddListView(
            (this.owner.initial_dark_mode ? "x254 y198 w250 h250 -Hdr" : "x254 y174 w250 h274")
                . " Checked NoSort -Multi Hidden",
            [RabbitI18n.Text("controls.scheme_name")]
        )
        this.list.OnEvent(
            "ItemSelect",
            (ctrl, row, selected) => selected ? this.OnSwitcherSchemaSelected(row) : 0
        )
        this.list.OnEvent(
            "ItemCheck",
            (ctrl, row, checked) => this.OnSwitcherSchemaCheck(row, checked)
        )
        RabbitListReorder.Attach(this.list, this.MoveSwitcherSchema.Bind(this), this.GetCheckedSwitcherRows.Bind(this))
        this.details := this.owner.AddText(
            "x526 y174 w248 h274 Hidden",
            RabbitI18n.Text("controls.scheme_hint")
        )
        this.move_up := this.owner.AddButton("x254 y456 w84 h30 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.move_up"))
        this.move_up.OnEvent("Click", (*) => this.MoveSwitcherSchema(-1))
        this.move_down := this.owner.AddButton("x348 y456 w84 h30 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.move_down"))
        this.move_down.OnEvent("Click", (*) => this.MoveSwitcherSchema(1))
        this.schema_settings := this.owner.AddButton(
            "x654 y456 w120 h30 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.scheme_settings")
        )
        this.schema_settings.OnEvent("Click", (*) => this.OpenSelectedSchemaSettings())
        this.fix_order := this.owner.AddCheckbox(
            "x254 y496 w510 h24 Hidden",
            RabbitI18n.Text("controls.always_first")
        )
        this.fix_order.OnEvent("Click", (*) => this.MarkSwitcherDirty())
        this.schema_help := this.owner.AddText(
            "x254 y526 w520 h32 cGray Hidden",
            RabbitI18n.Text("controls.restore_scheme_hint")
        )
        this.schema_controls := [
            this.list_header,
            this.list,
            this.details,
            this.move_up,
            this.move_down,
            this.schema_settings,
            this.fix_order,
            this.schema_help,
        ]

        this.tabs.UseTab(2)
        this.caption_label := this.owner.AddText("x254 y174 w88 h24 Hidden", RabbitI18n.Text("controls.menu_title"))
        this.caption := this.owner.AddEdit("x344 y170 w430 r1 -Multi Hidden")
        this.caption.OnEvent("Change", (*) => this.MarkSwitcherDirty())
        this.hotkeys_label := this.owner.AddText("x254 y206 w88 h24 Hidden", RabbitI18n.Text("controls.hotkeys"))
        this.hotkeys := RabbitHotkeyList(this.owner, 344, 202, this.status, this.MarkSwitcherDirty.Bind(this))
        this.fold_options := this.owner.AddCheckbox("x254 y234 w208 h24 Hidden",
            RabbitI18n.Text("controls.fold_options"))
        this.fold_options.OnEvent("Click", (*) => this.OnSwitcherFoldChanged())
        this.abbreviate_options := this.owner.AddCheckbox("x478 y234 w208 h24 Hidden",
            RabbitI18n.Text("controls.abbreviate"))
        this.abbreviate_options.OnEvent("Click", (*) => this.OnSwitcherDisplayChanged())
        this.prefix_label := this.owner.AddText("x254 y270 w48 h24 Hidden", RabbitI18n.Text("controls.prefix"))
        this.prefix := this.owner.AddEdit("x304 y266 w100 r1 -Multi Hidden")
        this.prefix.OnEvent("Change", (*) => this.OnSwitcherDisplayChanged())
        this.separator_label := this.owner.AddText("x416 y270 w64 h24 Hidden", RabbitI18n.Text("controls.separator"))
        this.separator := this.owner.AddEdit("x482 y266 w100 r1 -Multi Hidden")
        this.separator.OnEvent("Change", (*) => this.OnSwitcherDisplayChanged())
        this.suffix_label := this.owner.AddText("x594 y270 w48 h24 Hidden", RabbitI18n.Text("controls.suffix"))
        this.suffix := this.owner.AddEdit("x644 y266 w130 r1 -Multi Hidden")
        this.suffix.OnEvent("Change", (*) => this.OnSwitcherDisplayChanged())
        this.preview := this.owner.AddText("x254 y298 w520 h24 cGray Hidden", "")

        this.save_group := this.owner.AddGroupBox("x246 y326 w538 h228 Hidden", RabbitI18n.Text("controls.remember"))
        this.save_help := this.owner.AddText(
            "x260 y348 w510 h38 cGray Hidden",
            RabbitI18n.Text("controls.remember_hint")
        )
        this.save_list := this.owner.AddListView(
            (this.owner.initial_dark_mode ? "x260 y408 w510 h92 -Hdr" : "x260 y384 w510 h116")
                . " Checked NoSort -Multi Hidden",
            [RabbitI18n.Text("controls.option_id"), RabbitI18n.Text("controls.source")]
        )
        this.option_name_header := this.owner.AddText(
            "x260 y384 w232 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.option_id")
        )
        this.option_source_header := this.owner.AddText(
            "x492 y384 w278 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.source")
        )
        this.save_list.OnEvent(
            "ItemCheck",
            (ctrl, row, checked) => this.OnSwitcherOptionCheck(row, checked)
        )
        this.option_add := this.owner.AddButton("x260 y510 w92 h30 Hidden +0x2000",
            RabbitI18n.Text("controls.add_custom"))
        this.option_add.OnEvent("Click", (*) => this.AddSwitcherOption())
        this.option_delete := this.owner.AddButton("x362 y510 w92 h30 Hidden +0x2000",
            RabbitI18n.Text("controls.delete"))
        this.option_delete.OnEvent("Click", (*) => this.DeleteSwitcherOption())
        this.option_note := this.owner.AddText(
            "x468 y512 w302 h34 cGray Hidden",
            RabbitI18n.Text("controls.remember_menu_only")
        )
        this.menu_controls := [
            this.caption_label,
            this.caption,
            this.hotkeys_label,
            this.fold_options,
            this.abbreviate_options,
            this.prefix_label,
            this.prefix,
            this.separator_label,
            this.separator,
            this.suffix_label,
            this.suffix,
            this.preview,
            this.save_group,
            this.save_help,
            this.save_list,
            this.option_add,
            this.option_delete,
            this.option_note,
        ]
        if this.owner.initial_dark_mode {
            this.menu_controls.InsertAt(
                1,
                this.option_name_header,
                this.option_source_header
            )
        }

        this.tabs.UseTab(3)
        this.depot_tab.CreateControls()
        this.tabs.UseTab()
        this.ApplySwitcherConfigToolTips()
    }

    ApplySwitcherConfigToolTips() {
        RabbitConfigToolTip.Apply("default", "schema_list", this.list_header, this.list,
            this.move_up, this.move_down)
        RabbitConfigToolTip.Apply("default", "switcher/fix_schema_list_order", this.fix_order)
        RabbitConfigToolTip.Apply("default", "switcher/caption", this.caption_label, this.caption)
        RabbitConfigToolTip.Apply("default", "switcher/hotkeys", this.hotkeys_label, this.hotkeys.entry.edit)
        RabbitConfigToolTip.Apply("default", "switcher/fold_options", this.fold_options)
        RabbitConfigToolTip.Apply("default", "switcher/abbreviate_options", this.abbreviate_options)
        RabbitConfigToolTip.Apply("default", "switcher/option_list_prefix", this.prefix_label, this.prefix)
        RabbitConfigToolTip.Apply("default", "switcher/option_list_separator",
            this.separator_label, this.separator)
        RabbitConfigToolTip.Apply("default", "switcher/option_list_suffix", this.suffix_label, this.suffix)
        RabbitConfigToolTip.Apply("default", "switcher/save_options", this.save_group,
            this.save_list, this.option_add, this.option_delete)
    }

    SetVisible(visible) {
        this.tabs.Visible := visible
        this.SetTabControlsVisible(visible)
        this.status.Visible := visible
        if visible && this.tabs.Value = 3 {
            this.depot_tab.EnsureSettings()
        }
    }

    SetTabControlsVisible(visible) {
        local schema_visible := visible && this.tabs.Value = 1
        local menu_visible := visible && this.tabs.Value = 2
        local depot_visible := visible && this.tabs.Value = 3
        this.hotkeys.SetVisible(menu_visible)
        for ctrl in this.schema_controls {
            ctrl.Visible := schema_visible && (ctrl != this.list_header || this.owner.initial_dark_mode)
        }
        for ctrl in this.menu_controls {
            ctrl.Visible := menu_visible
        }
        this.depot_tab.SetVisible(depot_visible)
    }

    OnTabChanged() {
        if this.tabs.Value = 2 {
            this.RefreshSwitcherOptions()
        } else if this.tabs.Value = 3 {
            this.depot_tab.EnsureSettings()
        }
        this.SetTabControlsVisible(this.tabs.Visible)
    }

    RefreshInstalledSchemas() {
        local draft := 0, old_model := this.model, refreshed_model := 0
        local was_dirty := this.dirty
        if !this.owner || this.owner.disposed || !this.owner.workflow || !HasMethod(this.owner.workflow, "CreateSwitcherSettingsModel") {
            return false
        }
        if old_model && was_dirty {
            draft := this.GetValues(false)
        }
        try {
            refreshed_model := this.owner.workflow.CreateSwitcherSettingsModel()
            if !refreshed_model {
                return false
            }
            if draft && HasMethod(refreshed_model, "SetCurrentValues") {
                refreshed_model.SetCurrentValues(draft)
            } else if draft {
                throw Error(RabbitI18n.Text("models.switcher_read"))
            }
            this.model := refreshed_model
            this.PopulateSettings()
            if was_dirty {
                this.dirty := true
                this.status.Value := RabbitI18n.Text("controls.schemes_dirty")
                this.owner.footer_status.Value := RabbitI18n.Text("controls.schemes_dirty")
                this.owner.UpdateApplyButton()
            }
            if old_model && old_model !== refreshed_model && HasMethod(old_model, "Dispose") {
                try old_model.Dispose()
            }
            return true
        } catch {
            this.model := old_model
            this.dirty := was_dirty
            if refreshed_model && refreshed_model !== old_model && HasMethod(refreshed_model, "Dispose") {
                try refreshed_model.Dispose()
            }
            if old_model && draft && HasMethod(old_model, "SetCurrentValues") {
                try {
                    old_model.SetCurrentValues(draft)
                    this.PopulateSettings()
                    this.dirty := true
                    this.owner.UpdateApplyButton()
                }
            }
            return false
        }
    }

    ResetAfterInstall() {
        this.DetachModel()
        this.dirty := false
        this.items := Map()
        this.option_items := Map()
        this.option_selection := Map()
        this.custom_options := Map()
        this.removed_options := Map()
    }

    PopulateSettings() {
        local option_name, row
        this.loading := true
        try {
            this.items := Map()
            this.list.Delete()
            for item in this.model.items {
                row := this.list.Add(item.selected ? "Check" : "", item.name)
                this.items[row] := item
            }
            this.list.ModifyCol(1, 228)
            this.hotkeys.Value := this.model.hotkeys
            this.caption.Value := this.model.caption
            this.fold_options.Value := this.model.fold_options
            this.abbreviate_options.Value := this.model.abbreviate_options
            this.prefix.Value := this.model.option_list_prefix
            this.suffix.Value := this.model.option_list_suffix
            this.separator.Value := this.model.option_list_separator
            this.fix_order.Value := this.model.fix_schema_list_order
            this.option_selection := Map()
            this.custom_options := Map()
            this.removed_options := Map()
            for option_name in this.model.save_options {
                this.option_selection[option_name] := true
            }
            this.RefreshSwitcherOptions()
            this.UpdateSwitcherFoldControls()
            this.UpdateSwitcherPreview()
            this.dirty := false
            this.owner.UpdateApplyButton()
            this.status.Value := ""
            if this.list.GetCount() > 0 {
                this.list.Modify(1, "Select Focus")
                this.ShowSwitcherDetails(1)
                this.UpdateSwitcherMoveButtons(1)
                this.UpdateSwitcherSchemaSettingsButton(1)
            } else {
                this.UpdateSwitcherSchemaSettingsButton()
            }
        } finally {
            this.loading := false
        }
    }

    RefreshSwitcherOptions() {
        local existing_names := Map()
        local item, option_name, row
        local option_items := []
        local visible_items := []
        local was_loading := this.loading
        if !HasProp(this, "save_list") || !this.model {
            return
        }
        this.loading := true
        try {
            if HasMethod(this.model, "GetOptionItems") {
                option_items := this.model.GetOptionItems(this.SelectedSchemaIds())
            }
            for item in option_items {
                if item.custom && this.removed_options.Has(item.name) {
                    continue
                }
                visible_items.Push(item)
                existing_names[item.name] := true
                if !this.option_selection.Has(item.name) {
                    this.option_selection[item.name] := !!item.selected
                }
                if item.custom {
                    this.custom_options[item.name] := true
                }
            }
            for option_name in this.custom_options {
                if !existing_names.Has(option_name) {
                    visible_items.Push({
                        name: option_name,
                        source: RabbitI18n.Text("controls.custom"),
                        custom: true,
                        selected: this.option_selection.Has(option_name)
                            && this.option_selection[option_name],
                    })
                }
            }

            this.option_items := Map()
            this.save_list.Delete()
            for item in visible_items {
                row := this.save_list.Add(
                    this.option_selection.Has(item.name)
                        && this.option_selection[item.name] ? "Check" : "",
                    item.name,
                    item.source
                )
                this.option_items[row] := item
            }
            this.save_list.ModifyCol(1, 232)
            this.save_list.ModifyCol(2, 250)
        } finally {
            this.loading := was_loading
        }
    }

    OnSwitcherOptionCheck(row, checked) {
        if this.loading || !this.option_items.Has(row) {
            return
        }
        this.option_selection[this.option_items[row].name] := !!checked
        this.MarkSwitcherDirty()
    }

    AddSwitcherOption() {
        local item, name, option_row, result
        result := InputBox(
            RabbitI18n.Text("controls.option_prompt"),
            RabbitI18n.Text("controls.option_title"),
            "w420 h150"
        )
        if result.Result != "OK" {
            return
        }
        name := Trim(result.Value)
        if !name || RegExMatch(name, "[\s/]") {
            this.owner.ShowMessage(RabbitI18n.Text("controls.option_invalid"), RabbitI18n.Text("about.message_title"), "Ok Icon!")
            return
        }
        for option_row, item in this.option_items {
            if item.name = name {
                this.owner.ShowMessage(RabbitI18n.Text("controls.option_exists"), RabbitI18n.Text("about.message_title"), "Ok Icon!")
                return
            }
        }
        this.custom_options[name] := true
        if this.removed_options.Has(name) {
            this.removed_options.Delete(name)
        }
        this.option_selection[name] := true
        this.RefreshSwitcherOptions()
        this.MarkSwitcherDirty()
    }

    DeleteSwitcherOption() {
        local item, row := this.save_list.GetNext(0)
        if !row || !this.option_items.Has(row) {
            return
        }
        item := this.option_items[row]
        if !item.custom {
            this.owner.ShowMessage(RabbitI18n.Text("controls.option_builtin"), RabbitI18n.Text("about.message_title"), "Ok Icon!")
            return
        }
        this.custom_options.Delete(item.name)
        this.option_selection.Delete(item.name)
        this.removed_options[item.name] := true
        this.RefreshSwitcherOptions()
        this.MarkSwitcherDirty()
    }

    OnSwitcherFoldChanged() {
        this.UpdateSwitcherFoldControls()
        this.OnSwitcherDisplayChanged()
    }

    OnSwitcherDisplayChanged() {
        this.UpdateSwitcherPreview()
        this.MarkSwitcherDirty()
    }

    UpdateSwitcherFoldControls() {
        local enabled := !!this.fold_options.Value
        this.abbreviate_options.Enabled := enabled
        this.prefix.Enabled := enabled
        this.separator.Enabled := enabled
        this.suffix.Enabled := enabled
    }

    UpdateSwitcherPreview() {
        local suffix := this.abbreviate_options.Value ? "_abbr" : ""
        local labels := [
            RabbitI18n.Text("frontend.chinese" . suffix),
            RabbitI18n.Text("frontend.half" . suffix),
            RabbitI18n.Text("frontend.simplified" . suffix)
        ]
        this.preview.Value := RabbitI18n.Text("messages.summary", Map("summary", this.prefix.Value
            . labels[1] . this.separator.Value . labels[2]
            . this.separator.Value . labels[3] . this.suffix.Value))
    }

    ShowSwitcherDetails(row) {
        local details, item
        if row < 1 || !this.items.Has(row) {
            return
        }
        item := this.items[row]
        details := item.name
        if item.author {
            details .= "`r`n`r`n" . item.author
        }
        if item.description {
            details .= "`r`n`r`n" . item.description
        }
        this.details.Value := details
    }

    OnSwitcherSchemaSelected(row) {
        this.ShowSwitcherDetails(row)
        this.UpdateSwitcherMoveButtons(row)
        this.UpdateSwitcherSchemaSettingsButton(row)
    }

    UpdateSwitcherSchemaSettingsButton(row := 0) {
        local item
        if !row {
            row := this.list.GetNext(0)
        }
        if !row || !this.items.Has(row) {
            this.schema_settings.Enabled := false
            return
        }
        item := this.items[row]
        this.schema_settings.Enabled := RegExMatch(item.id, "^[A-Za-z0-9][A-Za-z0-9_.-]*$")
    }

    OpenSelectedSchemaSettings() {
        local async_deployment, deployment_plan, item, model := 0
        local row := this.list.GetNext(0)
        if !row || !this.items.Has(row) || !this.owner.workflow
            || !HasMethod(this.owner.workflow, "CreateSchemaSettingsModel") {
            this.status.Value := RabbitI18n.Text("controls.scheme_settings_unavailable")
            return false
        }
        item := this.items[row]
        try {
            model := this.owner.workflow.CreateSchemaSettingsModel(item.id)
            if !model.Load() {
                deployment_plan := RabbitDeploymentPlan.SchemaConfig(item.id)
                async_deployment := HasMethod(this.owner.workflow, "Submit")
                if async_deployment {
                    if this.owner.Deploy(
                        deployment_plan,
                        this.OnSchemaSettingsDeploymentComplete.Bind(this, model, item)
                    ) != 0 {
                        this.status.Value := RabbitI18n.Text("controls.scheme_settings_read_error")
                        return false
                    }
                    this.status.Value := RabbitI18n.Text("controls.working")
                    return true
                }
                if this.owner.Deploy(deployment_plan) != 0 || !model.Load() {
                    this.status.Value := RabbitI18n.Text("controls.scheme_settings_read_error")
                    return false
                }
            }
            return this.ShowSchemaSettingsDialog(model, item)
        } catch as err {
            this.status.Value := err.Message
            return false
        }
    }

    OnSchemaSettingsDeploymentComplete(model, item, result, resumed) {
        if !this.owner || this.owner.disposed {
            return
        }
        try {
            if result != 0 || !resumed || !model.Load() {
                this.status.Value := RabbitI18n.Text("controls.scheme_settings_read_error")
                return
            }
            this.ShowSchemaSettingsDialog(model, item)
        } catch as err {
            this.status.Value := err.Message
        }
    }

    ShowSchemaSettingsDialog(model, item) {
        local dialog := 0, values
        try {
            dialog := RabbitSchemaSettingsDialog(
                this.owner,
                model,
                item.name,
                this.owner.window_theme.dark_mode_reader
            )
            values := dialog.ShowModal()
            dialog := 0
            if !values {
                return true
            }
            if !this.owner.TryBeginParentOperation() {
                return false
            }
            try {
                if !model.Save(values.values, values.reset_fields) {
                    this.status.Value := RabbitI18n.Text("controls.scheme_settings_save_error")
                    return false
                }
                if this.owner.Deploy(RabbitDeploymentPlan.SchemaConfig(item.id)) != 0 {
                    this.status.Value := RabbitI18n.Text("controls.redeploy_error")
                    return false
                }
                this.status.Value := RabbitI18n.Text("controls.scheme_settings_saved", Map("schema", item.name))
                return true
            } finally {
                this.owner.EndParentOperation()
            }
        } catch as err {
            this.status.Value := err.Message
            return false
        } finally {
            if dialog {
                dialog.Dispose()
            }
        }
    }

    OnSwitcherSchemaCheck(row, checked) {
        if this.loading {
            return
        }
        this.list.Modify(row, "Select Focus")
        this.MarkSwitcherDirty()
        this.UpdateSwitcherMoveButtons(row, checked)
    }

    GetCheckedSwitcherRows() {
        local row := 0
        local rows := []
        while (row := this.list.GetNext(row, "Checked")) {
            rows.Push(row)
        }
        return rows
    }

    UpdateSwitcherMoveButtons(row := 0, checked := -1) {
        local checked_index, checked_row, insert_at := 0, index := 0
        local rows := this.GetCheckedSwitcherRows()
        if !row {
            row := this.list.GetNext(0)
        }
        if checked = 0 {
            this.move_up.Enabled := false
            this.move_down.Enabled := false
            return
        }
        if checked < 0 && this.list.GetNext(Max(0, row - 1), "Checked") != row {
            this.move_up.Enabled := false
            this.move_down.Enabled := false
            return
        }
        for checked_index, checked_row in rows {
            if checked_row = row {
                index := checked_index
                break
            }
        }
        if !index && checked > 0 {
            insert_at := rows.Length + 1
            for checked_index, checked_row in rows {
                if row < checked_row {
                    insert_at := checked_index
                    break
                }
            }
            rows.InsertAt(insert_at, row)
            for checked_index, checked_row in rows {
                if checked_row = row {
                    index := checked_index
                    break
                }
            }
        }
        this.move_up.Enabled := index > 1
        this.move_down.Enabled := index > 0 && index < rows.Length
    }

    MoveSwitcherSchema(direction) {
        local checked_index, checked_row, current_item, index := 0
        local row := this.list.GetNext(0)
        local rows := this.GetCheckedSwitcherRows()
        local target_row
        if !row || !direction {
            return false
        }
        for checked_index, checked_row in rows {
            if checked_row = row {
                index := checked_index
                break
            }
        }
        if !index || index + direction < 1 || index + direction > rows.Length {
            return false
        }
        target_row := rows[index + direction]
        current_item := this.items[row]
        ; Keep unchecked slots fixed when dragging through several selected schemas.
        local step := direction > 0 ? 1 : -1
        Loop Abs(direction) {
            row := rows[index]
            index += step
            this.items[row] := this.items[rows[index]]
            this.list.Modify(row, "", this.items[row].name)
        }
        this.items[target_row] := current_item
        this.list.Modify(target_row, "Select Focus Vis", this.items[target_row].name)
        this.ShowSwitcherDetails(target_row)
        this.UpdateSwitcherMoveButtons(target_row)
        this.MarkSwitcherDirty()
        return true
    }

    MarkSwitcherDirty() {
        if this.loading || !this.model {
            return
        }
        this.dirty := true
        this.owner.footer_status.Value := RabbitI18n.Text("controls.schemes_dirty")
        this.owner.UpdateApplyButton()
    }

    SelectedSchemaIds() {
        local ids := []
        local row := 0
        while (row := this.list.GetNext(row, "Checked")) {
            if this.items.Has(row) {
                ids.Push(this.items[row].id)
            }
        }
        return ids
    }

    GetValues(validate := true) {
        local save_options := []
        local row := 0
        if validate && !Trim(this.caption.Value) {
            throw ValueError(RabbitI18n.Text("controls.caption_required"))
        }
        while (row := this.save_list.GetNext(row, "Checked")) {
            if this.option_items.Has(row) {
                save_options.Push(this.option_items[row].name)
            }
        }
        return {
            schema_ids: this.SelectedSchemaIds(),
            hotkeys: Trim(this.hotkeys.Value),
            caption: this.caption.Value,
            save_options: save_options,
            fold_options: !!this.fold_options.Value,
            abbreviate_options: !!this.abbreviate_options.Value,
            option_list_prefix: this.prefix.Value,
            option_list_suffix: this.suffix.Value,
            option_list_separator: this.separator.Value,
            fix_schema_list_order: !!this.fix_order.Value,
        }
    }

    SelectedTab() {
        return this.tabs.Value
    }

    SelectTab(index) {
        this.tabs.Choose(index)
        this.OnTabChanged()
    }

    PrepareSave(plan := 0) {
        local values := this.GetValues()
        if !values.schema_ids.Length {
            throw ValueError(RabbitI18n.Text("controls.need_scheme"))
        }
        if plan {
            plan.Merge(this.model.GetDeploymentPlan(values))
        }
        return values
    }

    Save(values, installing := false) {
        return installing ? this.model.Save(values, true) : this.model.Save(values)
    }

    AcceptSave() {
        this.dirty := false
        this.status.Value := RabbitI18n.Text("controls.schemes_saved")
        return false
    }
}
