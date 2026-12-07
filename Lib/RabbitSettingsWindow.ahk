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
#Include RabbitSwitcherSettingsPage.ahk
#Include RabbitBehaviorSettingsPage.ahk
#Include RabbitCommon.ahk
#Include RabbitDeploymentPlan.ahk
#Include RabbitI18n.ahk
#Include RabbitApplicationSettingsPage.ahk
#Include RabbitDictionarySettingsPage.ahk
#Include RabbitRimeDepotSettingsTab.ahk
#Include RabbitRimeDepotWindow.ahk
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
        this.rime_depot_window := 0
        this.depot_tab := RabbitRimeDepotSettingsTab(this)
        this.switcher_page := RabbitSwitcherSettingsPage(this, this.depot_tab)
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
                this.switcher_page.CreateControls()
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
                this.switcher_page.RegisterTheme(this.window_theme)
            case 3:
                this.behavior_page.RegisterTheme(this.window_theme)
            case 4:
                this.application_page.RegisterTheme(this.window_theme)
            case 7:
                this.about_page.RegisterTheme(this.window_theme)
        }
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
        if index = 2 {
            this.EnsurePageControls(2)
        }
        if this.page_controls_created.Has(2) {
            this.switcher_page.SetVisible(index = 2)
        }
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
            this.switcher_page.EnsureSettings()
            if this.switcher_page.SelectedTab() = 3 {
                this.depot_tab.EnsureSettings()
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
            return RabbitSwitcherSettingsPage.HEIGHT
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
        return this.appearance_page.dirty || this.switcher_page.dirty || this.behavior_page.dirty ||
            this.application_page.dirty || this.depot_tab.dirty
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

        if this.switcher_page.dirty {
            try {
                switcher_values := this.switcher_page.PrepareSave(deployment_plan)
            } catch as err {
                this.SelectPage(2)
                this.switcher_page.status.Value := err.Message
                return false
            }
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
        if this.depot_tab.dirty {
            if !this.depot_tab.EnsureSettings() {
                return false
            }
            try {
                rime_depot_values := this.depot_tab.GetValues()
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
            if this.switcher_page.dirty {
                if !this.switcher_page.Save(switcher_values) {
                    this.SelectPage(2)
                    this.switcher_page.status.Value := RabbitI18n.Text("controls.schemes_save_error")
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
            if this.depot_tab.dirty && !this.depot_tab.Save(rime_depot_values) {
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
            if this.switcher_page.dirty {
                this.switcher_page.AcceptSave()
            }
            local reload_behavior := this.behavior_page.AcceptSave()
            local reload_applications := this.application_page.dirty
            if this.application_page.dirty {
                this.application_page.AcceptSave()
            }
            if this.depot_tab.dirty {
                this.AcceptDepotDraft(rime_depot_values)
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
        if !this.installing || !this.switcher_page.EnsureSettings() {
            return false
        }
        try {
            values := this.switcher_page.PrepareSave()
        } catch as err {
            this.switcher_page.status.Value := err.Message
            return false
        }

        if !this.TryBeginParentOperation() {
            return false
        }
        this.footer_status.Value := RabbitI18n.Text("controls.install_saving")
        try {
            if !this.switcher_page.Save(values, true) {
                this.switcher_page.status.Value := RabbitI18n.Text("controls.schemes_save_error")
                return false
            }
            this.switcher_page.ResetAfterInstall()
            async_deployment := HasMethod(this.workflow, "Submit")
            deploy_result := this.UpdateWorkspace(
                async_deployment ? this.OnInstallationDeploymentComplete.Bind(this) : 0
            )
            if deploy_result != 0 {
                this.switcher_page.EnsureSettings()
                this.footer_status.Value := RabbitI18n.Text("controls.install_error")
                return false
            }
            return async_deployment ? true : this.FinishInstallationDeployment(0, true)
        } catch as err {
            this.switcher_page.EnsureSettings()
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

    ShowRimeDepotSettingsError(message) {
        this.SelectPage(2)
        if this.switcher_page.SelectedTab() != 3 {
            this.switcher_page.SelectTab(3)
        }
        this.SetRimeDepotStatus(message, true)
        return false
    }

    RefreshSwitcherAfterRimeDepotInstall() {
        if this.disposed {
            return false
        }
        this.EnsurePageControls(2)
        return this.switcher_page.RefreshInstalledSchemas()
    }

    GetRimeDepotSettings() {
        return this.depot_tab.Snapshot()
    }

    AcceptDepotDraft(values) {
        this.depot_tab.AcceptSave(values)
        this.rime_depot_sync_pending := true
        this.SetRimeDepotStatus(RabbitI18n.Text("depot.settings_saved"))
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
                if child.SetSettings(this.depot_tab.Snapshot()) {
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
        local async_deployment, values := 0, deploy_result
        local sync_succeeded := true
        if this.disposed || this.parent_operation_busy || this.IsRimeDepotBusy() {
            if !this.disposed {
                this.SetRimeDepotStatus(RabbitI18n.Text("depot.busy"), true)
            }
            return false
        }
        if !this.depot_tab.EnsureSettings() {
            return false
        }
        if !this.depot_tab.dirty {
            return this.StartRimeDepot()
        }
        try {
            values := this.depot_tab.GetValues()
        } catch as err {
            return this.ShowRimeDepotSettingsError(err.Message)
        }
        if !this.TryBeginParentOperation() {
            return false
        }
        this.footer_status.Value := RabbitI18n.Text("controls.saving")
        try {
            if !this.depot_tab.Save(values) {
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
            this.AcceptDepotDraft(values)
            this.footer_status.Opt("cGray")
            this.footer_status.Value := this.HasUnsavedSettings()
                ? RabbitI18n.Text("controls.save_hint")
                : RabbitI18n.Text("controls.all_saved")
        } catch as err {
            this.footer_status.Value := RabbitI18n.Text(
                "messages.save_error",
                Map("reason", err.Message)
            )
            return false
        } finally {
            sync_succeeded := this.EndParentOperation()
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
        if !this.depot_tab.EnsureSettings() {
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
        if HasProp(this.depot_tab, "status") && this.depot_tab.status {
            this.depot_tab.status.Value := value
            this.depot_tab.status.Opt(error ? "cRed" : "cGray")
            return true
        }
        if HasProp(this.switcher_page, "status") && this.switcher_page.status {
            this.switcher_page.status.Value := value
            this.switcher_page.status.Opt(error ? "cRed" : "cGray")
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
        if HasProp(this.depot_tab, "status") && this.depot_tab.status.Value != "" {
            message := this.depot_tab.status.Value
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
        this.depot_tab.UpdateGitPathState()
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
        this.depot_tab.UpdateGitPathState()
        this.UpdateApplyButton()
        return sync_succeeded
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
            this.switcher_page.EnsureSettings()
            this.footer_status.Value := RabbitI18n.Text("controls.install_error")
            this.UpdateApplyButton()
            return false
        }
        this.installing := false
        this.navigation.Enabled := true
        reloaded := this.switcher_page.EnsureSettings()
        this.switcher_page.dirty := false
        if reloaded {
            this.switcher_page.status.Value := RabbitI18n.Text("controls.schemes_saved")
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
                switcher_dirty: this.switcher_page.dirty,
                behavior_dirty: this.behavior_page.dirty,
                application_dirty: this.application_page.dirty,
                rime_depot_dirty: this.depot_tab.dirty
            }
            this.appearance_page.DetachModel()
            this.switcher_page.DetachModel()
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
                this.switcher_page.Resume()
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
            case 2: tab := this.switcher_page.SelectedTab()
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
                this.switcher_page.SelectTab(state.tab)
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
                    this.switcher_page.Dispose()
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
                                this.depot_tab := 0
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
