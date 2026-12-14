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
#Include RabbitConfigValue.ahk
#Include RabbitHotkeyRecorder.ahk
#Include RabbitI18n.ahk
#Include RabbitListReorder.ahk
#Include RabbitKeyBindingDialog.ahk
#Include RabbitMenuSettings.ahk
#Include RabbitModelSettingsPage.ahk
#Include RabbitPunctuatorMap.ahk
#Include RabbitPunctuatorMapDialog.ahk
#Include RabbitRecognizerPatterns.ahk
#Include RabbitRecognizerPatternsDialog.ahk
#Include RabbitStringListItemDialog.ahk

class RabbitBehaviorSettingsPage extends RabbitModelSettingsPage {
    save_error_key := "controls.behavior_save_error"
    factory_method := "CreateBehaviorSettingsModel"
    unavailable_key := "controls.behavior_unavailable"
    loading := false
    bindings := []
    menu_labels_reset := false
    punctuator_maps := Map()
    punctuator_reset_fields := Map()
    recognizer_patterns := Map()
    recognizer_reset_fields := Map()

    static HEIGHT := 666
    static SWITCH_ACTION_VALUES := [
        "noop",
        "inline_ascii",
        "commit_text",
        "commit_code",
        "clear",
        "set_ascii_mode",
        "unset_ascii_mode",
    ]
    static SWITCH_ACTION_LABELS => [
        RabbitI18n.Text("controls.noop"),
        RabbitI18n.Text("controls.inline_ascii"),
        RabbitI18n.Text("controls.commit_text"),
        RabbitI18n.Text("controls.commit_code"),
        RabbitI18n.Text("controls.clear_input"),
        RabbitI18n.Text("controls.set_ascii"),
        RabbitI18n.Text("controls.unset_ascii"),
    ]
    static CAPS_LOCK_ACTION_VALUES := ["noop", "commit_text", "commit_code", "clear"]
    static CAPS_LOCK_ACTION_LABELS => [RabbitI18n.Text("controls.noop"), RabbitI18n.Text("controls.commit_text"), RabbitI18n.Text("controls.commit_code"), RabbitI18n.Text("controls.clear_input")]

    RegisterTheme(theme) {
        local path
        theme.RegisterMuted(this.menu_help, this.binding_help)
        for path in RabbitPunctuatorMap.PATHS {
            theme.RegisterMuted(this.punctuator_control_map[path].summary)
        }
        theme.RegisterMuted(this.recognizer_control_map.patterns.summary)
        theme.RegisterSurface(
            this.binding_accept_header,
            this.binding_when_header,
            this.binding_action_header
        )
    }

    CreateControls() {
        local controls, key
        local surface_options := this.owner.initial_dark_mode ? " cF0F0F0 Background2B2B2B" : ""
        this.tabs := this.owner.AddTab3(
            "x230 y136 w570 h456 Hidden"
                . (this.owner.initial_dark_mode ? " cF0F0F0 Background202020" : ""),
            [RabbitI18n.Text("controls.general"), RabbitI18n.Text("controls.key_bindings"),
                RabbitI18n.Text("menu.tab"), RabbitI18n.Text("punctuator.tab"),
                RabbitI18n.Text("recognizer.tab")]
        )
        this.tabs.OnEvent("Change", (*) => this.OnTabChanged())

        this.tabs.UseTab(1)
        this.language_label := this.owner.AddText("x260 y174 w100 h22 Hidden", RabbitI18n.Text("language.label"))
        this.language_choice := this.owner.AddDropDownList("x366 y170 w250 Hidden")
        this.PopulateLanguageChoices()
        this.language_choice.OnEvent("Change", (*) => this.OnBehaviorChanged())
        this.rabbit_group := this.owner.AddGroupBox("x246 y210 w538 h170 Hidden",
            RabbitI18n.Text("controls.rabbit_behavior"))
        this.show_tips := this.owner.AddCheckbox("x260 y236 w190 h24 Hidden", RabbitI18n.Text("controls.show_tips"))
        this.show_tips.OnEvent("Click", (*) => this.OnBehaviorChanged())
        this.show_tips_time_label := this.owner.AddText("x478 y238 w130 h22 Hidden", RabbitI18n.Text("controls.tip_duration"))
        this.show_tips_time := this.owner.AddEdit("x612 y234 w80 r1 Number -Multi Hidden")
        this.show_tips_time.OnEvent("Change", (*) => this.OnBehaviorChanged())
        this.suspend_hotkey_label := this.owner.AddText("x260 y268 w132 h22 Hidden",
            RabbitI18n.Text("controls.suspend_hotkey"))
        this.suspend_hotkey := RabbitHotkeyRecorder(this.owner, 394, 264,
            this.OnBehaviorChanged.Bind(this), this.owner.input_suspension)
        this.clipboard_mode_label := this.owner.AddText("x260 y302 w96 h22 Hidden", RabbitI18n.Text("controls.clipboard"))
        this.clipboard_mode := this.owner.AddDropDownList(
            "x358 y298 w164 Choose3 Hidden",
            [RabbitI18n.Text("controls.clipboard_never"), RabbitI18n.Text("controls.clipboard_always"), RabbitI18n.Text("controls.clipboard_threshold")]
        )
        this.clipboard_mode.OnEvent("Change", (*) => this.OnClipboardModeChanged())
        this.clipboard_length_label := this.owner.AddText("x536 y302 w110 h22 Hidden",
            RabbitI18n.Text("controls.clipboard_length"))
        this.clipboard_length := this.owner.AddEdit("x648 y298 w118 r1 Number -Multi Hidden")
        this.clipboard_length.OnEvent("Change", (*) => this.OnBehaviorChanged())
        this.global_ascii := this.owner.AddCheckbox("x260 y326 w238 h24 Hidden", RabbitI18n.Text("controls.global_ascii"))
        this.global_ascii.OnEvent("Click", (*) => this.OnBehaviorChanged())
        this.fix_candidate_box := this.owner.AddCheckbox("x260 y350 w238 h24 Hidden",
            RabbitI18n.Text("controls.fixed_candidate"))
        this.fix_candidate_box.OnEvent("Click", (*) => this.OnBehaviorChanged())
        this.bypass_password_fields := this.owner.AddCheckbox("x510 y326 w256 h24 Hidden",
            RabbitI18n.Text("controls.password_bypass"))
        this.bypass_password_fields.OnEvent("Click", (*) => this.OnBehaviorChanged())

        this.ascii_switch_group := this.owner.AddGroupBox("x246 y386 w538 h142 Hidden",
            RabbitI18n.Text("controls.ascii_keys"))
        this.ascii_switch_controls := Map()
        this.AddAsciiSwitchControl("Shift_L", RabbitI18n.Text("controls.left_shift"), 260, 412)
        this.AddAsciiSwitchControl("Shift_R", RabbitI18n.Text("controls.right_shift"), 432, 412)
        this.AddAsciiSwitchControl("Caps_Lock", "Caps Lock：", 604, 412)
        this.AddAsciiSwitchControl("Control_L", RabbitI18n.Text("controls.left_ctrl"), 260, 452)
        this.AddAsciiSwitchControl("Control_R", RabbitI18n.Text("controls.right_ctrl"), 432, 452)
        this.AddAsciiSwitchControl("Eisu_toggle", RabbitI18n.Text("controls.eisu"), 604, 452)
        this.good_old_caps_lock := this.owner.AddCheckbox(
            "x260 y484 w310 h24 Hidden",
            RabbitI18n.Text("controls.caps_lock")
        )
        this.good_old_caps_lock.OnEvent("Click", (*) => this.OnBehaviorChanged())

        this.tabs.UseTab(2)
        this.binding_list := this.owner.AddListView(
            (this.owner.initial_dark_mode ? "x250 y198 w530 h276 -Hdr" : "x250 y174 w530 h300")
                . " -Multi NoSort Hidden",
            [RabbitI18n.Text("controls.accept"), RabbitI18n.Text("controls.when"), RabbitI18n.Text("controls.action")]
        )
        this.binding_accept_header := this.owner.AddText(
            "x250 y174 w150 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.accept")
        )
        this.binding_when_header := this.owner.AddText(
            "x400 y174 w100 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.when")
        )
        this.binding_action_header := this.owner.AddText(
            "x500 y174 w280 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.action")
        )
        this.binding_list.OnEvent("DoubleClick", (ctrl, row) => this.EditBinding(row))
        RabbitListReorder.Attach(this.binding_list, this.MoveBinding.Bind(this))
        this.binding_add := this.owner.AddButton("x250 y484 w86 h32 Hidden +0x2000", RabbitI18n.Text("controls.add"))
        this.binding_add.OnEvent("Click", (*) => this.AddBinding())
        this.binding_edit := this.owner.AddButton("x344 y484 w86 h32 Hidden +0x2000", RabbitI18n.Text("controls.edit"))
        this.binding_edit.OnEvent("Click", (*) => this.EditBinding())
        this.binding_delete := this.owner.AddButton("x438 y484 w86 h32 Hidden +0x2000", RabbitI18n.Text("controls.delete"))
        this.binding_delete.OnEvent("Click", (*) => this.DeleteBinding())
        this.binding_up := this.owner.AddButton("x532 y484 w86 h32 Hidden +0x2000", RabbitI18n.Text("controls.move_up"))
        this.binding_up.OnEvent("Click", (*) => this.MoveBinding(-1))
        this.binding_down := this.owner.AddButton("x626 y484 w86 h32 Hidden +0x2000", RabbitI18n.Text("controls.move_down"))
        this.binding_down.OnEvent("Click", (*) => this.MoveBinding(1))
        this.binding_help := this.owner.AddText(
            "x250 y526 w530 h48 cGray Hidden",
            RabbitI18n.Text("messages.binding_list_hint")
        )
        this.tabs.UseTab(3)
        this.menu_group := this.owner.AddGroupBox("x246 y170 w538 h330 Hidden", RabbitI18n.Text("menu.tab"))
        this.menu_page_size_label := this.owner.AddText("x260 y198 w90 h22 Hidden", RabbitI18n.Text("controls.page_size"))
        this.menu_page_size := this.owner.AddEdit("x350 y194 w68 r1 Number -Multi Hidden")
        RabbitConfigToolTip.SetEditCue(this.menu_page_size, "5")
        this.menu_page_size.OnEvent("Change", (*) => this.OnBehaviorChanged())
        this.menu_page_down_cycle := this.owner.AddCheckbox(
            "x438 y194 w328 h24 Hidden",
            RabbitI18n.Text("menu.page_down_cycle")
        )
        this.menu_page_down_cycle.OnEvent("Click", (*) => this.OnBehaviorChanged())
        this.menu_alternative_select_keys_label := this.owner.AddText(
            "x260 y234 w190 h22 Hidden",
            RabbitI18n.Text("menu.alternative_select_keys")
        )
        this.menu_alternative_select_keys := this.owner.AddEdit("x450 y230 w316 r1 -Multi Hidden")
        RabbitConfigToolTip.SetEditCue(this.menu_alternative_select_keys, "1234567890")
        this.menu_alternative_select_keys.OnEvent("Change", (*) => this.OnBehaviorChanged())
        this.menu_labels_label := this.owner.AddText("x260 y270 w506 h22 Hidden", RabbitI18n.Text("controls.labels"))
        this.menu_labels := this.owner.AddListBox("x260 y298 w506 r5 -Multi Hidden")
        this.menu_labels.OnEvent("DoubleClick", (*) => this.EditMenuLabel())
        RabbitListReorder.Attach(this.menu_labels, this.MoveMenuLabel.Bind(this))
        this.menu_labels_add := this.owner.AddButton("x260 y410 w58 h28 Hidden +0x2000", RabbitI18n.Text("controls.add"))
        this.menu_labels_add.OnEvent("Click", (*) => this.AddMenuLabel())
        this.menu_labels_edit := this.owner.AddButton("x324 y410 w58 h28 Hidden +0x2000", RabbitI18n.Text("controls.edit"))
        this.menu_labels_edit.OnEvent("Click", (*) => this.EditMenuLabel())
        this.menu_labels_delete := this.owner.AddButton("x388 y410 w58 h28 Hidden +0x2000", RabbitI18n.Text("controls.delete"))
        this.menu_labels_delete.OnEvent("Click", (*) => this.DeleteMenuLabel())
        this.menu_labels_up := this.owner.AddButton("x452 y410 w58 h28 Hidden +0x2000", RabbitI18n.Text("controls.move_up"))
        this.menu_labels_up.OnEvent("Click", (*) => this.MoveMenuLabel(-1))
        this.menu_labels_down := this.owner.AddButton("x516 y410 w58 h28 Hidden +0x2000", RabbitI18n.Text("controls.move_down"))
        this.menu_labels_down.OnEvent("Click", (*) => this.MoveMenuLabel(1))
        this.menu_labels_restore := this.owner.AddButton(
            "x580 y410 w186 h28 Hidden +0x2000",
            RabbitI18n.Text("menu.restore_default")
        )
        this.menu_labels_restore.OnEvent("Click", (*) => this.RestoreMenuLabels())
        this.menu_help := this.owner.AddText(
            "x260 y448 w506 h40 cGray Hidden",
            RabbitI18n.Text("controls.labels_hint")
        )
        this.menu_controls := [
            this.menu_group,
            this.menu_page_size_label,
            this.menu_page_size,
            this.menu_page_down_cycle,
            this.menu_alternative_select_keys_label,
            this.menu_alternative_select_keys,
            this.menu_labels_label,
            this.menu_labels,
            this.menu_labels_add,
            this.menu_labels_edit,
            this.menu_labels_delete,
            this.menu_labels_up,
            this.menu_labels_down,
            this.menu_labels_restore,
            this.menu_help,
        ]

        this.tabs.UseTab(4)
        this.punctuator_control_map := Map()
        this.punctuator_controls := []
        this.AddPunctuatorMapCard(
            RabbitPunctuatorMap.FULL_SHAPE_PATH,
            178,
            RabbitI18n.Text("punctuator.full_shape")
        )
        this.AddPunctuatorMapCard(
            RabbitPunctuatorMap.HALF_SHAPE_PATH,
            258,
            RabbitI18n.Text("punctuator.half_shape")
        )
        this.AddPunctuatorMapCard(
            RabbitPunctuatorMap.SYMBOLS_PATH,
            338,
            RabbitI18n.Text("punctuator.symbols")
        )
        this.punctuator_use_space := this.owner.AddCheckbox(
            "x260 y430 w104 h24 Hidden",
            RabbitI18n.Text("punctuator.use_space")
        )
        this.punctuator_use_space.OnEvent("Click", (*) => this.OnBehaviorChanged())
        this.punctuator_digit_separators_label := this.owner.AddText(
            "x374 y434 w94 h22 Hidden",
            RabbitI18n.Text("punctuator.digit_separators")
        )
        this.punctuator_digit_separators := this.owner.AddEdit("x472 y430 w72 r1 -Multi Hidden")
        this.punctuator_digit_separators.OnEvent("Change", (*) => this.OnBehaviorChanged())
        this.punctuator_digit_separator_action_label := this.owner.AddText(
            "x550 y434 w110 h22 Hidden",
            RabbitI18n.Text("punctuator.digit_separator_action")
        )
        this.punctuator_digit_separator_action := this.owner.AddDropDownList(
            "x666 y430 w110 Hidden",
            RabbitPunctuatorMap.DIGIT_SEPARATOR_ACTIONS
        )
        this.punctuator_digit_separator_action.OnEvent("Change", (*) => this.OnBehaviorChanged())
        this.punctuator_controls.Push(
            this.punctuator_use_space,
            this.punctuator_digit_separators_label,
            this.punctuator_digit_separators,
            this.punctuator_digit_separator_action_label,
            this.punctuator_digit_separator_action
        )
        this.tabs.UseTab(5)
        this.recognizer_use_space := this.owner.AddCheckbox(
            "x260 y190 w506 h24 Hidden",
            RabbitI18n.Text("recognizer.use_space")
        )
        this.recognizer_use_space.OnEvent("Click", (*) => this.OnBehaviorChanged())
        this.recognizer_controls := []
        this.recognizer_controls.Push(this.recognizer_use_space)
        this.recognizer_control_map := {patterns: this.AddMapCard(
            this.recognizer_controls, 232, RabbitI18n.Text("recognizer.patterns"),
            (*) => this.EditRecognizerPatterns(), (*) => this.RestoreRecognizerPatterns()
        )}
        this.tabs.UseTab()

        this.common_controls := [
            this.language_label,
            this.language_choice,
            this.rabbit_group,
            this.show_tips,
            this.show_tips_time_label,
            this.show_tips_time,
            this.suspend_hotkey_label,
            this.clipboard_mode_label,
            this.clipboard_mode,
            this.clipboard_length_label,
            this.clipboard_length,
            this.global_ascii,
            this.fix_candidate_box,
            this.bypass_password_fields,
            this.ascii_switch_group,
            this.good_old_caps_lock,
        ]
        for key, controls in this.ascii_switch_controls {
            this.common_controls.Push(controls.label)
            this.common_controls.Push(controls.dropdown)
        }
        this.binding_controls := [
            this.binding_list,
            this.binding_add,
            this.binding_edit,
            this.binding_delete,
            this.binding_up,
            this.binding_down,
            this.binding_help,
        ]
        if this.owner.initial_dark_mode {
            this.binding_controls.InsertAt(
                1,
                this.binding_accept_header,
                this.binding_when_header,
                this.binding_action_header
            )
        }
        this.status := this.owner.AddText("x230 y594 w570 h24 Hidden", "")
        this.ApplyBehaviorConfigToolTips()
    }

    ApplyBehaviorConfigToolTips() {
        local controls, key, path
        RabbitConfigToolTip.Apply("rabbit", "language", this.language_label, this.language_choice)
        RabbitConfigToolTip.Apply("rabbit", "show_tips", this.show_tips)
        RabbitConfigToolTip.Apply("rabbit", "show_tips_time", this.show_tips_time_label, this.show_tips_time)
        RabbitConfigToolTip.Apply("rabbit", "suspend_hotkey", this.suspend_hotkey_label,
            this.suspend_hotkey.record, this.suspend_hotkey.edit)
        RabbitConfigToolTip.Apply("rabbit", "send_by_clipboard_length", this.clipboard_mode_label,
            this.clipboard_mode, this.clipboard_length_label, this.clipboard_length)
        RabbitConfigToolTip.Apply("rabbit", "global_ascii", this.global_ascii)
        RabbitConfigToolTip.Apply("rabbit", "fix_candidate_box", this.fix_candidate_box)
        RabbitConfigToolTip.Apply("rabbit", "bypass_password_fields", this.bypass_password_fields)
        RabbitConfigToolTip.Apply("default", "ascii_composer/good_old_caps_lock", this.good_old_caps_lock)
        for key, controls in this.ascii_switch_controls {
            path := "ascii_composer/switch_key/" . key
            RabbitConfigToolTip.Apply("default", path, controls.label, controls.dropdown)
        }
        RabbitConfigToolTip.Apply("default", "key_binder/bindings", this.binding_list,
            this.binding_add, this.binding_edit, this.binding_delete, this.binding_up, this.binding_down)
        RabbitConfigToolTip.Apply("default", RabbitMenuSettings.PAGE_SIZE_PATH,
            this.menu_page_size_label, this.menu_page_size)
        RabbitConfigToolTip.Apply("default", RabbitMenuSettings.PAGE_DOWN_CYCLE_PATH, this.menu_page_down_cycle)
        RabbitConfigToolTip.Apply("default", RabbitMenuSettings.ALTERNATIVE_SELECT_KEYS_PATH,
            this.menu_alternative_select_keys_label, this.menu_alternative_select_keys)
        RabbitConfigToolTip.Apply("default", RabbitMenuSettings.ALTERNATIVE_SELECT_LABELS_PATH,
            this.menu_labels_label, this.menu_labels, this.menu_labels_add, this.menu_labels_edit,
            this.menu_labels_delete, this.menu_labels_up, this.menu_labels_down, this.menu_labels_restore)
        for path in RabbitPunctuatorMap.PATHS {
            controls := this.punctuator_control_map[path]
            RabbitConfigToolTip.Apply("default", path, controls.group, controls.summary, controls.edit, controls.reset)
        }
        RabbitConfigToolTip.Apply("default", RabbitPunctuatorMap.USE_SPACE_PATH, this.punctuator_use_space)
        RabbitConfigToolTip.Apply("default", RabbitPunctuatorMap.DIGIT_SEPARATORS_PATH,
            this.punctuator_digit_separators_label, this.punctuator_digit_separators)
        RabbitConfigToolTip.Apply("default", RabbitPunctuatorMap.DIGIT_SEPARATOR_ACTION_PATH,
            this.punctuator_digit_separator_action_label, this.punctuator_digit_separator_action)
        RabbitConfigToolTip.Apply("default", RabbitRecognizerPatterns.USE_SPACE_PATH, this.recognizer_use_space)
        controls := this.recognizer_control_map.patterns
        RabbitConfigToolTip.Apply("default", RabbitRecognizerPatterns.PATH, controls.group, controls.summary,
            controls.edit, controls.reset)
    }

    AddPunctuatorMapCard(path, y, label) {
        this.punctuator_control_map[path] := this.AddMapCard(this.punctuator_controls, y, label,
            (*) => this.EditPunctuatorMap(path), (*) => this.RestorePunctuatorMap(path))
    }

    AddMapCard(controls, y, label, edit, reset) {
        local card := this.owner.AddGroupBox("x246 y" . y . " w538 h68 Hidden", label)
        local edit_button := this.owner.AddButton(
            "x560 y" . (y + 24) . " w88 h30 Hidden +0x2000",
            RabbitI18n.Text("controls.edit")
        )
        local reset_button := this.owner.AddButton(
            "x658 y" . (y + 24) . " w108 h30 Hidden +0x2000",
            RabbitI18n.Text("punctuator.restore_default")
        )
        local summary := this.owner.AddText("x260 y" . (y + 28) . " w286 h24 Hidden +0x200", "")
        edit_button.OnEvent("Click", edit)
        reset_button.OnEvent("Click", reset)
        controls.Push(card, summary, edit_button, reset_button)
        return {group: card, summary: summary, edit: edit_button, reset: reset_button}
    }

    AddAsciiSwitchControl(key, label, x, y) {
        local labels := key = "Caps_Lock"
            ? RabbitBehaviorSettingsPage.CAPS_LOCK_ACTION_LABELS
            : RabbitBehaviorSettingsPage.SWITCH_ACTION_LABELS
        local values := key = "Caps_Lock"
            ? RabbitBehaviorSettingsPage.CAPS_LOCK_ACTION_VALUES
            : RabbitBehaviorSettingsPage.SWITCH_ACTION_VALUES
        local label_ctrl := this.owner.AddText(Format("x{} y{} w68 h22 Hidden", x, y), label)
        local dropdown := this.owner.AddDropDownList(
            Format("x{} y{} w96 Choose1 Hidden", x + 68, y - 4),
            labels
        )
        dropdown.OnEvent("Change", (*) => this.OnAsciiSwitchChanged(key))
        this.ascii_switch_controls[key] := {
            label: label_ctrl,
            dropdown: dropdown,
            values: values.Clone(),
        }
    }

    SetVisible(visible) {
        this.tabs.Visible := visible
        this.SetTabControlsVisible(visible)
        this.status.Visible := visible
    }

    SetTabControlsVisible(visible) {
        local common_visible := visible && this.tabs.Value = 1
        local bindings_visible := visible && this.tabs.Value = 2
        local menu_visible := visible && this.tabs.Value = 3
        local punctuator_visible := visible && this.tabs.Value = 4
        local recognizer_visible := visible && this.tabs.Value = 5
        this.suspend_hotkey.SetVisible(common_visible)
        for ctrl in this.common_controls {
            ctrl.Visible := common_visible
        }
        for ctrl in this.binding_controls {
            ctrl.Visible := bindings_visible
        }
        for ctrl in this.menu_controls {
            ctrl.Visible := menu_visible
        }
        for ctrl in this.punctuator_controls {
            ctrl.Visible := punctuator_visible
        }
        for ctrl in this.recognizer_controls {
            ctrl.Visible := recognizer_visible
        }
    }

    OnTabChanged() {
        this.SetTabControlsVisible(this.tabs.Visible)
    }

    DetachModel() {
        if HasProp(this, "suspend_hotkey") {
            this.suspend_hotkey.Cancel()
        }
        super.DetachModel()
    }

    Dispose() {
        if HasProp(this, "suspend_hotkey") {
            this.suspend_hotkey.Dispose()
        }
        super.Dispose()
    }

    PopulateLanguageChoices(preference := "auto") {
        local language, index, selected := 0
        local alias := RabbitI18n.OfficialAlias(preference)
        local names := [RabbitI18n.Text("language.auto")]
        this.language_values := ["auto"]
        for language in RabbitI18n.GetLanguages() {
            this.language_values.Push(language.code)
            names.Push(language.name)
        }
        for index, language in this.language_values {
            if preference = language || (alias && alias = language) {
                selected := index
                ; Preserve an existing alias unless the user selects a different language.
                this.language_values[index] := preference
                break
            }
        }
        if !selected {
            ; Show the effective fallback without adding a metadata-less catalog to the picker.
            ; Preserve the saved preference when the user only edits unrelated settings.
            for index, language in this.language_values {
                if language = RabbitI18n.ResolveLocale(preference) {
                    selected := index
                    this.language_values[index] := preference
                    break
                }
            }
        }
        this.language_choice.Delete()
        this.language_choice.Add(names)
        this.language_choice.Choose(selected)
    }

    PopulateSettings() {
        local controls, key
        this.loading := true
        try {
            this.PopulateLanguageChoices(this.model.language)
            this.show_tips.Value := this.model.show_tips
            this.show_tips_time.Value := this.model.show_tips_time
            this.suspend_hotkey.Value := this.model.suspend_hotkey
            this.clipboard_mode.Choose(
                this.model.send_by_clipboard_length < 0
                    ? 1
                    : this.model.send_by_clipboard_length = 0 ? 2 : 3
            )
            this.clipboard_length.Value := this.model.send_by_clipboard_length > 0
                ? this.model.send_by_clipboard_length
                : 8
            this.global_ascii.Value := this.model.global_ascii
            this.fix_candidate_box.Value := this.model.fix_candidate_box
            this.bypass_password_fields.Value := this.model.bypass_password_fields
            this.good_old_caps_lock.Value := this.model.good_old_caps_lock
            for key, controls in this.ascii_switch_controls {
                this.SelectAsciiSwitchAction(controls, this.model.switch_key[key])
            }
            this.menu_page_size.Value := this.model.page_size
            this.menu_labels_values := RabbitConfigValue.Clone(
                this.model.alternative_select_labels
            )
            this.menu_labels_reset := false
            this.RefreshMenuLabels()
            this.menu_alternative_select_keys.Value := this.model.alternative_select_keys
            this.menu_page_down_cycle.Value := this.model.page_down_cycle
            this.bindings := this.model.GetBindings()
            this.RefreshBindingList()
            this.punctuator_maps := HasMethod(this.model, "GetPunctuatorMaps")
                ? this.model.GetPunctuatorMaps() : Map()
            this.punctuator_reset_fields := Map()
            this.RefreshPunctuatorMaps()
            this.punctuator_use_space.Value := this.model.punctuator_use_space
            this.punctuator_digit_separators.Value := this.model.punctuator_digit_separators
            this.punctuator_digit_separator_action.Choose(
                this.model.punctuator_digit_separator_action = "commit" ? 2 : 1
            )
            this.recognizer_use_space.Value := this.model.recognizer_use_space
            this.recognizer_patterns := HasMethod(this.model, "GetRecognizerPatterns")
                ? this.model.GetRecognizerPatterns() : Map()
            this.recognizer_reset_fields := Map()
            this.UpdateRecognizerPatternsCard()
            this.UpdateMenuLabelsResetState()
            this.show_tips_time.Enabled := !!this.show_tips.Value
            this.UpdateClipboardControls()
            this.UpdateGoodOldCapsLockControl()
            this.dirty := false
            this.status.Value := ""
        } finally {
            this.loading := false
        }
    }

    OnBehaviorChanged() {
        if this.loading || !this.model {
            return
        }
        this.show_tips_time.Enabled := !!this.show_tips.Value
        this.dirty := true
        this.owner.footer_status.Value := RabbitI18n.Text("controls.behavior_dirty")
        this.owner.UpdateApplyButton()
    }

    OnClipboardModeChanged() {
        this.UpdateClipboardControls()
        this.OnBehaviorChanged()
    }

    UpdateClipboardControls() {
        local use_threshold := this.clipboard_mode.Value = 3
        this.clipboard_length_label.Enabled := use_threshold
        this.clipboard_length.Enabled := use_threshold
    }

    RefreshMenuLabels(selected_row := 0) {
        local label
        this.menu_labels.Delete()
        for label in this.menu_labels_values {
            this.menu_labels.Add([label])
        }
        if selected_row && selected_row <= this.menu_labels_values.Length {
            this.menu_labels.Choose(selected_row)
        }
        this.UpdateMenuLabelsResetState()
    }

    UpdateMenuLabelsResetState() {
        this.menu_help.Value := this.menu_labels_reset
            ? RabbitI18n.Text("menu.restore_default_pending")
            : RabbitI18n.Text("controls.labels_hint")
    }

    CancelMenuLabelsReset() {
        this.menu_labels_reset := false
    }

    SelectedMenuLabelRow() {
        return this.menu_labels.Value
    }

    AddMenuLabel() {
        local item := RabbitStringListItemDialog(
            this.owner,
            "",
            false,
            this.owner.window_theme.dark_mode_reader
        ).ShowModal()
        if !item {
            return false
        }
        this.CancelMenuLabelsReset()
        this.menu_labels_values.Push(item["value"])
        this.RefreshMenuLabels(this.menu_labels_values.Length)
        this.OnBehaviorChanged()
        return true
    }

    EditMenuLabel(row := 0) {
        local item
        if !row {
            row := this.SelectedMenuLabelRow()
        }
        if row < 1 || row > this.menu_labels_values.Length {
            return false
        }
        item := RabbitStringListItemDialog(
            this.owner,
            this.menu_labels_values[row],
            true,
            this.owner.window_theme.dark_mode_reader
        ).ShowModal()
        if !item {
            return false
        }
        this.CancelMenuLabelsReset()
        this.menu_labels_values[row] := item["value"]
        this.RefreshMenuLabels(row)
        this.OnBehaviorChanged()
        return true
    }

    DeleteMenuLabel() {
        local row := this.SelectedMenuLabelRow()
        if row < 1 || row > this.menu_labels_values.Length {
            return false
        }
        this.CancelMenuLabelsReset()
        this.menu_labels_values.RemoveAt(row)
        this.RefreshMenuLabels(Min(row, this.menu_labels_values.Length))
        this.OnBehaviorChanged()
        return true
    }

    MoveMenuLabel(offset) {
        local item, row := this.SelectedMenuLabelRow(), target := row + offset
        if row < 1 || target < 1 || target > this.menu_labels_values.Length {
            return false
        }
        this.CancelMenuLabelsReset()
        item := this.menu_labels_values.RemoveAt(row)
        this.menu_labels_values.InsertAt(target, item)
        this.RefreshMenuLabels(target)
        this.OnBehaviorChanged()
        return true
    }

    RestoreMenuLabels() {
        this.menu_labels_reset := true
        this.UpdateMenuLabelsResetState()
        this.OnBehaviorChanged()
        return true
    }

    GetValues() {
        local controls, key
        local page_size := Trim(this.menu_page_size.Value)
        local alternative_select_keys := this.menu_alternative_select_keys.Value
        local show_tips_time := Trim(this.show_tips_time.Value)
        local clipboard_length := Trim(this.clipboard_length.Value)
        local digit_separators := Trim(this.punctuator_digit_separators.Value)
        if !RegExMatch(show_tips_time, "^\d+$") || Number(show_tips_time) > 2147483647 {
            throw ValueError(RabbitI18n.Text("controls.tip_duration_invalid"))
        }
        if !page_size {
            page_size := "5"
        }
        if !RegExMatch(page_size, "^\d+$") || Number(page_size) < 1 || Number(page_size) > 10 {
            throw ValueError(RabbitI18n.Text("controls.page_size_invalid"))
        }
        if this.clipboard_mode.Value = 3
            && (!RegExMatch(clipboard_length, "^\d+$")
                || Number(clipboard_length) < 1
                || Number(clipboard_length) > 2147483647) {
            throw ValueError(RabbitI18n.Text("controls.clipboard_invalid"))
        }
        RabbitPunctuatorMap.ValidateDigitSeparators(digit_separators)
        RabbitMenuSettings.ValidateAlternativeSelectKeys(alternative_select_keys)
        local switch_key := Map()
        for key, controls in this.ascii_switch_controls {
            switch_key[key] := controls.values[controls.dropdown.Value]
        }
        return {
            language: this.language_values[this.language_choice.Value],
            show_tips: !!this.show_tips.Value,
            show_tips_time: Number(show_tips_time),
            suspend_hotkey: Trim(this.suspend_hotkey.Value),
            send_by_clipboard_length: this.clipboard_mode.Value = 1
                ? -1
                : this.clipboard_mode.Value = 2 ? 0 : Number(clipboard_length),
            global_ascii: !!this.global_ascii.Value,
            fix_candidate_box: !!this.fix_candidate_box.Value,
            bypass_password_fields: !!this.bypass_password_fields.Value,
            good_old_caps_lock: !!this.good_old_caps_lock.Value,
            switch_key: switch_key,
            page_size: Number(page_size),
            alternative_select_labels: RabbitConfigValue.Clone(this.menu_labels_values),
            alternative_select_labels_reset: this.menu_labels_reset,
            alternative_select_keys: alternative_select_keys,
            page_down_cycle: !!this.menu_page_down_cycle.Value,
            bindings: RabbitConfigValue.Clone(this.bindings),
            punctuator_maps: RabbitConfigValue.Clone(this.punctuator_maps),
            punctuator_reset_fields: RabbitConfigValue.Clone(this.punctuator_reset_fields),
            punctuator_use_space: !!this.punctuator_use_space.Value,
            punctuator_digit_separators: digit_separators,
            punctuator_digit_separator_action: RabbitPunctuatorMap.DIGIT_SEPARATOR_ACTIONS[
                this.punctuator_digit_separator_action.Value
            ],
            recognizer_use_space: !!this.recognizer_use_space.Value,
            recognizer_patterns: RabbitConfigValue.Clone(this.recognizer_patterns),
            recognizer_reset_fields: RabbitConfigValue.Clone(this.recognizer_reset_fields),
        }
    }

    SwitchActionIndex(action, values := 0) {
        local index, value
        if !values {
            values := RabbitBehaviorSettingsPage.SWITCH_ACTION_VALUES
        }
        for index, value in values {
            if value = action {
                return index
            }
        }
        return 0
    }

    SelectAsciiSwitchAction(controls, action) {
        local index := this.SwitchActionIndex(action, controls.values)
        if !index {
            controls.values.Push(action)
            controls.dropdown.Add([RabbitI18n.Text("messages.custom_action", Map("action", action))])
            index := controls.values.Length
        }
        controls.dropdown.Choose(index)
    }

    OnAsciiSwitchChanged(key) {
        if key = "Caps_Lock" {
            this.UpdateGoodOldCapsLockControl()
        }
        this.OnBehaviorChanged()
    }

    UpdateGoodOldCapsLockControl() {
        local controls, index
        if !HasProp(this, "good_old_caps_lock") || !this.ascii_switch_controls.Has("Caps_Lock") {
            return
        }
        controls := this.ascii_switch_controls["Caps_Lock"]
        index := controls.dropdown.Value
        this.good_old_caps_lock.Enabled := index && controls.values[index] != "noop"
    }

    RefreshBindingList(selected_row := 0) {
        local action_key, action_value, binding, row
        this.binding_list.Delete()
        for binding in this.bindings {
            action_key := RabbitKeyBindingDialog.FindAction(binding, &action_value)
            row := this.binding_list.Add(
                "",
                binding.Has("accept") ? this.BindingValueText(binding["accept"]) : "",
                binding.Has("when") ? this.BindingValueText(binding["when"]) : "",
                action_key ? action_key . ": " . this.BindingValueText(action_value) : ""
            )
        }
        this.binding_list.ModifyCol(1, 150)
        this.binding_list.ModifyCol(2, 100)
        this.binding_list.ModifyCol(3, 252)
        if selected_row && selected_row <= this.bindings.Length {
            this.binding_list.Modify(selected_row, "Select Focus Vis")
        }
    }

    BindingValueText(value) {
        if value is Map || value is Array {
            return "…"
        }
        return String(value)
    }

    AddBinding() {
        local binding := RabbitKeyBindingDialog(this.owner, 0, this.owner.window_theme.dark_mode_reader).ShowModal()
        if !binding {
            return false
        }
        this.bindings.Push(binding)
        this.RefreshBindingList(this.bindings.Length)
        this.MarkBindingsDirty()
        return true
    }

    EditBinding(row := 0) {
        local binding
        if !row {
            row := this.binding_list.GetNext(0)
        }
        if row < 1 || row > this.bindings.Length {
            this.status.Value := RabbitI18n.Text("controls.select_binding")
            return false
        }
        binding := RabbitKeyBindingDialog(
            this.owner,
            this.bindings[row],
            this.owner.window_theme.dark_mode_reader
        ).ShowModal()
        if !binding {
            return false
        }
        this.bindings[row] := binding
        this.RefreshBindingList(row)
        this.MarkBindingsDirty()
        return true
    }

    DeleteBinding() {
        local row := this.binding_list.GetNext(0)
        if row < 1 || row > this.bindings.Length {
            this.status.Value := RabbitI18n.Text("controls.select_binding")
            return false
        }
        this.bindings.RemoveAt(row)
        this.RefreshBindingList(Min(row, this.bindings.Length))
        this.MarkBindingsDirty()
        return true
    }

    MoveBinding(offset) {
        local binding, target
        local row := this.binding_list.GetNext(0)
        if row < 1 || row > this.bindings.Length {
            this.status.Value := RabbitI18n.Text("controls.select_binding")
            return false
        }
        target := row + offset
        if target < 1 || target > this.bindings.Length {
            return false
        }
        binding := this.bindings.RemoveAt(row)
        this.bindings.InsertAt(target, binding)
        this.RefreshBindingList(target)
        this.MarkBindingsDirty()
        return true
    }

    MarkBindingsDirty() {
        this.status.Value := ""
        this.OnBehaviorChanged()
    }

    RefreshPunctuatorMaps() {
        local path
        for path in RabbitPunctuatorMap.PATHS {
            if !this.punctuator_maps.Has(path) {
                this.punctuator_maps[path] := Map()
            }
            this.UpdatePunctuatorMapCard(path)
        }
    }

    UpdatePunctuatorMapCard(path) {
        local controls := this.punctuator_control_map[path]
        if this.punctuator_reset_fields.Has(path) {
            controls.summary.Value := RabbitI18n.Text("punctuator.restore_default_pending")
        } else {
            controls.summary.Value := RabbitPunctuatorMap.Summary(this.punctuator_maps[path])
        }
    }

    UpdateRecognizerPatternsCard() {
        local controls := this.recognizer_control_map.patterns
        controls.summary.Value := this.recognizer_reset_fields.Count
            ? RabbitI18n.Text("punctuator.restore_default_pending")
            : RabbitRecognizerPatterns.Summary(this.recognizer_patterns)
    }

    EditPunctuatorMap(path) {
        local value := RabbitPunctuatorMapDialog(
            this.owner,
            path,
            this.punctuator_maps[path],
            this.model.rime,
            this.owner.window_theme.dark_mode_reader
        ).ShowModal()
        if !value {
            return false
        }
        if this.punctuator_reset_fields.Has(path) {
            this.punctuator_reset_fields.Delete(path)
        }
        this.punctuator_maps[path] := RabbitConfigValue.Clone(value)
        this.UpdatePunctuatorMapCard(path)
        this.OnBehaviorChanged()
        return true
    }

    RestorePunctuatorMap(path) {
        this.punctuator_reset_fields[path] := true
        this.UpdatePunctuatorMapCard(path)
        this.OnBehaviorChanged()
        return true
    }

    EditRecognizerPatterns() {
        local value := RabbitRecognizerPatternsDialog(
            this.owner,
            this.recognizer_patterns,
            this.owner.window_theme.dark_mode_reader
        ).ShowModal()
        if !value {
            return false
        }
        this.recognizer_reset_fields := Map()
        this.recognizer_patterns := RabbitConfigValue.Clone(value)
        this.UpdateRecognizerPatternsCard()
        this.OnBehaviorChanged()
        return true
    }

    RestoreRecognizerPatterns() {
        this.recognizer_reset_fields[RabbitRecognizerPatterns.PATH] := true
        this.UpdateRecognizerPatternsCard()
        this.OnBehaviorChanged()
        return true
    }

    SelectedTab() {
        return this.tabs.Value
    }

    SelectTab(index) {
        this.tabs.Choose(index)
        this.OnTabChanged()
    }

    CandidateLabels() {
        if (this.dirty || this.model) && HasProp(this, "menu_labels_values") {
            return this.menu_labels_values.Clone()
        }
        return 0
    }

    PrepareSave(plan) {
        local values := this.GetValues()
        plan.Merge(this.model.GetDeploymentPlan(values))
        return values
    }

    Save(values) {
        return this.model.Save(values)
    }

    AcceptSave() {
        this.dirty := false
        this.status.Value := RabbitI18n.Text("controls.behavior_saved")
        return this.menu_labels_reset || this.punctuator_reset_fields.Count || this.recognizer_reset_fields.Count
    }

    Reload() {
        if !this.model.Load() {
            throw Error(RabbitI18n.Text("models.behavior_read"))
        }
        this.PopulateSettings()
        this.status.Value := RabbitI18n.Text("controls.behavior_saved")
    }
}
