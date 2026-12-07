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

#Include RabbitAppearanceSettingsPage.ahk
#Include RabbitAbout.ahk
#Include RabbitBehaviorSettingsPage.ahk
#Include RabbitCommon.ahk
#Include RabbitConfigToolTip.ahk
#Include RabbitDeploymentPlan.ahk
#Include RabbitI18n.ahk
#Include RabbitApplicationSettingsPage.ahk
#Include RabbitDictionarySettingsPage.ahk
#Include RabbitRimeDepotSettings.ahk
#Include RabbitRimeDepotWindow.ahk
#Include RabbitSchemaSettingsDialog.ahk
#Include RabbitWindowTheme.ahk
#Include RabbitAppearancePreview.ahk
#Include RabbitDialogPlacement.ahk
#Include RabbitPopupPlacement.ahk

class RabbitSettingsWindow extends Gui {
    language_reload_callback := 0
    language_reload_state := 0
    deployment_pending := false
    closed_callback := 0
    nonblocking_language_reload := false
    maintenance_active := false
    activation_pending := false
    deploying := false

    static WINDOW_WIDTH := 820
    ; Leave a padded action row below the switcher tab control.  The nested
    ; downloader tab remains inside the existing input-schemes page so the
    ; root navigation and its persisted page indices stay stable.
    static SWITCHER_HEIGHT := 700
    static ABOUT_HEIGHT := 684
    static COMPACT_HEIGHT := 500
    static pages {
        get {
            return [
                {
                    id: "appearance", title: RabbitI18n.Text("pages.appearance"),
                    description: RabbitI18n.Text("pages.appearance_description")
                },
                {
                    id: "input-schemes", title: RabbitI18n.Text("pages.input_schemes"),
                    description: RabbitI18n.Text("pages.input_schemes_description")
                },
                {
                    id: "behavior", title: RabbitI18n.Text("pages.behavior"),
                    description: RabbitI18n.Text("pages.behavior_description")
                },
                {
                    id: "applications", title: RabbitI18n.Text("pages.applications"),
                    description: RabbitI18n.Text("pages.applications_description")
                },
                {
                    id: "dictionary", title: RabbitI18n.Text("pages.dictionary"),
                    description: RabbitI18n.Text("pages.dictionary_description")
                },
                {
                    id: "maintenance", title: RabbitI18n.Text("pages.maintenance"),
                    description: RabbitI18n.Text("pages.maintenance_description")
                },
                {
                    id: "about", title: RabbitI18n.Text("pages.about"),
                    description: RabbitI18n.Text("pages.about_description")
                },
            ]
        }
    }

    __New(
        workflow := 0,
        preview_factory := RabbitAppearancePreview,
        close_prompt := 0,
        initial_page_id := "",
        installing := false,
        theme_factory := RabbitWindowThemeController,
        load_after_show := false,
        rime_depot_factory := 0
    ) {
        local initial_dark_mode := false, initial_page, index, factory
        local page_names := []
        initial_page := RabbitSettingsWindow.PageIndex(initial_page_id)
        if !initial_page {
            throw ValueError(RabbitI18n.Text("messages.unknown_page", Map("page", initial_page_id)))
        }
        if installing && RabbitSettingsWindow.pages[initial_page].id != "input-schemes" {
            throw ValueError(RabbitI18n.Text("controls.install_page_required"))
        }
        if HasMethod(theme_factory, "Prepare") {
            initial_dark_mode := !!theme_factory.Prepare()
        }
        super.__New("-MaximizeBox -MinimizeBox", RabbitI18n.Text("settings.title"), this)
        this.workflow := workflow
        this.close_prompt := close_prompt
        this.installing := installing
        this.appearance_page := 0
        this.behavior_page := RabbitBehaviorSettingsPage(this)
        this.application_page := RabbitApplicationSettingsPage(this)
        this.appearance_preview_labels := []
        this.appearance_preview_labels_loaded := false
        this.dictionary_page := RabbitDictionarySettingsPage(this)
        this.switcher_model := 0
        this.switcher_items := Map()
        this.switcher_option_items := Map()
        this.switcher_option_selection := Map()
        this.switcher_custom_options := Map()
        this.switcher_removed_options := Map()
        this.switcher_loading := false
        this.switcher_dirty := false
        this.rime_depot_window := 0
        this.rime_depot_settings := 0
        this.rime_depot_loading := false
        this.rime_depot_dirty := false
        this.rime_depot_sync_pending := false
        this.rime_depot_busy := false
        this.parent_operation_busy := false
        this.parent_operation_restore_enabled := true
        this.pending_plan := RabbitDeploymentPlan()
        this.maintenance_draft := 0
        this.disposed := false
        this.selected_page := 0
        this.window_shown := false
        this.initial_page_load_pending := !!load_after_show
        this.initial_page_load_callback := this.LoadInitialPage.Bind(this)
        this.language_reload_timer := this.RunLanguageReload.Bind(this)
        this.initial_dark_mode := initial_dark_mode
        this.rime_depot_factory := rime_depot_factory
            ? rime_depot_factory
            : ObjBindMethod(RabbitRimeDepotWindow, "CreateForWorkflow")

        if initial_dark_mode {
            this.BackColor := RabbitWindowThemeController.DARK_BACKGROUND
        }
        this.SetFont(
            "s10" . (initial_dark_mode ? " c" . RabbitWindowThemeController.DARK_TEXT : ""),
            "Microsoft YaHei UI"
        )
        this.MarginX := 20
        this.MarginY := 20

        this.SetFont("s16 w600")
        this.AddText("x20 y20 w170 h32 Center", RabbitI18n.Text("settings.product"))
        this.SetFont("s9 w400")
        this.sidebar_subtitle := this.AddText("x20 y52 w170 h22 Center cGray", RabbitI18n.Text("settings.subtitle"))

        for page in RabbitSettingsWindow.pages {
            page_names.Push(page.title)
        }
        this.navigation := this.AddListBox("x20 y88 w170 h330 -Multi +0x100", page_names)
        this.navigation.OnEvent("Change", (*) => this.SelectPage(this.navigation.Value))
        this.apply_button := this.AddButton("x20 y594 w170 h36 +0x2000 Disabled", RabbitI18n.Text("settings.apply"))
        this.apply_button.OnEvent("Click", (*) => this.ApplyAllPendingSettings())

        this.sidebar_divider := this.AddText("x205 y20 w1 h598 +0x10")
        this.SetFont("s18 w600")
        this.page_title := this.AddText("x230 y28 w570 h38", "")
        this.SetFont("s10 w400")
        this.page_description := this.AddText("x230 y72 w570 h36 cGray", "")
        this.header_divider := this.AddText("x230 y112 w570 h1 +0x10")

        this.appearance_page := RabbitAppearanceSettingsPage(this, workflow, preview_factory)

        this.placeholder := this.AddGroupBox("x230 y136 w570 h290", RabbitI18n.Text("controls.page_content"))
        this.placeholder_text := this.AddText(
            "x254 y174 w520 h80",
            RabbitI18n.Text("controls.placeholder")
        )
        this.page_controls_created := Map(1, true)

        this.footer_status := this.AddText(
            "x230 y612 w570 h22 cGray",
            RabbitI18n.Text("controls.save_hint")
        )
        this.OnEvent("Close", this.OnClose.Bind(this))
        this.OnEvent("Escape", this.OnClose.Bind(this))

        this.SelectPage(initial_page)
        this.navigation.Enabled := !installing
        if installing {
            this.footer_status.Value := RabbitI18n.Text("controls.first_install_hint")
        }
        this.UpdateApplyButton()
        factory := theme_factory
        this.window_theme := factory(this)
        this.RegisterSharedControlThemes()
        for index in this.page_controls_created {
            this.RegisterPageControlThemes(index)
        }
        this.window_theme.Register()
    }

    static PageIndex(page_id := "") {
        local index, page
        if !page_id {
            return 1
        }
        for index, page in RabbitSettingsWindow.pages {
            if page.id = page_id {
                return index
            }
        }
        return 0
    }

    EnsurePageControls(index) {
        if this.page_controls_created.Has(index) {
            return false
        }
        switch index {
            case 2:
                this.CreateSwitcherControls()
            case 3:
                this.behavior_page.CreateControls()
            case 4:
                this.application_page.CreateControls()
            case 5:
                this.dictionary_page.CreateControls()
            case 6:
                this.CreateMaintenanceControls()
            case 7:
                this.CreateAboutControls()
            default:
                return false
        }
        this.page_controls_created[index] := true
        if HasProp(this, "window_theme") && this.window_theme {
            this.RegisterPageControlThemes(index)
            if HasMethod(this.window_theme, "Apply") {
                this.window_theme.Apply()
            }
        }
        return true
    }

    RegisterSharedControlThemes() {
        this.window_theme.RegisterMuted(
            this.sidebar_subtitle,
            this.page_description,
            this.footer_status
        )
    }

    RegisterPageControlThemes(index) {
        switch index {
            case 1:
                this.appearance_page.RegisterTheme(this.window_theme)
            case 2:
                this.window_theme.RegisterMuted(
                    this.switcher_schema_help,
                    this.switcher_preview,
                    this.switcher_save_help,
                    this.switcher_option_note,
                    this.rime_depot_git_path_hint,
                    this.rime_depot_status
                )
                this.window_theme.RegisterSurface(this.switcher_list_header)
                this.window_theme.RegisterSurface(
                    this.switcher_option_name_header,
                    this.switcher_option_source_header
                )
            case 3:
                this.behavior_page.RegisterTheme(this.window_theme)
            case 4:
                this.application_page.RegisterTheme(this.window_theme)
            case 7:
                this.about_page.RegisterTheme(this.window_theme)
        }
    }

    CreateSwitcherControls() {
        local surface_options := this.initial_dark_mode ? " cF0F0F0 Background2B2B2B" : ""
        this.switcher_tabs := this.AddTab3(
            "x230 y136 w570 h450 Hidden"
                . (this.initial_dark_mode ? " cF0F0F0 Background202020" : ""),
            [RabbitI18n.Text("controls.schemes"), RabbitI18n.Text("controls.scheme_menu"),
                RabbitI18n.Text("controls.more_schemes")]
        )
        this.switcher_tabs.OnEvent("Change", (*) => this.OnSwitcherTabChanged())
        this.switcher_group := this.switcher_tabs

        this.switcher_tabs.UseTab(1)
        this.switcher_list_header := this.AddText(
            "x254 y174 w250 h24 Center +0x200 Hidden" . surface_options,
            RabbitI18n.Text("controls.scheme_name")
        )
        this.switcher_list := this.AddListView(
            (this.initial_dark_mode ? "x254 y198 w250 h250 -Hdr" : "x254 y174 w250 h274")
                . " Checked NoSort -Multi Hidden",
            [RabbitI18n.Text("controls.scheme_name")]
        )
        this.switcher_list.OnEvent(
            "ItemSelect",
            (ctrl, row, selected) => selected ? this.OnSwitcherSchemaSelected(row) : 0
        )
        this.switcher_list.OnEvent(
            "ItemCheck",
            (ctrl, row, checked) => this.OnSwitcherSchemaCheck(row, checked)
        )
        this.switcher_details := this.AddText(
            "x526 y174 w248 h274 Hidden",
            RabbitI18n.Text("controls.scheme_hint")
        )
        this.switcher_move_up := this.AddButton("x254 y456 w84 h30 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.move_up"))
        this.switcher_move_up.OnEvent("Click", (*) => this.MoveSwitcherSchema(-1))
        this.switcher_move_down := this.AddButton("x348 y456 w84 h30 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.move_down"))
        this.switcher_move_down.OnEvent("Click", (*) => this.MoveSwitcherSchema(1))
        this.switcher_schema_settings := this.AddButton(
            "x654 y456 w120 h30 Disabled Hidden +0x2000",
            RabbitI18n.Text("controls.scheme_settings")
        )
        this.switcher_schema_settings.OnEvent("Click", (*) => this.OpenSelectedSchemaSettings())
        this.switcher_fix_order := this.AddCheckbox(
            "x254 y496 w510 h24 Hidden",
            RabbitI18n.Text("controls.always_first")
        )
        this.switcher_fix_order.OnEvent("Click", (*) => this.MarkSwitcherDirty())
        this.switcher_schema_help := this.AddText(
            "x254 y526 w520 h32 cGray Hidden",
            RabbitI18n.Text("controls.restore_scheme_hint")
        )
        this.switcher_schema_controls := [
            this.switcher_list_header,
            this.switcher_list,
            this.switcher_details,
            this.switcher_move_up,
            this.switcher_move_down,
            this.switcher_schema_settings,
            this.switcher_fix_order,
            this.switcher_schema_help,
        ]

        this.switcher_tabs.UseTab(2)
        this.switcher_caption_label := this.AddText("x254 y174 w88 h24 Hidden", RabbitI18n.Text("controls.menu_title"))
        this.switcher_caption := this.AddEdit("x344 y170 w430 r1 -Multi Hidden")
        this.switcher_caption.OnEvent("Change", (*) => this.MarkSwitcherDirty())
        this.switcher_hotkeys_label := this.AddText("x254 y206 w88 h24 Hidden", RabbitI18n.Text("controls.hotkeys"))
        this.switcher_hotkeys := this.AddEdit("x344 y202 w430 r1 -Multi Hidden")
        this.SetEditCue(this.switcher_hotkeys, RabbitI18n.Text("controls.hotkeys_hint"))
        this.switcher_hotkeys.OnEvent("Change", (*) => this.MarkSwitcherDirty())
        this.switcher_fold_options := this.AddCheckbox("x254 y234 w208 h24 Hidden",
            RabbitI18n.Text("controls.fold_options"))
        this.switcher_fold_options.OnEvent("Click", (*) => this.OnSwitcherFoldChanged())
        this.switcher_abbreviate_options := this.AddCheckbox("x478 y234 w208 h24 Hidden",
            RabbitI18n.Text("controls.abbreviate"))
        this.switcher_abbreviate_options.OnEvent("Click", (*) => this.OnSwitcherDisplayChanged())
        this.switcher_prefix_label := this.AddText("x254 y270 w48 h24 Hidden", RabbitI18n.Text("controls.prefix"))
        this.switcher_prefix := this.AddEdit("x304 y266 w100 r1 -Multi Hidden")
        this.switcher_prefix.OnEvent("Change", (*) => this.OnSwitcherDisplayChanged())
        this.switcher_separator_label := this.AddText("x416 y270 w64 h24 Hidden", RabbitI18n.Text("controls.separator"))
        this.switcher_separator := this.AddEdit("x482 y266 w100 r1 -Multi Hidden")
        this.switcher_separator.OnEvent("Change", (*) => this.OnSwitcherDisplayChanged())
        this.switcher_suffix_label := this.AddText("x594 y270 w48 h24 Hidden", RabbitI18n.Text("controls.suffix"))
        this.switcher_suffix := this.AddEdit("x644 y266 w130 r1 -Multi Hidden")
        this.switcher_suffix.OnEvent("Change", (*) => this.OnSwitcherDisplayChanged())
        this.switcher_preview := this.AddText("x254 y298 w520 h24 cGray Hidden", "")

        this.switcher_save_group := this.AddGroupBox("x246 y326 w538 h228 Hidden", RabbitI18n.Text("controls.remember"))
        this.switcher_save_help := this.AddText(
            "x260 y348 w510 h38 cGray Hidden",
            RabbitI18n.Text("controls.remember_hint")
        )
        this.switcher_save_list := this.AddListView(
            (this.initial_dark_mode ? "x260 y408 w510 h92 -Hdr" : "x260 y384 w510 h116")
                . " Checked NoSort -Multi Hidden",
            [RabbitI18n.Text("controls.option_id"), RabbitI18n.Text("controls.source")]
        )
        this.switcher_option_name_header := this.AddText(
            "x260 y384 w232 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.option_id")
        )
        this.switcher_option_source_header := this.AddText(
            "x492 y384 w278 h24 +0x200 Hidden" . surface_options,
            "  " . RabbitI18n.Text("controls.source")
        )
        this.switcher_save_list.OnEvent(
            "ItemCheck",
            (ctrl, row, checked) => this.OnSwitcherOptionCheck(row, checked)
        )
        this.switcher_option_add := this.AddButton("x260 y510 w92 h30 Hidden +0x2000",
            RabbitI18n.Text("controls.add_custom"))
        this.switcher_option_add.OnEvent("Click", (*) => this.AddSwitcherOption())
        this.switcher_option_delete := this.AddButton("x362 y510 w92 h30 Hidden +0x2000",
            RabbitI18n.Text("controls.delete"))
        this.switcher_option_delete.OnEvent("Click", (*) => this.DeleteSwitcherOption())
        this.switcher_option_note := this.AddText(
            "x468 y512 w302 h34 cGray Hidden",
            RabbitI18n.Text("controls.remember_menu_only")
        )
        this.switcher_menu_controls := [
            this.switcher_caption_label,
            this.switcher_caption,
            this.switcher_hotkeys_label,
            this.switcher_hotkeys,
            this.switcher_fold_options,
            this.switcher_abbreviate_options,
            this.switcher_prefix_label,
            this.switcher_prefix,
            this.switcher_separator_label,
            this.switcher_separator,
            this.switcher_suffix_label,
            this.switcher_suffix,
            this.switcher_preview,
            this.switcher_save_group,
            this.switcher_save_help,
            this.switcher_save_list,
            this.switcher_option_add,
            this.switcher_option_delete,
            this.switcher_option_note,
        ]
        if this.initial_dark_mode {
            this.switcher_menu_controls.InsertAt(
                1,
                this.switcher_option_name_header,
                this.switcher_option_source_header
            )
        }

        this.switcher_tabs.UseTab(3)
        this.rime_depot_settings_group := this.AddGroupBox(
            "x246 y174 w538 h294 Hidden",
            RabbitI18n.Text("depot.settings")
        )
        this.rime_depot_url_label := this.AddText(
            "x260 y202 w92 h24 Hidden",
            RabbitI18n.Text("depot.rppi_url")
        )
        this.rime_depot_url_edit := this.AddEdit("x358 y198 w412 r1 -Multi Hidden")
        this.rime_depot_proxy_label := this.AddText(
            "x260 y238 w92 h24 Hidden",
            RabbitI18n.Text("depot.proxy")
        )
        this.rime_depot_proxy_edit := this.AddEdit("x358 y234 w412 r1 -Multi Hidden")
        this.rime_depot_use_git := this.AddCheckbox(
            "x260 y270 w250 h24 Hidden",
            RabbitI18n.Text("depot.use_git")
        )
        this.rime_depot_git_path_label := this.AddText(
            "x260 y306 w58 h24 Hidden",
            RabbitI18n.Text("depot.git_path")
        )
        this.rime_depot_git_path_edit := this.AddEdit("x324 y302 w354 r1 -Multi Hidden")
        this.rime_depot_git_path_browse := this.AddButton(
            "x688 y302 w82 h26 +0x2000 Hidden",
            RabbitI18n.Text("depot.browse")
        )
        this.rime_depot_git_path_hint := this.AddText(
            "x260 y336 w510 h22 cGray Hidden",
            RabbitI18n.Text("depot.git_path_hint")
        )
        this.rime_depot_open_button := this.AddButton(
            "x260 y374 w200 h30 +0x2000 Hidden",
            RabbitI18n.Text("depot.open_downloader")
        )
        this.rime_depot_status := this.AddText("x260 y416 w510 h22 cGray Hidden", "")
        this.rime_depot_controls := [
            this.rime_depot_settings_group,
            this.rime_depot_url_label,
            this.rime_depot_url_edit,
            this.rime_depot_proxy_label,
            this.rime_depot_proxy_edit,
            this.rime_depot_use_git,
            this.rime_depot_git_path_label,
            this.rime_depot_git_path_edit,
            this.rime_depot_git_path_browse,
            this.rime_depot_git_path_hint,
            this.rime_depot_open_button,
            this.rime_depot_status,
        ]
        this.rime_depot_url_edit.OnEvent("Change", (*) => this.OnRimeDepotSettingsChanged())
        this.rime_depot_proxy_edit.OnEvent("Change", (*) => this.OnRimeDepotSettingsChanged())
        this.rime_depot_use_git.OnEvent("Click", (*) => this.OnRimeDepotSettingsChanged())
        this.rime_depot_git_path_edit.OnEvent("Change", (*) => this.OnRimeDepotSettingsChanged())
        this.rime_depot_git_path_browse.OnEvent("Click", (*) => this.BrowseRimeDepotGitPath())
        this.rime_depot_open_button.OnEvent("Click", (*) => this.OpenRimeDepot())
        this.switcher_tabs.UseTab()
        this.switcher_status := this.AddText("x230 y628 w570 h18 Hidden", "")
        this.ApplySwitcherConfigToolTips()
    }

    ApplySwitcherConfigToolTips() {
        RabbitConfigToolTip.Apply("default", "schema_list", this.switcher_list_header, this.switcher_list,
            this.switcher_move_up, this.switcher_move_down)
        RabbitConfigToolTip.Apply("default", "switcher/fix_schema_list_order", this.switcher_fix_order)
        RabbitConfigToolTip.Apply("default", "switcher/caption", this.switcher_caption_label, this.switcher_caption)
        RabbitConfigToolTip.Apply("default", "switcher/hotkeys", this.switcher_hotkeys_label, this.switcher_hotkeys)
        RabbitConfigToolTip.Apply("default", "switcher/fold_options", this.switcher_fold_options)
        RabbitConfigToolTip.Apply("default", "switcher/abbreviate_options", this.switcher_abbreviate_options)
        RabbitConfigToolTip.Apply("default", "switcher/option_list_prefix", this.switcher_prefix_label, this.switcher_prefix)
        RabbitConfigToolTip.Apply("default", "switcher/option_list_separator",
            this.switcher_separator_label, this.switcher_separator)
        RabbitConfigToolTip.Apply("default", "switcher/option_list_suffix", this.switcher_suffix_label, this.switcher_suffix)
        RabbitConfigToolTip.Apply("default", "switcher/save_options", this.switcher_save_group,
            this.switcher_save_list, this.switcher_option_add, this.switcher_option_delete)
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.RPPI_URL_KEY,
            this.rime_depot_url_label, this.rime_depot_url_edit)
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.PROXY_KEY,
            this.rime_depot_proxy_label, this.rime_depot_proxy_edit)
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.USE_GIT_KEY, this.rime_depot_use_git)
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.GIT_PATH_KEY,
            this.rime_depot_git_path_label, this.rime_depot_git_path_edit, this.rime_depot_git_path_browse)
    }

    CreateAboutControls() {
        this.about_page := RabbitAboutPage(this, 230, 136, 570, this.ShowMessage.Bind(this))
    }

    CreateMaintenanceControls() {
        this.maintenance_group := this.AddGroupBox("x230 y136 w570 h220 Hidden", RabbitI18n.Text("pages.maintenance"))
        this.maintenance_text := this.AddText(
            "x254 y174 w520 h52 Hidden",
            RabbitI18n.Text("controls.maintenance_hint")
        )
        this.deploy_button := this.AddButton("x254 y246 w130 h32 Hidden +0x2000", RabbitI18n.Text("tray.deploy"))
        this.deploy_button.OnEvent("Click", (*) => this.RunDeploy())
        this.sync_button := this.AddButton("x398 y246 w130 h32 Hidden +0x2000", RabbitI18n.Text("controls.sync"))
        this.sync_button.OnEvent("Click", (*) => this.RunSync())
        this.operation_status := this.AddText("x254 y302 w520 h28 Hidden", "")
    }

    SetEditCue(ctrl, text) {
        static EM_SETCUEBANNER := 0x1501
        DllCall(
            "User32\SendMessageW",
            "Ptr",
            ctrl.Hwnd,
            "UInt",
            EM_SETCUEBANNER,
            "Ptr",
            true,
            "WStr",
            text,
            "Ptr"
        )
    }

    SelectPage(index) {
        local page, was_pending := false
        if index < 1 || index > RabbitSettingsWindow.pages.Length {
            return false
        }
        if this.installing && RabbitSettingsWindow.pages[index].id != "input-schemes" {
            if this.selected_page && this.navigation.Value != this.selected_page {
                this.navigation.Choose(this.selected_page)
            }
            return false
        }
        this.selected_page := index
        if this.navigation.Value != index {
            this.navigation.Choose(index)
        }
        page := RabbitSettingsWindow.pages[index]
        this.page_title.Value := page.title
        this.page_description.Value := page.description
        this.SetPlaceholderVisible(
            index != 1 && index != 2 && index != 3 && index != 4 && index != 5 && index != 6 && index != 7
        )
        this.appearance_page.SetVisible(index = 1)
        this.SetSwitcherVisible(index = 2)
        if index = 3 {
            this.EnsurePageControls(3)
        }
        if this.page_controls_created.Has(3) {
            this.behavior_page.SetVisible(index = 3)
        }
        if index = 4 {
            this.EnsurePageControls(4)
        }
        if this.page_controls_created.Has(4) {
            this.application_page.SetVisible(index = 4)
        }
        if index = 5 {
            this.EnsurePageControls(5)
        }
        if this.page_controls_created.Has(5) {
            this.dictionary_page.SetVisible(index = 5)
        }
        this.SetMaintenanceVisible(index = 6)
        this.SetAboutVisible(index = 7)
        this.ResizeForPage(index)
        if this.initial_page_load_pending && !this.window_shown {
            this.footer_status.Value := RabbitI18n.Text("settings.loading")
            this.UpdateApplyButton()
            return true
        }
        if this.initial_page_load_pending {
            was_pending := true
            this.initial_page_load_pending := false
            SetTimer(this.initial_page_load_callback, 0)
        }
        this.LoadPageSettings(index)
        if was_pending {
            this.FinishInitialPageLoad()
        }
        this.UpdateApplyButton()
        return true
    }

    LoadPageSettings(index) {
        if index = 1 {
            this.appearance_page.EnsureSettings()
            if this.window_shown {
                this.appearance_page.RenderPreview()
            }
        } else if index = 2 {
            this.EnsureSwitcherSettings()
            if this.switcher_tabs.Value = 3 {
                this.EnsureRimeDepotSettings()
            }
        } else if index = 3 {
            this.behavior_page.EnsureSettings()
        } else if index = 4 {
            this.application_page.EnsureSettings()
        } else if index = 5 {
            this.dictionary_page.EnsureSettings()
        }
    }

    LoadInitialPage() {
        if this.disposed || !this.initial_page_load_pending {
            return
        }
        this.initial_page_load_pending := false
        this.LoadPageSettings(this.selected_page)
        this.FinishInitialPageLoad()
        this.UpdateApplyButton()
    }

    FinishInitialPageLoad() {
        if this.footer_status.Value = RabbitI18n.Text("settings.loading") {
            this.footer_status.Value := this.installing
                ? RabbitI18n.Text("controls.first_install_hint")
                : RabbitI18n.Text("controls.save_hint")
        }
    }

    GetPageWindowHeight(index := 0) {
        if !index {
            index := this.selected_page
        }
        if index = 1 {
            return RabbitAppearanceSettingsPage.HEIGHT
        }
        if index = 2 {
            return RabbitSettingsWindow.SWITCHER_HEIGHT
        }
        if index = 7 {
            return Max(RabbitSettingsWindow.ABOUT_HEIGHT, 136 + (HasProp(this, "about_page") ? this.about_page.height : 0) + 68)
        }
        return index = 3 ? RabbitBehaviorSettingsPage.HEIGHT : RabbitSettingsWindow.COMPACT_HEIGHT
    }

    ResizeForPage(index := 0) {
        local height := this.GetPageWindowHeight(index)
        this.LayoutSharedControls(height)
        if !this.window_shown {
            return
        }
        super.Show(Format(
            "NA w{} h{}",
            RabbitSettingsWindow.WINDOW_WIDTH,
            height
        ))
        this.ClampWindowToWorkArea()
    }

    LayoutSharedControls(height) {
        this.navigation.Move(, , , height - 170)
        this.apply_button.Move(, height - 66)
        this.sidebar_divider.Move(, , , height - 62)
        this.footer_status.Move(, height - 48)
    }

    ClampWindowToWorkArea() {
        local height, info, width, x, y
        WinGetPos(&x, &y, &width, &height, "ahk_id " . this.Hwnd)
        info := RabbitPopupPlacement.GetWorkAreaAt(x + width / 2, y + height / 2)
        if !info {
            return
        }
        local clamped_y := Min(Max(y, info.work.top), Max(info.work.top, info.work.bottom - height))
        if clamped_y != y {
            WinMove(x, clamped_y, , , "ahk_id " . this.Hwnd)
        }
    }

    SetPlaceholderVisible(visible) {
        this.placeholder.Visible := visible
        this.placeholder_text.Visible := visible
    }

    SetSwitcherVisible(visible) {
        if visible {
            this.EnsurePageControls(2)
        }
        if !this.page_controls_created.Has(2) {
            return
        }
        this.switcher_tabs.Visible := visible
        this.SetSwitcherTabControlsVisible(visible)
        this.switcher_status.Visible := visible
        if visible && this.switcher_tabs.Value = 3 {
            this.EnsureRimeDepotSettings()
        }
    }

    SetSwitcherTabControlsVisible(visible) {
        local schema_visible := visible && this.switcher_tabs.Value = 1
        local menu_visible := visible && this.switcher_tabs.Value = 2
        local depot_visible := visible && this.switcher_tabs.Value = 3
        for ctrl in this.switcher_schema_controls {
            ctrl.Visible := schema_visible && (ctrl != this.switcher_list_header || this.initial_dark_mode)
        }
        for ctrl in this.switcher_menu_controls {
            ctrl.Visible := menu_visible
        }
        for ctrl in this.rime_depot_controls {
            ctrl.Visible := depot_visible
        }
        if depot_visible {
            this.UpdateRimeDepotGitPathState()
        }
    }

    OnSwitcherTabChanged() {
        if this.switcher_tabs.Value = 2 {
            this.RefreshSwitcherOptions()
        } else if this.switcher_tabs.Value = 3 {
            this.EnsureRimeDepotSettings()
        }
        this.SetSwitcherTabControlsVisible(this.selected_page = 2)
    }

    SetMaintenanceVisible(visible) {
        if visible {
            this.EnsurePageControls(6)
        }
        if !this.page_controls_created.Has(6) {
            return
        }
        this.maintenance_group.Visible := visible
        this.maintenance_text.Visible := visible
        this.deploy_button.Visible := visible
        this.sync_button.Visible := visible
        this.operation_status.Visible := visible
    }

    SetAboutVisible(visible) {
        if visible {
            this.EnsurePageControls(7)
        }
        if !this.page_controls_created.Has(7) {
            return
        }
        this.about_page.SetVisible(visible)
    }

    RunOwnedDialog(callback) {
        this.Opt("+OwnDialogs")
        try {
            return callback.Call()
        } finally {
            this.Opt("-OwnDialogs")
        }
    }

    ShowMessage(text, title := "", options := "") {
        return this.RunOwnedDialog(MsgBox.Bind(text, title, options))
    }

    SelectFile(options := "", root_dir_or_file := "", title := "", filter := "") {
        return this.RunOwnedDialog(FileSelect.Bind(options, root_dir_or_file, title, filter))
    }

    GetAppearancePreviewLabels() {
        local labels
        if (labels := this.behavior_page.CandidateLabels()) {
            return labels
        }

        if !this.appearance_preview_labels_loaded {
            this.appearance_preview_labels_loaded := true
            if this.workflow && HasMethod(this.workflow, "ReadCandidateLabels") {
                try {
                    labels := this.workflow.ReadCandidateLabels()
                    if labels is Array {
                        this.appearance_preview_labels := labels.Clone()
                    }
                }
            }
        }
        return this.appearance_preview_labels.Clone()
    }

    HasUnsavedSettings() {
        return this.appearance_page.dirty || this.switcher_dirty || this.behavior_page.dirty ||
            this.application_page.dirty || this.rime_depot_dirty
    }

    PromptUnsavedSettings() {
        if this.close_prompt {
            return this.close_prompt.Call()
        }
        return this.ShowMessage(
            RabbitI18n.Text("messages.close_prompt"),
            RabbitI18n.Text("about.message_title"),
            "YesNoCancel Icon!"
        )
    }

    PromptInstallationClose() {
        if this.close_prompt {
            return this.close_prompt.Call()
        }
        return this.ShowMessage(
            RabbitI18n.Text("messages.install_close_prompt"),
            RabbitI18n.Text("about.message_title"),
            "YesNo Icon!"
        )
    }

    ApplyAllPendingSettings() {
        local appearance_values := 0
        local behavior_values := 0
        local switcher_values := 0
        local rime_depot_values := 0
        local deployment_plan := RabbitDeploymentPlan()
        local deploy_result
        if this.IsRimeDepotBusy() {
            this.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if this.installing {
            return this.CompleteInstallation()
        }
        if !this.HasUnsavedSettings() {
            return !this.activation_pending || this.deploying
                || this.Deploy(this.pending_plan) = 0
        }

        if this.switcher_dirty {
            try {
                switcher_values := this.GetSwitcherValues()
            } catch as err {
                this.SelectPage(2)
                this.switcher_status.Value := err.Message
                return false
            }
            if switcher_values.schema_ids.Length = 0 {
                this.SelectPage(2)
                this.switcher_status.Value := RabbitI18n.Text("controls.need_scheme")
                return false
            }
            deployment_plan.Merge(this.switcher_model.GetDeploymentPlan(switcher_values))
        }
        if this.appearance_page.dirty {
            try {
                appearance_values := this.appearance_page.GetValues()
            } catch as err {
                this.SelectPage(1)
                this.appearance_page.status.Value := err.Message
                return false
            }
            deployment_plan.RequireRabbitConfig()
        }
        if this.behavior_page.dirty {
            try {
                behavior_values := this.behavior_page.PrepareSave(deployment_plan)
            } catch as err {
                this.SelectPage(3)
                this.behavior_page.status.Value := err.Message
                return false
            }
        }
        if this.rime_depot_dirty {
            if !this.EnsureRimeDepotSettings() {
                return false
            }
            try {
                rime_depot_values := this.GetRimeDepotSettingsFromControls()
            } catch as err {
                this.ShowRimeDepotSettingsError(err.Message)
                return false
            }
            deployment_plan.RequireRabbitConfig()
        }
        if this.application_page.dirty {
            deployment_plan.RequireRabbitConfig()
        }

        if !this.TryBeginParentOperation() {
            return false
        }
        this.footer_status.Value := RabbitI18n.Text("controls.saving_all")
        try {
            if this.appearance_page.dirty && !this.appearance_page.Save(appearance_values) {
                this.SelectPage(1)
                this.appearance_page.status.Value := RabbitI18n.Text("controls.appearance_save_error")
                return false
            }
            if this.switcher_dirty {
                if !this.switcher_model || !this.switcher_model.Save(switcher_values) {
                    this.SelectPage(2)
                    this.switcher_status.Value := RabbitI18n.Text("controls.schemes_save_error")
                    return false
                }
            }
            if this.behavior_page.dirty {
                if !this.behavior_page.Save(behavior_values) {
                    this.SelectPage(3)
                    this.behavior_page.status.Value := RabbitI18n.Text("controls.behavior_save_error")
                    return false
                }
            }
            if this.application_page.dirty {
                if !this.application_page.Save() {
                    this.SelectPage(4)
                    this.application_page.status.Value := RabbitI18n.Text("controls.applications_save_error")
                    return false
                }
            }
            if this.rime_depot_dirty && !this.PersistRimeDepotSettings(rime_depot_values) {
                this.ShowRimeDepotSettingsError(RabbitI18n.Text("depot.settings_save_error"))
                return false
            }

            deploy_result := this.Deploy(deployment_plan)
            if deploy_result != 0 {
                this.footer_status.Value := RabbitI18n.Text("controls.redeploy_error")
                return false
            }

            if this.appearance_page.dirty {
                this.appearance_page.AcceptSave()
            }
            if this.switcher_dirty {
                this.switcher_dirty := false
                this.switcher_status.Value := RabbitI18n.Text("controls.schemes_saved")
            }
            local reload_behavior := this.behavior_page.AcceptSave()
            local reload_applications := this.application_page.dirty
            if this.application_page.dirty {
                this.application_page.AcceptSave()
            }
            if this.rime_depot_dirty {
                this.AcceptRimeDepotSettings(rime_depot_values)
                this.rime_depot_dirty := false
                this.rime_depot_sync_pending := true
                this.SetRimeDepotStatus(RabbitI18n.Text("depot.settings_saved"))
            }
            ; Accept every saved draft before a fallible refresh. Worker deployments
            ; rebind models during maintenance instead of reading stale defaults here.
            if !HasMethod(this.workflow, "Submit") {
                if reload_behavior {
                    this.behavior_page.Reload()
                }
                if reload_applications {
                    this.application_page.Reload()
                }
            }
            this.footer_status.Opt("cGray")
            this.footer_status.Value := RabbitI18n.Text("controls.all_saved")
            this.UpdateApplyButton()
            return true
        } catch as err {
            this.footer_status.Value := RabbitI18n.Text("messages.save_error", Map("reason", err.Message))
            return false
        } finally {
            if !this.EndParentOperation() {
                this.SurfaceRimeDepotSyncWarning()
            }
        }
    }

    CompleteInstallation() {
        local async_deployment, deploy_result, values
        if this.IsRimeDepotBusy() {
            this.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if !this.installing || !this.EnsureSwitcherSettings() {
            return false
        }
        try {
            values := this.GetSwitcherValues()
        } catch as err {
            this.switcher_status.Value := err.Message
            return false
        }
        if values.schema_ids.Length = 0 {
            this.switcher_status.Value := RabbitI18n.Text("controls.need_scheme")
            return false
        }

        if !this.TryBeginParentOperation() {
            return false
        }
        this.footer_status.Value := RabbitI18n.Text("controls.install_saving")
        try {
            if !this.switcher_model.Save(values, true) {
                this.switcher_status.Value := RabbitI18n.Text("controls.schemes_save_error")
                return false
            }
            this.DisposeSwitcherSettings()
            async_deployment := HasMethod(this.workflow, "Submit")
            deploy_result := this.UpdateWorkspace(
                async_deployment ? this.OnInstallationDeploymentComplete.Bind(this) : 0
            )
            if deploy_result != 0 {
                this.EnsureSwitcherSettings()
                this.footer_status.Value := RabbitI18n.Text("controls.install_error")
                return false
            }
            return async_deployment ? true : this.FinishInstallationDeployment(0, true)
        } catch as err {
            this.EnsureSwitcherSettings()
            this.footer_status.Value := RabbitI18n.Text("messages.install_error", Map("reason", err.Message))
            return false
        } finally {
            this.EndParentOperation()
        }
    }

    UpdateApplyButton() {
        if this.installing {
            this.apply_button.Text := RabbitI18n.Text("settings.install")
            this.apply_button.Enabled := !this.IsRimeDepotBusy()
                && !this.parent_operation_busy && !this.deploying
            return
        }
        this.apply_button.Text := RabbitI18n.Text("settings.apply")
        this.apply_button.Enabled := (this.HasUnsavedSettings() || this.activation_pending)
            && !this.deploying
            && !this.IsRimeDepotBusy() && !this.parent_operation_busy
    }

    EnsureRimeDepotSettings() {
        if this.rime_depot_settings {
            return true
        }
        if !this.page_controls_created.Has(2) {
            this.EnsurePageControls(2)
        }
        if !this.workflow || !HasMethod(this.workflow, "CreateRimeDepotSettings") {
            this.SetRimeDepotStatus(RabbitI18n.Text("depot.unavailable"), true)
            return false
        }
        try {
            this.rime_depot_settings := this.workflow.CreateRimeDepotSettings()
            this.rime_depot_settings := this.rime_depot_settings is RabbitRimeDepotSettings
                ? RabbitRimeDepotSettings(this.rime_depot_settings.ToMap())
                : RabbitRimeDepotSettings(this.rime_depot_settings)
            this.PopulateRimeDepotSettings()
            return true
        } catch as err {
            this.SetRimeDepotStatus(err.Message, true)
            return false
        }
    }

    PopulateRimeDepotSettings() {
        if !this.rime_depot_settings || !HasProp(this, "rime_depot_url_edit") {
            return false
        }
        this.rime_depot_loading := true
        try {
            this.rime_depot_url_edit.Value := this.rime_depot_settings.rppi_url
            this.rime_depot_proxy_edit.Value := this.rime_depot_settings.proxy
            this.rime_depot_use_git.Value := this.rime_depot_settings.use_git ? 1 : 0
            this.rime_depot_git_path_edit.Value := this.rime_depot_settings.git_path
            this.rime_depot_dirty := false
            this.UpdateRimeDepotGitPathState()
            this.UpdateRimeDepotOpenButton()
        } finally {
            this.rime_depot_loading := false
        }
        return true
    }

    GetRimeDepotSettingsFromControls() {
        local values, rppi_url
        if !this.EnsureRimeDepotSettings() {
            throw Error(RabbitI18n.Text("depot.unavailable"))
        }
        rppi_url := Trim(this.rime_depot_url_edit.Value)
        if rppi_url = "" {
            throw ValueError(RabbitI18n.Text("depot.rppi_url_required"))
        }
        if !RegExMatch(rppi_url, "i)^https?://[^\s]+$") {
            throw ValueError(RabbitI18n.Text("depot.rppi_url_invalid"))
        }
        values := RabbitRimeDepotSettings(Map(
            "rppi_url", rppi_url,
            "proxy", Trim(this.rime_depot_proxy_edit.Value),
            "use_git", !!this.rime_depot_use_git.Value,
            "git_path", Trim(this.rime_depot_git_path_edit.Value)
        ))
        return values
    }

    OnRimeDepotSettingsChanged(*) {
        if this.disposed || this.rime_depot_loading {
            return
        }
        this.rime_depot_dirty := this.RimeDepotSettingsDiffer()
        this.SetRimeDepotStatus(RabbitI18n.Text(
            this.rime_depot_dirty ? "depot.settings_dirty" : "depot.settings_saved"
        ))
        this.UpdateRimeDepotGitPathState()
        this.UpdateRimeDepotOpenButton()
        this.UpdateApplyButton()
    }

    RimeDepotSettingsDiffer() {
        if !this.rime_depot_settings {
            return true
        }
        return Trim(this.rime_depot_url_edit.Value) !== this.rime_depot_settings.rppi_url
            || Trim(this.rime_depot_proxy_edit.Value) !== this.rime_depot_settings.proxy
            || !!this.rime_depot_use_git.Value != !!this.rime_depot_settings.use_git
            || Trim(this.rime_depot_git_path_edit.Value) !== this.rime_depot_settings.git_path
    }

    UpdateRimeDepotOpenButton() {
        if !HasProp(this, "rime_depot_open_button") {
            return false
        }
        this.rime_depot_open_button.Text := RabbitI18n.Text(
            this.rime_depot_dirty ? "depot.save_and_open_downloader" : "depot.open_downloader"
        )
        return true
    }

    UpdateRimeDepotGitPathState() {
        local enabled
        if !HasProp(this, "rime_depot_git_path_edit") {
            return false
        }
        enabled := !this.disposed && !this.parent_operation_busy && !this.rime_depot_busy
            && !!this.rime_depot_use_git.Value
        this.rime_depot_git_path_edit.Enabled := enabled
        this.rime_depot_git_path_browse.Enabled := enabled
        return true
    }

    BrowseRimeDepotGitPath(*) {
        local selected
        if this.disposed || this.parent_operation_busy || this.rime_depot_busy {
            return false
        }
        try {
            selected := FileSelect(3, A_WinDir, RabbitI18n.Text("depot.select_git"), "Executable (*.exe)")
            if selected {
                this.rime_depot_git_path_edit.Value := selected
                this.OnRimeDepotSettingsChanged()
            }
            return true
        } catch as err {
            this.SetRimeDepotStatus(
                RabbitI18n.Text("depot.browse_error", Map("reason", err.Message)),
                true
            )
            return false
        }
    }

    ShowRimeDepotSettingsError(message) {
        this.SelectPage(2)
        if this.switcher_tabs.Value != 3 {
            this.switcher_tabs.Choose(3)
            this.OnSwitcherTabChanged()
        }
        this.SetRimeDepotStatus(message, true)
        return false
    }

    PersistRimeDepotSettings(values) {
        if !this.workflow || !HasMethod(this.workflow, "SaveRimeDepotSettings") {
            return false
        }
        return !!this.workflow.SaveRimeDepotSettings(values.ToMap())
    }

    AcceptRimeDepotSettings(values) {
        this.rime_depot_settings := RabbitRimeDepotSettings(values.ToMap())
        return this.PopulateRimeDepotSettings()
    }

    GetRimeDepotSettings() {
        if !this.rime_depot_settings && !this.EnsureRimeDepotSettings() {
            return 0
        }
        return RabbitRimeDepotSettings(this.rime_depot_settings.ToMap())
    }

    SyncRimeDepotWindowSettings() {
        local child := this.rime_depot_window, message := ""
        if !IsObject(child) || (HasProp(child, "disposed") && child.disposed) {
            if child {
                this.DisposeRimeDepotWindow()
            }
            return true
        }
        if !HasMethod(child, "SetSettings") || (HasMethod(child, "IsBusy") && child.IsBusy()) {
            message := RabbitI18n.Text("depot.reconfigure_error")
        } else {
            try {
                if child.SetSettings(this.rime_depot_settings) {
                    return true
                }
                message := RabbitI18n.Text("depot.reconfigure_error")
            } catch as err {
                message := RabbitI18n.Text(
                    "depot.reconfigure_error_reason",
                    Map("reason", err.Message)
                )
            }
        }
        ; A child which rejected the accepted snapshot is stale.  Clear it
        ; before returning so callers cannot activate it with old settings.
        this.DisposeRimeDepotWindow()
        this.SetRimeDepotStatus(message, true)
        return false
    }

    DisposeRimeDepotWindow() {
        local child := this.rime_depot_window, dispose_succeeded := true
        this.rime_depot_window := 0
        if IsObject(child) && HasMethod(child, "Dispose") {
            try child.Dispose()
            catch {
                dispose_succeeded := false
            }
        }
        ; A failed disposal must not strand the parent in the child-busy state
        ; after the stale reference has been cleared.
        this.SetRimeDepotBusy(false)
        return dispose_succeeded
    }

    OpenRimeDepot(*) {
        local async_deployment, values := 0, deploy_result, transaction_succeeded := false
        local sync_succeeded := true
        if this.disposed || this.parent_operation_busy || this.IsRimeDepotBusy() {
            if !this.disposed {
                this.SetRimeDepotStatus(RabbitI18n.Text("depot.busy"), true)
            }
            return false
        }
        if !this.EnsureRimeDepotSettings() {
            return false
        }
        if !this.rime_depot_dirty {
            return this.StartRimeDepot()
        }
        try {
            values := this.GetRimeDepotSettingsFromControls()
        } catch as err {
            return this.ShowRimeDepotSettingsError(err.Message)
        }
        if !this.TryBeginParentOperation() {
            return false
        }
        this.footer_status.Value := RabbitI18n.Text("controls.saving")
        try {
            if !this.PersistRimeDepotSettings(values) {
                this.ShowRimeDepotSettingsError(RabbitI18n.Text("depot.settings_save_error"))
                return false
            }
            async_deployment := HasMethod(this.workflow, "Submit")
            deploy_result := this.Deploy(
                RabbitDeploymentPlan.RabbitConfig(),
                async_deployment ? this.OnRimeDepotOpenDeploymentComplete.Bind(this) : 0
            )
            if deploy_result != 0 {
                this.footer_status.Value := RabbitI18n.Text("controls.redeploy_error")
                return false
            }
            this.AcceptRimeDepotSettings(values)
            this.rime_depot_dirty := false
            this.rime_depot_sync_pending := true
            this.SetRimeDepotStatus(RabbitI18n.Text("depot.settings_saved"))
            this.footer_status.Opt("cGray")
            this.footer_status.Value := this.HasUnsavedSettings()
                ? RabbitI18n.Text("controls.save_hint")
                : RabbitI18n.Text("controls.all_saved")
            transaction_succeeded := true
        } catch as err {
            this.footer_status.Value := RabbitI18n.Text(
                "messages.save_error",
                Map("reason", err.Message)
            )
            return false
        } finally {
            sync_succeeded := this.EndParentOperation()
        }
        if !transaction_succeeded {
            return false
        }
        if async_deployment {
            return true
        }
        ; EndParentOperation clears a child which rejected the accepted
        ; snapshot.  A successful Open transaction must then create a fresh
        ; child rather than activating that stale instance.
        if !sync_succeeded && this.rime_depot_window {
            this.DisposeRimeDepotWindow()
        }
        return this.StartRimeDepot()
    }

    OnRimeDepotOpenDeploymentComplete(result, resumed) {
        if this.disposed {
            return
        }
        if result != 0 || !resumed {
            this.SetRimeDepotStatus(RabbitI18n.Text("controls.redeploy_error"), true)
            return
        }
        this.StartRimeDepot()
    }

    StartRimeDepot() {
        local window := 0, factory, window_height
        if this.disposed || this.parent_operation_busy || this.IsRimeDepotBusy() {
            if !this.disposed {
                this.footer_status.Value := RabbitI18n.Text("depot.busy")
            }
            return false
        }
        if this.rime_depot_window && (!HasProp(this.rime_depot_window, "disposed")
            || !this.rime_depot_window.disposed) {
            try {
                if HasProp(this.rime_depot_window, "Hwnd") && this.rime_depot_window.Hwnd {
                    if !WinExist("ahk_id " . this.rime_depot_window.Hwnd) {
                        throw Error("The downloader window handle is no longer valid.")
                    }
                    WinActivate("ahk_id " . this.rime_depot_window.Hwnd)
                } else if HasMethod(this.rime_depot_window, "Show") {
                    this.rime_depot_window.Show()
                } else {
                    throw Error("The downloader window cannot be shown.")
                }
                return true
            } catch {
                ; Activation/display failure makes the existing instance
                ; unusable.  Dispose it before falling through to recreation.
                this.DisposeRimeDepotWindow()
            }
        }
        if !this.workflow || !HasMethod(this.workflow, "CreateRimeDepotSettings") {
            this.SetRimeDepotStatus(RabbitI18n.Text("depot.unavailable"), true)
            return false
        }
        if !this.EnsureRimeDepotSettings() {
            return false
        }
        try {
            factory := this.rime_depot_factory
            window := factory.Call(this, this.workflow)
            if !window {
                throw Error(RabbitI18n.Text("depot.unavailable"))
            }
            this.rime_depot_window := window
            if HasMethod(window, "IsBusy") {
                this.SetRimeDepotBusy(window.IsBusy())
            }
            if IsObject(window) && HasProp(window, "Hwnd") && window.Hwnd {
                window_height := HasMethod(window, "ModeWindowHeight")
                    ? window.ModeWindowHeight()
                    : RabbitRimeDepotWindow.WINDOW_HEIGHT
                RabbitDialogPlacement.ShowOnOwnerMonitor(
                    window,
                    this.Hwnd,
                    Format("w{} h{}", RabbitRimeDepotWindow.WINDOW_WIDTH, window_height)
                )
            } else if HasMethod(window, "Show") {
                window.Show()
            }
            return true
        } catch as err {
            if window && HasMethod(window, "Dispose") {
                try window.Dispose()
            }
            this.rime_depot_window := 0
            this.SetRimeDepotStatus(RabbitI18n.Text(
                "depot.open_error",
                Map("reason", err.Message)
            ), true)
            return false
        }
    }

    SetRimeDepotStatus(value, error := false) {
        if HasProp(this, "rime_depot_status") && this.rime_depot_status {
            this.rime_depot_status.Value := value
            this.rime_depot_status.Opt(error ? "cRed" : "cGray")
            return true
        }
        if HasProp(this, "switcher_status") && this.switcher_status {
            this.switcher_status.Value := value
            this.switcher_status.Opt(error ? "cRed" : "cGray")
            return true
        }
        if HasProp(this, "footer_status") && this.footer_status {
            this.footer_status.Value := value
            this.footer_status.Opt(error ? "cRed" : "cGray")
            return true
        }
        return false
    }

    SurfaceRimeDepotSyncWarning() {
        local message := RabbitI18n.Text("depot.reconfigure_error")
        if HasProp(this, "rime_depot_status") && this.rime_depot_status.Value != "" {
            message := this.rime_depot_status.Value
        }
        if HasProp(this, "footer_status") && this.footer_status {
            this.footer_status.Value := message
            this.footer_status.Opt("cRed")
            return true
        }
        return false
    }

    IsRimeDepotBusy() {
        return this.rime_depot_busy || (this.rime_depot_window
            && (!HasProp(this.rime_depot_window, "disposed") || !this.rime_depot_window.disposed)
            && HasMethod(this.rime_depot_window, "IsBusy")
            && this.rime_depot_window.IsBusy())
    }

    IsParentOperationBusy() {
        return this.parent_operation_busy
    }

    SetRimeDepotBusy(busy) {
        this.rime_depot_busy := !!busy
        if this.disposed {
            return
        }
        this.SetRimeDepotOwnerBusy(this.parent_operation_busy || this.rime_depot_busy)
        if this.parent_operation_busy || this.rime_depot_busy {
            this.Opt("+Disabled")
        } else {
            this.Opt("-Disabled")
        }
        this.UpdateRimeDepotGitPathState()
        this.UpdateApplyButton()
    }

    SetRimeDepotOwnerBusy(busy) {
        local child := this.rime_depot_window
        if !IsObject(child) || (HasProp(child, "disposed") && child.disposed)
            || !HasMethod(child, "SetOwnerBusy") {
            return false
        }
        try {
            child.SetOwnerBusy(!!busy)
            return true
        } catch {
            return false
        }
    }

    ParentWindowIsEnabled() {
        return !!DllCall("IsWindowEnabled", "Ptr", this.Hwnd, "Int")
    }

    TryBeginParentOperation() {
        if this.disposed || this.parent_operation_busy || this.IsRimeDepotBusy() {
            if !this.disposed {
                this.footer_status.Value := RabbitI18n.Text("depot.busy")
            }
            return false
        }
        this.parent_operation_restore_enabled := this.ParentWindowIsEnabled()
        this.parent_operation_busy := true
        this.SetRimeDepotOwnerBusy(true)
        this.Opt("+Disabled")
        return true
    }

    EndParentOperation() {
        local sync_succeeded := true
        if !this.parent_operation_busy {
            return false
        }
        this.parent_operation_busy := false
        this.SetRimeDepotOwnerBusy(this.rime_depot_busy)
        if !this.disposed && !this.rime_depot_busy && this.parent_operation_restore_enabled {
            this.Opt("-Disabled")
        }
        if this.rime_depot_sync_pending {
            this.rime_depot_sync_pending := false
            sync_succeeded := this.SyncRimeDepotWindowSettings()
        }
        this.UpdateRimeDepotGitPathState()
        this.UpdateApplyButton()
        return sync_succeeded
    }

    RefreshSwitcherAfterRimeDepotInstall() {
        local draft := 0, old_model := this.switcher_model, refreshed_model := 0
        local was_dirty := this.switcher_dirty
        if this.disposed || !this.workflow || !HasMethod(this.workflow, "CreateSwitcherSettingsModel") {
            return false
        }
        if !this.page_controls_created.Has(2) {
            this.EnsurePageControls(2)
        }
        if old_model && was_dirty {
            draft := this.GetSwitcherValues(false)
        }
        try {
            refreshed_model := this.workflow.CreateSwitcherSettingsModel()
            if !refreshed_model {
                return false
            }
            if draft && HasMethod(refreshed_model, "SetCurrentValues") {
                refreshed_model.SetCurrentValues(draft)
            } else if draft {
                throw Error(RabbitI18n.Text("models.switcher_read"))
            }
            this.switcher_model := refreshed_model
            this.PopulateSwitcherSettings()
            if was_dirty {
                this.switcher_dirty := true
                this.switcher_status.Value := RabbitI18n.Text("controls.schemes_dirty")
                this.footer_status.Value := RabbitI18n.Text("controls.schemes_dirty")
                this.UpdateApplyButton()
            }
            if old_model && old_model !== refreshed_model && HasMethod(old_model, "Dispose") {
                try old_model.Dispose()
            }
            return true
        } catch {
            this.switcher_model := old_model
            this.switcher_dirty := was_dirty
            if refreshed_model && refreshed_model !== old_model && HasMethod(refreshed_model, "Dispose") {
                try refreshed_model.Dispose()
            }
            if old_model && draft && HasMethod(old_model, "SetCurrentValues") {
                try {
                    old_model.SetCurrentValues(draft)
                    this.PopulateSwitcherSettings()
                    this.switcher_dirty := true
                    this.UpdateApplyButton()
                }
            }
            return false
        }
    }

    DeployRimeDepotSettings() {
        if !this.TryBeginParentOperation() {
            return 1
        }
        try {
            return this.UpdateWorkspace()
        } finally {
            this.EndParentOperation()
        }
    }

    EnsureSwitcherSettings() {
        if this.switcher_model {
            return true
        }
        if !this.workflow || !HasMethod(this.workflow, "CreateSwitcherSettingsModel") {
            this.switcher_status.Value := RabbitI18n.Text("controls.schemes_unavailable")
            return false
        }
        try {
            this.switcher_model := this.workflow.CreateSwitcherSettingsModel()
            this.PopulateSwitcherSettings()
            return true
        } catch as err {
            this.switcher_status.Value := err.Message
            return false
        }
    }

    DisposeSwitcherSettings() {
        if this.switcher_model {
            this.switcher_model.Dispose()
            this.switcher_model := 0
        }
        this.switcher_items := Map()
        this.switcher_option_items := Map()
        this.switcher_option_selection := Map()
        this.switcher_custom_options := Map()
        this.switcher_removed_options := Map()
    }

    PopulateSwitcherSettings() {
        local option_name, row
        this.switcher_loading := true
        try {
            this.switcher_items := Map()
            this.switcher_list.Delete()
            for item in this.switcher_model.items {
                row := this.switcher_list.Add(item.selected ? "Check" : "", item.name)
                this.switcher_items[row] := item
            }
            this.switcher_list.ModifyCol(1, 228)
            this.switcher_hotkeys.Value := this.switcher_model.hotkeys
            this.switcher_caption.Value := this.switcher_model.caption
            this.switcher_fold_options.Value := this.switcher_model.fold_options
            this.switcher_abbreviate_options.Value := this.switcher_model.abbreviate_options
            this.switcher_prefix.Value := this.switcher_model.option_list_prefix
            this.switcher_suffix.Value := this.switcher_model.option_list_suffix
            this.switcher_separator.Value := this.switcher_model.option_list_separator
            this.switcher_fix_order.Value := this.switcher_model.fix_schema_list_order
            this.switcher_option_selection := Map()
            this.switcher_custom_options := Map()
            this.switcher_removed_options := Map()
            for option_name in this.switcher_model.save_options {
                this.switcher_option_selection[option_name] := true
            }
            this.RefreshSwitcherOptions()
            this.UpdateSwitcherFoldControls()
            this.UpdateSwitcherPreview()
            this.switcher_dirty := false
            this.UpdateApplyButton()
            this.switcher_status.Value := ""
            if this.switcher_list.GetCount() > 0 {
                this.switcher_list.Modify(1, "Select Focus")
                this.ShowSwitcherDetails(1)
                this.UpdateSwitcherMoveButtons(1)
                this.UpdateSwitcherSchemaSettingsButton(1)
            } else {
                this.UpdateSwitcherSchemaSettingsButton()
            }
        } finally {
            this.switcher_loading := false
        }
    }

    RefreshSwitcherOptions() {
        local existing_names := Map()
        local item, option_name, row
        local option_items := []
        local visible_items := []
        local was_loading := this.switcher_loading
        if !HasProp(this, "switcher_save_list") || !this.switcher_model {
            return
        }
        this.switcher_loading := true
        try {
            if HasMethod(this.switcher_model, "GetOptionItems") {
                option_items := this.switcher_model.GetOptionItems(this.SelectedSchemaIds())
            }
            for item in option_items {
                if item.custom && this.switcher_removed_options.Has(item.name) {
                    continue
                }
                visible_items.Push(item)
                existing_names[item.name] := true
                if !this.switcher_option_selection.Has(item.name) {
                    this.switcher_option_selection[item.name] := !!item.selected
                }
                if item.custom {
                    this.switcher_custom_options[item.name] := true
                }
            }
            for option_name in this.switcher_custom_options {
                if !existing_names.Has(option_name) {
                    visible_items.Push({
                        name: option_name,
                        source: RabbitI18n.Text("controls.custom"),
                        custom: true,
                        selected: this.switcher_option_selection.Has(option_name)
                            && this.switcher_option_selection[option_name],
                    })
                }
            }

            this.switcher_option_items := Map()
            this.switcher_save_list.Delete()
            for item in visible_items {
                row := this.switcher_save_list.Add(
                    this.switcher_option_selection.Has(item.name)
                        && this.switcher_option_selection[item.name] ? "Check" : "",
                    item.name,
                    item.source
                )
                this.switcher_option_items[row] := item
            }
            this.switcher_save_list.ModifyCol(1, 232)
            this.switcher_save_list.ModifyCol(2, 250)
        } finally {
            this.switcher_loading := was_loading
        }
    }

    OnSwitcherOptionCheck(row, checked) {
        if this.switcher_loading || !this.switcher_option_items.Has(row) {
            return
        }
        this.switcher_option_selection[this.switcher_option_items[row].name] := !!checked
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
            this.ShowMessage(RabbitI18n.Text("controls.option_invalid"), RabbitI18n.Text("about.message_title"), "Ok Icon!")
            return
        }
        for option_row, item in this.switcher_option_items {
            if item.name = name {
                this.ShowMessage(RabbitI18n.Text("controls.option_exists"), RabbitI18n.Text("about.message_title"), "Ok Icon!")
                return
            }
        }
        this.switcher_custom_options[name] := true
        if this.switcher_removed_options.Has(name) {
            this.switcher_removed_options.Delete(name)
        }
        this.switcher_option_selection[name] := true
        this.RefreshSwitcherOptions()
        this.MarkSwitcherDirty()
    }

    DeleteSwitcherOption() {
        local item, row := this.switcher_save_list.GetNext(0)
        if !row || !this.switcher_option_items.Has(row) {
            return
        }
        item := this.switcher_option_items[row]
        if !item.custom {
            this.ShowMessage(RabbitI18n.Text("controls.option_builtin"), RabbitI18n.Text("about.message_title"), "Ok Icon!")
            return
        }
        this.switcher_custom_options.Delete(item.name)
        this.switcher_option_selection.Delete(item.name)
        this.switcher_removed_options[item.name] := true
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
        local enabled := !!this.switcher_fold_options.Value
        this.switcher_abbreviate_options.Enabled := enabled
        this.switcher_prefix.Enabled := enabled
        this.switcher_separator.Enabled := enabled
        this.switcher_suffix.Enabled := enabled
    }

    UpdateSwitcherPreview() {
        local suffix := this.switcher_abbreviate_options.Value ? "_abbr" : ""
        local labels := [
            RabbitI18n.Text("frontend.chinese" . suffix),
            RabbitI18n.Text("frontend.half" . suffix),
            RabbitI18n.Text("frontend.simplified" . suffix)
        ]
        this.switcher_preview.Value := RabbitI18n.Text("messages.summary", Map("summary", this.switcher_prefix.Value
            . labels[1] . this.switcher_separator.Value . labels[2]
            . this.switcher_separator.Value . labels[3] . this.switcher_suffix.Value))
    }

    ShowSwitcherDetails(row) {
        local details, item
        if row < 1 || !this.switcher_items.Has(row) {
            return
        }
        item := this.switcher_items[row]
        details := item.name
        if item.author {
            details .= "`r`n`r`n" . item.author
        }
        if item.description {
            details .= "`r`n`r`n" . item.description
        }
        this.switcher_details.Value := details
    }

    OnSwitcherSchemaSelected(row) {
        this.ShowSwitcherDetails(row)
        this.UpdateSwitcherMoveButtons(row)
        this.UpdateSwitcherSchemaSettingsButton(row)
    }

    UpdateSwitcherSchemaSettingsButton(row := 0) {
        local item
        if !row {
            row := this.switcher_list.GetNext(0)
        }
        if !row || !this.switcher_items.Has(row) {
            this.switcher_schema_settings.Enabled := false
            return
        }
        item := this.switcher_items[row]
        this.switcher_schema_settings.Enabled := RegExMatch(item.id, "^[A-Za-z0-9][A-Za-z0-9_.-]*$")
    }

    OpenSelectedSchemaSettings() {
        local async_deployment, deployment_plan, item, model := 0
        local row := this.switcher_list.GetNext(0)
        if !row || !this.switcher_items.Has(row) || !this.workflow
            || !HasMethod(this.workflow, "CreateSchemaSettingsModel") {
            this.switcher_status.Value := RabbitI18n.Text("controls.scheme_settings_unavailable")
            return false
        }
        item := this.switcher_items[row]
        try {
            model := this.workflow.CreateSchemaSettingsModel(item.id)
            if !model.Load() {
                deployment_plan := RabbitDeploymentPlan.SchemaConfig(item.id)
                async_deployment := HasMethod(this.workflow, "Submit")
                if async_deployment {
                    if this.Deploy(
                        deployment_plan,
                        this.OnSchemaSettingsDeploymentComplete.Bind(this, model, item)
                    ) != 0 {
                        this.switcher_status.Value := RabbitI18n.Text("controls.scheme_settings_read_error")
                        return false
                    }
                    this.switcher_status.Value := RabbitI18n.Text("controls.working")
                    return true
                }
                if this.Deploy(deployment_plan) != 0 || !model.Load() {
                    this.switcher_status.Value := RabbitI18n.Text("controls.scheme_settings_read_error")
                    return false
                }
            }
            return this.ShowSchemaSettingsDialog(model, item)
        } catch as err {
            this.switcher_status.Value := err.Message
            return false
        }
    }

    OnSchemaSettingsDeploymentComplete(model, item, result, resumed) {
        if this.disposed {
            return
        }
        try {
            if result != 0 || !resumed || !model.Load() {
                this.switcher_status.Value := RabbitI18n.Text("controls.scheme_settings_read_error")
                return
            }
            this.ShowSchemaSettingsDialog(model, item)
        } catch as err {
            this.switcher_status.Value := err.Message
        }
    }

    ShowSchemaSettingsDialog(model, item) {
        local dialog := 0, values
        try {
            dialog := RabbitSchemaSettingsDialog(
                this,
                model,
                item.name,
                this.window_theme.dark_mode_reader
            )
            values := dialog.ShowModal()
            dialog := 0
            if !values {
                return true
            }
            if !this.TryBeginParentOperation() {
                return false
            }
            try {
                if !model.Save(values.values, values.reset_fields) {
                    this.switcher_status.Value := RabbitI18n.Text("controls.scheme_settings_save_error")
                    return false
                }
                if this.Deploy(RabbitDeploymentPlan.SchemaConfig(item.id)) != 0 {
                    this.switcher_status.Value := RabbitI18n.Text("controls.redeploy_error")
                    return false
                }
                this.switcher_status.Value := RabbitI18n.Text("controls.scheme_settings_saved", Map("schema", item.name))
                return true
            } finally {
                this.EndParentOperation()
            }
        } catch as err {
            this.switcher_status.Value := err.Message
            return false
        } finally {
            if dialog {
                dialog.Dispose()
            }
        }
    }

    OnSwitcherSchemaCheck(row, checked) {
        if this.switcher_loading {
            return
        }
        this.switcher_list.Modify(row, "Select Focus")
        this.MarkSwitcherDirty()
        this.UpdateSwitcherMoveButtons(row, checked)
    }

    GetCheckedSwitcherRows() {
        local row := 0
        local rows := []
        while (row := this.switcher_list.GetNext(row, "Checked")) {
            rows.Push(row)
        }
        return rows
    }

    UpdateSwitcherMoveButtons(row := 0, checked := -1) {
        local checked_index, checked_row, insert_at := 0, index := 0
        local rows := this.GetCheckedSwitcherRows()
        if !row {
            row := this.switcher_list.GetNext(0)
        }
        if checked = 0 {
            this.switcher_move_up.Enabled := false
            this.switcher_move_down.Enabled := false
            return
        }
        if checked < 0 && this.switcher_list.GetNext(Max(0, row - 1), "Checked") != row {
            this.switcher_move_up.Enabled := false
            this.switcher_move_down.Enabled := false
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
        this.switcher_move_up.Enabled := index > 1
        this.switcher_move_down.Enabled := index > 0 && index < rows.Length
    }

    MoveSwitcherSchema(direction) {
        local checked_index, checked_row, current_item, index := 0
        local row := this.switcher_list.GetNext(0)
        local rows := this.GetCheckedSwitcherRows()
        local target_row
        if !row || (direction != -1 && direction != 1) {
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
        current_item := this.switcher_items[row]
        this.switcher_items[row] := this.switcher_items[target_row]
        this.switcher_items[target_row] := current_item
        this.switcher_list.Modify(row, "", this.switcher_items[row].name)
        this.switcher_list.Modify(target_row, "Select Focus Vis", this.switcher_items[target_row].name)
        this.ShowSwitcherDetails(target_row)
        this.UpdateSwitcherMoveButtons(target_row)
        this.MarkSwitcherDirty()
        return true
    }

    MarkSwitcherDirty() {
        if this.switcher_loading || !this.switcher_model {
            return
        }
        this.switcher_dirty := true
        this.footer_status.Value := RabbitI18n.Text("controls.schemes_dirty")
        this.UpdateApplyButton()
    }

    SelectedSchemaIds() {
        local ids := []
        local row := 0
        while (row := this.switcher_list.GetNext(row, "Checked")) {
            if this.switcher_items.Has(row) {
                ids.Push(this.switcher_items[row].id)
            }
        }
        return ids
    }

    GetSwitcherValues(validate := true) {
        local save_options := []
        local row := 0
        if validate && !Trim(this.switcher_caption.Value) {
            throw ValueError(RabbitI18n.Text("controls.caption_required"))
        }
        while (row := this.switcher_save_list.GetNext(row, "Checked")) {
            if this.switcher_option_items.Has(row) {
                save_options.Push(this.switcher_option_items[row].name)
            }
        }
        return {
            schema_ids: this.SelectedSchemaIds(),
            hotkeys: Trim(this.switcher_hotkeys.Value),
            caption: this.switcher_caption.Value,
            save_options: save_options,
            fold_options: !!this.switcher_fold_options.Value,
            abbreviate_options: !!this.switcher_abbreviate_options.Value,
            option_list_prefix: this.switcher_prefix.Value,
            option_list_suffix: this.switcher_suffix.Value,
            option_list_separator: this.switcher_separator.Value,
            fix_schema_list_order: !!this.switcher_fix_order.Value,
        }
    }

    RunDeploy() {
        if this.IsRimeDepotBusy() {
            this.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if this.installing {
            return this.CompleteInstallation()
        }
        if this.workflow && HasMethod(this.workflow, "Submit") {
            this.operation_status.Value := RabbitI18n.Text("controls.working")
            return this.UpdateWorkspace() = 0
        }
        return this.RunMaintenanceAction(
            (*) => this.UpdateWorkspace(),
            RabbitI18n.Text("controls.deploy_done"),
            RabbitI18n.Text("controls.deploy_error")
        )
    }

    RunSync() {
        if this.IsRimeDepotBusy() {
            this.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        if this.workflow && HasMethod(this.workflow, "SubmitSync") {
            this.operation_status.Value := RabbitI18n.Text("controls.working")
            if !this.workflow.SubmitSync(this.OnSyncComplete.Bind(this)) {
                this.operation_status.Value := RabbitI18n.Text("models.maintenance_busy")
                return false
            }
            return true
        }
        return this.RunMaintenanceAction(
            (*) => this.workflow.SyncUserData(),
            RabbitI18n.Text("controls.sync_done"),
            RabbitI18n.Text("controls.sync_error")
        )
    }

    OnSyncComplete(result, resumed) {
        if this.disposed {
            return
        }
        this.operation_status.Value := result = 0 && resumed
            ? RabbitI18n.Text("controls.sync_done")
            : RabbitI18n.Text("controls.sync_error")
    }

    RunMaintenanceAction(action, success_message, failure_message) {
        local result
        if this.IsRimeDepotBusy() {
            this.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        this.EnsurePageControls(6)
        if !this.workflow {
            return false
        }
        if !this.TryBeginParentOperation() {
            return false
        }
        this.operation_status.Value := RabbitI18n.Text("controls.working")
        try {
            result := action.Call()
            this.operation_status.Value := result = 0 ? success_message : failure_message
            return result = 0
        } catch as err {
            this.operation_status.Value := failure_message . " " . err.Message
            return false
        } finally {
            this.EndParentOperation()
        }
    }

    Show(options := "") {
        local height := this.GetPageWindowHeight()
        this.LayoutSharedControls(height)
        super.Show(Trim(options . Format(
            " w{} h{}",
            RabbitSettingsWindow.WINDOW_WIDTH,
            height
        )))
        this.window_shown := true
        this.ClampWindowToWorkArea()
        if this.initial_page_load_pending {
            SetTimer(this.initial_page_load_callback, -1)
        } else if this.selected_page = 1 {
            this.appearance_page.RenderPreview()
        }
    }

    UpdateWorkspace(completion_callback := 0) {
        return this.Deploy(RabbitDeploymentPlan.FullRedeploy(), completion_callback)
    }

    Deploy(plan, completion_callback := 0) {
        if this.IsRimeDepotBusy() {
            this.footer_status.Value := RabbitI18n.Text("depot.busy")
            return 1
        }
        if plan.IsEmpty() {
            if completion_callback {
                this.QueueDeploymentCompletion(completion_callback, 0, true)
            }
            return 0
        }
        this.pending_plan.Merge(plan)
        this.activation_pending := true
        this.deployment_pending := false
        local result
        if HasMethod(this.workflow, "Submit") {
            if this.deploying {
                return 1
            }
            this.deploying := true
            if !this.workflow.Submit(
                RabbitDeploymentPlan.Parse(this.pending_plan.Serialize()),
                completion_callback
                    ? this.OnDeploymentCompleteWithCallback.Bind(this, completion_callback)
                    : this.OnDeploymentComplete.Bind(this)
            ) {
                this.deploying := false
                this.UpdateApplyButton()
                return 1
            }
            this.deployment_pending := true
            this.UpdateApplyButton()
            return 0
        }
        result := HasMethod(this.workflow, "Deploy")
            ? this.workflow.Deploy(plan, true)
            : this.workflow.UpdateWorkspace(true)
        this.OnDeploymentComplete(result, true)
        if completion_callback {
            this.QueueDeploymentCompletion(completion_callback, result, true)
        }
        return result
    }

    OnDeploymentCompleteWithCallback(completion_callback, result, resumed := true) {
        this.OnDeploymentComplete(result, resumed)
        this.QueueDeploymentCompletion(completion_callback, result, resumed)
    }

    QueueDeploymentCompletion(completion_callback, result, resumed) {
        SetTimer(this.RunDeploymentCompletion.Bind(this, completion_callback, result, resumed), -1)
    }

    RunDeploymentCompletion(completion_callback, result, resumed) {
        if this.disposed {
            return
        }
        try {
            completion_callback.Call(result, resumed)
        } catch as err {
            this.footer_status.Opt("cRed")
            this.footer_status.Value := RabbitI18n.Text("messages.save_error", Map("reason", err.Message))
        }
    }

    OnInstallationDeploymentComplete(result, resumed) {
        this.FinishInstallationDeployment(result, resumed)
    }

    FinishInstallationDeployment(result, resumed) {
        local reloaded
        if this.disposed {
            return false
        }
        if !resumed {
            this.UpdateApplyButton()
            return false
        }
        if result != 0 {
            this.EnsureSwitcherSettings()
            this.footer_status.Value := RabbitI18n.Text("controls.install_error")
            this.UpdateApplyButton()
            return false
        }
        this.installing := false
        this.navigation.Enabled := true
        reloaded := this.EnsureSwitcherSettings()
        this.switcher_dirty := false
        if reloaded {
            this.switcher_status.Value := RabbitI18n.Text("controls.schemes_saved")
            this.footer_status.Value := RabbitI18n.Text("controls.install_done")
        } else {
            this.footer_status.Value := RabbitI18n.Text("controls.install_reload_error")
        }
        this.UpdateApplyButton()
        return true
    }

    OnDeploymentComplete(result, resumed := true) {
        if this.disposed {
            return
        }
        this.deploying := false
        this.deployment_pending := result = 0 && resumed
        if result = 0 && resumed {
            this.activation_pending := false
            this.pending_plan := RabbitDeploymentPlan()
            if IsObject(this.rime_depot_window)
                && (!HasProp(this.rime_depot_window, "disposed") || !this.rime_depot_window.disposed) {
                ; Parent settings operations hold the child host lock until
                ; EndParentOperation, when the accepted snapshot is ready.
                if this.parent_operation_busy {
                    this.rime_depot_sync_pending := true
                } else {
                    this.SyncRimeDepotWindowSettings()
                }
            }
            if this.language_reload_callback && this.nonblocking_language_reload {
                SetTimer(this.language_reload_timer, -50)
            }
            if HasProp(this, "operation_status") {
                this.operation_status.Value := RabbitI18n.Text("controls.deploy_done")
            }
        } else {
            this.activation_pending := true
            this.footer_status.Opt("cRed")
            this.footer_status.Value := resumed
                ? RabbitI18n.Text("controls.redeploy_error")
                : RabbitI18n.Text("frontend.session_error")
            if HasProp(this, "operation_status") {
                this.operation_status.Value := RabbitI18n.Text("controls.deploy_error")
            }
        }
        this.UpdateApplyButton()
    }

    RunLanguageReload() {
        if this.disposed || !this.deployment_pending || this.activation_pending
            || this.HasUnsavedSettings()
            || !this.language_reload_callback {
            return
        }
        this.deployment_pending := false
        this.language_reload_callback.Call(this)
    }

    BeginMaintenance(operation) {
        if this.disposed {
            return
        }
        this.footer_status.Opt("cGray")
        this.footer_status.Value := RabbitI18n.Text("frontend.maintenance")
    }

    PrepareForMaintenance() {
        if this.disposed || this.maintenance_active {
            return true
        }
        if this.IsRimeDepotBusy() || !this.DisposeRimeDepotWindow() {
            this.footer_status.Value := RabbitI18n.Text("depot.busy")
            return false
        }
        this.maintenance_active := true
        this.parent_operation_busy := true
        this.Opt("+Disabled")
        try {
            this.maintenance_draft := {
                appearance_dirty: this.appearance_page.dirty,
                switcher_dirty: this.switcher_dirty,
                behavior_dirty: this.behavior_page.dirty,
                application_dirty: this.application_page.dirty,
                rime_depot_dirty: this.rime_depot_dirty
            }
            this.appearance_page.DetachModel()
            if this.switcher_model {
                this.switcher_model.Dispose()
                this.switcher_model := 0
            }
            this.behavior_page.DetachModel()
            this.application_page.DetachModel()
            this.dictionary_page.DetachModel()
            this.appearance_preview_labels_loaded := false
            return true
        } catch as err {
            this.maintenance_active := false
            this.parent_operation_busy := false
            this.Opt("-Disabled")
            this.footer_status.Value := err.Message
            return false
        }
    }

    ResumeAfterMaintenance(workflow, result) {
        if this.disposed {
            return
        }
        this.workflow := workflow
        this.maintenance_active := false
        this.parent_operation_busy := false
        this.Opt("-Disabled")
        local draft := this.maintenance_draft
        this.maintenance_draft := 0
        try {
            this.appearance_page.Resume(workflow, draft && draft.appearance_dirty)
            if draft && draft.switcher_dirty {
                this.switcher_model := workflow.CreateSwitcherSettingsModel()
            }
            if draft && draft.behavior_dirty {
                this.behavior_page.Resume()
            }
            if draft && draft.application_dirty {
                this.application_page.Resume()
            }
            local current_dirty := draft && (
                (this.selected_page = 1 && draft.appearance_dirty)
                || (this.selected_page = 2 && draft.switcher_dirty)
                || (this.selected_page = 3 && draft.behavior_dirty)
                || (this.selected_page = 4 && draft.application_dirty)
                || (this.selected_page = 2 && draft.rime_depot_dirty)
            )
            if !current_dirty {
                this.LoadPageSettings(this.selected_page)
            }
        } catch as err {
            this.footer_status.Opt("cRed")
            this.footer_status.Value := err.Message
            this.UpdateApplyButton()
            return
        }
        this.footer_status.Opt(result = 0 ? "cGray" : "cRed")
        this.footer_status.Value := result = 0
            ? RabbitI18n.Text("frontend.maintenance_done")
            : RabbitI18n.Text("controls.redeploy_error")
        this.UpdateApplyButton()
    }

    RuntimeResumeFailed(err) {
        if this.disposed {
            return
        }
        this.maintenance_active := true
        this.parent_operation_busy := true
        this.Opt("+Disabled")
        this.footer_status.Opt("cRed")
        this.footer_status.Value := RabbitI18n.Text("messages.save_error", Map("reason", err.Message))
    }

    WaitClose() {
        local hwnd := this.Hwnd
        if !this.language_reload_callback {
            WinWaitClose("ahk_id " . hwnd)
            return
        }
        ; This waiting thread resumes only after the GUI event callback has returned,
        ; so saving, dirty-state cleanup and finally blocks finish before reconstruction.
        while !WinWaitClose("ahk_id " . hwnd, , 0.1) {
            if this.deployment_pending && !this.HasUnsavedSettings() {
                this.deployment_pending := false
                this.language_reload_callback.Call(this)
            }
        }
    }

    CaptureLanguageReloadState() {
        local x, y, tab := 0
        WinGetPos(&x, &y, , , "ahk_id " . this.Hwnd)
        switch this.selected_page {
            case 1: tab := this.appearance_page.SelectedTab()
            case 2: tab := this.switcher_tabs.Value
            case 3: tab := this.behavior_page.SelectedTab()
        }
        return {page_id: RabbitSettingsWindow.pages[this.selected_page].id,
            installing: this.installing, x: x, y: y, tab: tab}
    }

    RestoreLanguageReloadState(state) {
        if !state.tab {
            return
        }
        switch this.selected_page {
            case 1:
                this.appearance_page.SelectTab(state.tab)
            case 2:
                this.switcher_tabs.Choose(state.tab)
                this.OnSwitcherTabChanged()
            case 3:
                this.behavior_page.SelectTab(state.tab)
        }
    }

    OnClose(*) {
        local decision
        if this.disposed {
            return true
        }
        if this.installing {
            decision := this.PromptInstallationClose()
            if decision = "Yes" {
                if !this.DeployInstallationWithoutSaving() {
                    return true
                }
                this.Dispose()
            }
            return true
        }
        if this.HasUnsavedSettings() {
            decision := this.PromptUnsavedSettings()
            if decision = "Cancel" {
                return true
            }
            if decision = "Yes" && !this.ApplyAllPendingSettings() {
                return true
            }
        }
        this.Dispose()
        return true
    }

    DeployInstallationWithoutSaving() {
        local deploy_result
        if !this.TryBeginParentOperation() {
            return false
        }
        this.footer_status.Value := RabbitI18n.Text("controls.install_without_save")
        try {
            deploy_result := this.UpdateWorkspace()
            if deploy_result != 0 {
                this.footer_status.Value := RabbitI18n.Text("controls.install_error")
                return false
            }
            return true
        } catch as err {
            this.footer_status.Value := RabbitI18n.Text("messages.install_error", Map("reason", err.Message))
            return false
        } finally {
            this.EndParentOperation()
        }
    }

    Dispose() {
        if this.disposed {
            return
        }
        this.disposed := true
        SetTimer(this.initial_page_load_callback, 0)
        SetTimer(this.language_reload_timer, 0)
        if this.rime_depot_window {
            try this.rime_depot_window.Dispose()
            this.rime_depot_window := 0
        }
        try {
            if this.window_theme {
                this.window_theme.Dispose()
                this.window_theme := 0
            }
        } finally {
            try {
                if this.appearance_page {
                    this.appearance_page.Dispose()
                    this.appearance_page := 0
                }
            } finally {
                try {
                    this.DisposeSwitcherSettings()
                } finally {
                    try {
                        this.behavior_page.Dispose()
                    } finally {
                        try {
                            this.application_page.Dispose()
                        } finally {
                            try {
                                this.dictionary_page.Dispose()
                            } finally {
                                try this.Destroy()
                                finally {
                                    if this.closed_callback {
                                        this.closed_callback.Call(this)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
