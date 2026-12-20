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

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitConfigToolTip.ahk
#Include ..\..\Lib\RabbitConfigValue.ahk
#Include ..\..\Lib\RabbitHotkeyListDialog.ahk
#Include ..\..\Lib\RabbitListReorder.ahk
#Include ..\..\Lib\RabbitPunctuatorMapDialog.ahk
#Include ..\..\Lib\RabbitRimeHotkey.ahk
#Include ..\..\Lib\RabbitSettingsWindow.ahk

RunTest("settings window navigation", TestSettingsWindowNavigation.Bind())
RunTest("settings window uses page-specific heights", TestSettingsWindowUsesPageSpecificHeights.Bind())
RunTest("appearance color layout grows with the page", TestAppearanceColorLayoutGrowsWithPage.Bind())
RunTest("settings window creates inactive pages on first use", TestSettingsWindowCreatesPagesLazily.Bind())
RunTest("settings window rejects invalid page", TestSettingsWindowRejectsInvalidPage.Bind())
RunTest("settings window exposes open source licenses", TestSettingsWindowExposesOpenSourceLicenses.Bind())
RunTest("settings window maintenance actions", TestSettingsWindowMaintenanceActions.Bind())
RunTest("settings window saves appearance settings", TestSettingsWindowSavesAppearanceSettings.Bind())
RunTest("settings window exposes appearance controls", TestSettingsWindowExposesAppearanceControls.Bind())
RunTest("settings window loads font choices on first drop-down", TestSettingsWindowLoadsFontChoicesLazily.Bind())
RunTest("settings window opens one advanced font editor", TestSettingsWindowOpensAdvancedFontEditor.Bind())
RunTest("settings window browses color schemes without changing selection", TestSettingsWindowBrowsesColorSchemes.Bind())
RunTest("settings window previews the browsed color scheme", TestSettingsWindowPreviewsBrowsedColorScheme.Bind())
RunTest("settings window stages custom color schemes", TestSettingsWindowStagesCustomColorSchemes.Bind())
RunTest("color scheme dialog previews pending typesetting", TestColorSchemeDialogPreviewsPendingTypesetting.Bind())
RunTest("settings window restores dark scheme following", TestSettingsWindowRestoresDarkSchemeFollowing.Bind())
RunTest("settings window contains appearance preview failures", TestSettingsWindowContainsPreviewFailures.Bind())
RunTest("settings window defers its initial appearance preview", TestSettingsWindowDefersInitialPreview.Bind())
RunTest("maintenance refreshes labels under a style draft", TestSettingsPreviewRebind.Bind())
RunTest("settings window previews pending candidate labels", TestSettingsWindowPreviewsPendingLabels.Bind())
RunTest("settings window saves switcher settings", TestSettingsWindowSavesSwitcherSettings.Bind())
RunTest("switcher shortcut chips and management drafts", TestSettingsSwitcherHotkeys)
RunTest("list drops move selected items across multiple rows", TestSettingsListDrops)
RunTest("settings window exposes settings for highlighted schema", TestSettingsWindowExposesSchemaSettings.Bind())
RunTest("settings window reorders selected schemas", TestSettingsWindowReordersSelectedSchemas.Bind())
RunTest("dark switcher uses themed option headers", TestDarkSwitcherUsesThemedOptionHeaders.Bind())
RunTest("settings window saves behavior settings", TestSettingsWindowSavesBehaviorSettings.Bind())
RunTest("settings window exposes default behavior controls", TestSettingsWindowDefaultBehaviorControls.Bind())
RunTest("hotkey recorder edits only the behavior draft", TestSettingsHotkeyRecorder)
RunTest("settings window exposes menu controls", TestSettingsWindowMenuControls.Bind())
RunTest("settings window exposes punctuation map controls", TestSettingsWindowPunctuatorControls.Bind())
RunTest("settings window exposes recognizer pattern controls", TestSettingsWindowRecognizerControls.Bind())
RunTest("key binding dialog preserves unknown fields", TestKeyBindingDialogPreservesUnknownFields.Bind())
RunTest("key binding dialog supports librime actions and conditions", TestKeyBindingDialogSupportsLibrimeValues.Bind())
RunTest("settings window saves application settings", TestSettingsWindowSavesApplicationSettings.Bind())
RunTest("application overrides can be staged independently", TestApplicationOverrideEditor.Bind())
RunTest("dark application columns use aligned surface headers", TestDarkApplicationHeaders.Bind())
RunTest("settings disposal releases all pages on error", TestSettingsDisposalFailure.Bind())
RunTest("application draft survives a failed model rebind", TestApplicationDraftRebind.Bind())
RunTest("failed dictionary population is retried", TestDictionaryModelRetry.Bind())
RunTest("settings window embeds dictionary management", TestSettingsWindowEmbedsDictionaryManagement.Bind())
RunTest("unavailable application model prevents earlier writes", TestSettingsModelPreflight.Bind())
RunTest("settings validate all pages before writing", TestSettingsPreflight.Bind())
RunTest("behavior resets reload after synchronous deployment", TestSettingsResetReload.Bind())
RunTest("settings window uses a global apply action", TestSettingsWindowUsesGlobalApplyAction.Bind())
RunTest("settings window preserves canceled close", TestSettingsWindowPreservesCanceledClose.Bind())
RunTest("settings window saves all settings on close", TestSettingsWindowSavesAllSettingsOnClose.Bind())
RunTest("settings window completes first install in place", TestSettingsWindowCompletesFirstInstallInPlace.Bind())
RunTest(
    "settings window deploys first install without saving on confirmed close",
    TestSettingsWindowDeploysFirstInstallWithoutSaving.Bind()
)
RunTest("settings window keeps failed first install locked", TestSettingsWindowKeepsFailedFirstInstallLocked.Bind())

TestSettingsWindowNavigation() {
    local window := RabbitSettingsWindow()
    try {
        AssertEqual(1, RabbitSettingsWindow.PageIndex(), "The default page ID did not resolve to the first page.")
        AssertEqual(2, RabbitSettingsWindow.PageIndex("input-schemes"), "A stable page ID resolved incorrectly.")
        AssertEqual(0, RabbitSettingsWindow.PageIndex("missing"), "An unknown page ID resolved to a page.")
        AssertEqual(1, window.selected_page, "The settings window did not select its first page.")
        AssertEqual("外观", window.page_title.Value, "The settings window showed the wrong first page.")
        AssertTrue(window.SelectPage(4), "The settings window rejected a valid page.")
        AssertEqual(4, window.selected_page, "The settings window did not update its selected page.")
        AssertEqual("应用适配", window.page_title.Value, "The settings window showed the wrong selected page.")
        AssertTrue(window.SelectPage(7), "The settings window rejected the about page.")
        AssertTrue(window.about_page.about_group.Visible, "The settings window did not show the about page.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowUsesPageSpecificHeights() {
    local apply_y, divider_height, footer_y, navigation_height, navigation_y, tabs_height
    local window := RabbitSettingsWindow()
    try {
        AssertEqual(580, window.GetPageWindowHeight(), "The appearance page used the wrong window height.")
        window.apply_button.GetPos(, &apply_y)
        window.navigation.GetPos(, &navigation_y, , &navigation_height)
        window.sidebar_divider.GetPos(, , , &divider_height)
        window.footer_status.GetPos(, &footer_y)
        AssertEqual(410, navigation_height, "The tall layout used the wrong navigation height.")
        AssertEqual(16, apply_y - navigation_y - navigation_height, "The tall navigation used the wrong bottom gap.")
        AssertEqual(514, apply_y, "The tall layout misplaced the global apply button.")
        AssertEqual(518, divider_height, "The tall layout used the wrong sidebar divider height.")
        AssertEqual(532, footer_y, "The tall layout misplaced the footer status.")

        window.SelectPage(2)
        AssertEqual(700, window.GetPageWindowHeight(), "The switcher page used the wrong window height.")
        AssertTrue(window.switcher_page.tabs.Visible, "The switcher page did not show its tabs.")
        AssertEqual(1, window.switcher_page.tabs.Value, "The switcher page did not select the schema tab.")
        window.switcher_page.tabs.GetPos(, , , &tabs_height)
        AssertEqual(450, tabs_height, "The behavior layout changed the switcher tab height.")

        window.SelectPage(4)
        AssertEqual(640, window.GetPageWindowHeight(), "The application editor used the wrong window height.")
        window.SelectPage(5)
        AssertEqual(500, window.GetPageWindowHeight(), "A compact page used the wrong window height.")
        window.apply_button.GetPos(, &apply_y)
        window.navigation.GetPos(, &navigation_y, , &navigation_height)
        window.sidebar_divider.GetPos(, , , &divider_height)
        window.footer_status.GetPos(, &footer_y)
        AssertEqual(330, navigation_height, "The compact layout used the wrong navigation height.")
        AssertEqual(
            16,
            apply_y - navigation_y - navigation_height,
            "The compact navigation used the wrong bottom gap."
        )
        AssertEqual(434, apply_y, "The compact layout misplaced the global apply button.")
        AssertEqual(438, divider_height, "The compact layout used the wrong sidebar divider height.")
        AssertEqual(452, footer_y, "The compact layout misplaced the footer status.")

        window.SelectPage(3)
        AssertEqual(666, window.GetPageWindowHeight(), "The behavior page used the wrong window height.")
        AssertTrue(window.behavior_page.tabs.Visible, "The behavior page did not show its tabs.")
        AssertEqual(1, window.behavior_page.tabs.Value, "The behavior page did not select the general tab.")
        window.behavior_page.tabs.GetPos(, , , &tabs_height)
        AssertEqual(456, tabs_height, "The behavior tab did not use its compact height.")

        window.SelectPage(1)
        AssertEqual(580, window.GetPageWindowHeight(), "Returning to appearance did not restore its height.")
    } finally {
        window.Dispose()
    }
}

TestAppearanceColorLayoutGrowsWithPage() {
    local compact := RabbitAppearanceSettingsPage.CalculateLayout(false, 660)
    local expanded := RabbitAppearanceSettingsPage.CalculateLayout(false, 724)
    local dark := RabbitAppearanceSettingsPage.CalculateLayout(true, 724)
    AssertEqual(64, expanded.tabs_height - compact.tabs_height,
        "The appearance tabs did not grow with the page.")
    AssertEqual(64, expanded.color_list_height - compact.color_list_height,
        "The color list did not absorb the additional page height.")
    AssertEqual(12, expanded.color_actions_y - expanded.color_list_y - expanded.color_list_height,
        "The color list did not preserve its gap above the action row.")
    AssertEqual(42, expanded.color_details_y - expanded.color_actions_y,
        "The color details did not remain below the action row.")
    AssertEqual(24, expanded.color_list_height - dark.color_list_height,
        "The dark list header offset changed the color list bottom edge.")
}

TestSettingsWindowCreatesPagesLazily() {
    local window := RabbitSettingsWindow()
    try {
        AssertEqual(1, window.page_controls_created.Count,
            "The settings window eagerly created inactive pages.")
        AssertTrue(!HasProp(window.switcher_page, "tabs"),
            "The settings window created switcher controls before first use.")
        AssertTrue(!HasProp(window.behavior_page, "tabs"),
            "The settings window created behavior controls before first use.")
        AssertTrue(window.SelectPage(7), "The settings window rejected its lazy about page.")
        AssertTrue(HasProp(window, "about_page"),
            "Opening the about page did not create its controls.")
        AssertEqual(2, window.page_controls_created.Count,
            "Opening one page created unrelated page controls.")
        AssertTrue(!HasProp(window.behavior_page, "tabs"),
            "Opening the about page also created behavior controls.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowRejectsInvalidPage() {
    local window := RabbitSettingsWindow()
    try {
        AssertTrue(!window.SelectPage(0), "The settings window accepted an invalid page.")
        AssertEqual(1, window.selected_page, "An invalid page changed the settings selection.")
    } finally {
        window.Dispose()
        window.Dispose()
    }
    AssertTrue(!window.switcher_page.depot_tab && !window.switcher_page.owner,
        "Closing the switcher retained the settings window through its downloader tab.")
}

TestSettingsWindowMaintenanceActions() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsWorkflowProbe(calls))
    try {
        AssertTrue(window.RunDeploy(), "The settings window reported a deployment failure.")
        AssertTrue(window.RunSync(), "The settings window reported a synchronization failure.")
        AssertEqual(
            "deploy,sync",
            JoinSettingsWorkflowCalls(calls),
            "The settings window invoked the wrong maintenance actions."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowSavesAppearanceSettings() {
    local calls := []
    local workflow := RabbitSettingsAppearanceWorkflowProbe(calls)
    local window := RabbitSettingsWindow(workflow)
    try {
        AssertEqual(2, window.appearance_page.presets.Length, "The appearance page showed the wrong preset count.")
        AssertEqual(1, window.appearance_page.list.GetNext(0), "The appearance page did not select the active preset.")
        window.appearance_page.list.Modify(2, "Select Focus")
        window.appearance_page.OnSelectionChange()
        window.appearance_page.UseSelectedColorScheme()
        AssertTrue(window.ApplyAllPendingSettings(), "The appearance page failed to save valid settings.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_style,select:theme_b,save_style,deploy,dispose_style",
        JoinSettingsWorkflowCalls(calls),
        "The appearance page did not save, deploy, and dispose in order."
    )
}

TestSettingsWindowExposesAppearanceControls() {
    local calls := []
    local color_actions_y, color_details_y, color_list_height, color_list_width, color_list_y
    local color_layout
    local font_edit_hwnd, font_group_width, height_label_width, layout_group_width, opacity_label_width, tabs_width
    local window := RabbitSettingsWindow(RabbitSettingsAppearanceWorkflowProbe(calls))
    try {
        color_layout := RabbitAppearanceSettingsPage.CalculateLayout(window.initial_dark_mode)
        AssertEqual(1, window.appearance_page.tabs.Value, "The appearance page did not start on the color tab.")
        AssertTrue(!window.appearance_page.style_controls.Count,
            "The appearance page eagerly created its inactive typesetting controls.")
        AssertTrue(!HasProp(window.appearance_page, "font"),
            "The inactive typesetting tab exposed controls before first use.")
        AssertTrue(
            !HasProp(window.appearance_page, "preview_img"),
            "The appearance page retained its embedded bitmap preview."
        )
        window.appearance_page.tabs.GetPos(, , &tabs_width)
        window.appearance_page.list.GetPos(, &color_list_y, &color_list_width, &color_list_height)
        window.appearance_page.add.GetPos(, &color_actions_y)
        window.appearance_page.details.GetPos(, &color_details_y)
        AssertEqual(570, tabs_width, "The appearance tabs did not fill the main content width.")
        AssertTrue(color_list_width >= 500, "The color scheme list did not use the available width.")
        AssertEqual(color_layout.color_list_height, color_list_height,
            "The color scheme list did not absorb the taller page.")
        AssertEqual(12, color_actions_y - color_list_y - color_list_height,
            "The color scheme list did not stop before the action row.")
        AssertEqual(42, color_details_y - color_actions_y,
            "The color scheme details did not follow the action row.")
        window.appearance_page.tabs.Choose(2)
        window.appearance_page.OnTabChanged()
        AssertTrue(window.appearance_page.style_controls.Count,
            "The typesetting controls were not created when their tab was opened.")
        AssertTrue(window.appearance_page.font.Visible, "The typography tab did not show font controls.")
        AssertEqual("rabbit · style/font_face", RabbitConfigToolTip.GetText(window.appearance_page.font),
            "The candidate-font control did not expose its configuration path.")
        font_edit_hwnd := DllCall("User32\GetWindow", "Ptr", window.appearance_page.font.Hwnd, "UInt", 5, "Ptr")
        AssertTrue(font_edit_hwnd, "The candidate-font combo box did not expose its editable child control.")
        AssertEqual("rabbit · style/font_face", RabbitConfigToolTip.GetTextByHwnd(window.Hwnd, font_edit_hwnd),
            "The candidate-font edit control did not expose its configuration path.")
        AssertTrue(!window.appearance_page.list.Visible, "The typography tab left color controls visible.")
        AssertEqual(0, GetComboBoxItemCount(window.appearance_page.font),
            "The typography tab eagerly populated the candidate font list.")
        AssertEqual(0, GetComboBoxItemCount(window.appearance_page.preedit_font),
            "The typography tab eagerly populated the preedit font list.")
        AssertEqual(0, GetComboBoxItemCount(window.appearance_page.label_font),
            "The typography tab eagerly populated the label font list.")
        AssertEqual(0, GetComboBoxItemCount(window.appearance_page.comment_font),
            "The typography tab eagerly populated the comment font list.")
        window.appearance_page.tabs.GetPos(, , &font_group_width)
        window.appearance_page.tabs.GetPos(, , &layout_group_width)
        AssertTrue(font_group_width >= 530, "The font group did not fill the appearance tab.")
        AssertTrue(layout_group_width >= 530, "The layout group did not fill the appearance tab.")
        AssertTrue(!HasProp(window.appearance_page, "layout_type") && !HasProp(window.appearance_page, "preedit_type"),
            "Opening fonts created layout or preedit controls.")
        window.appearance_page.SelectTab(4)
        window.appearance_page.floating_opacity_label.GetPos(, , &opacity_label_width)
        window.appearance_page.floating_height_label.GetPos(, , &height_label_width)
        AssertTrue(opacity_label_width >= 72, "The floating opacity label remained too narrow.")
        AssertTrue(height_label_width >= 72, "The floating height label remained too narrow.")
        window.appearance_page.tabs.Choose(3)
        window.appearance_page.OnTabChanged()
        window.appearance_page.shadow_radius.Value := 8
        window.appearance_page.shadow_offset_x.Value := -4
        window.appearance_page.shadow_offset_y.Value := 3
        local shadow_values := window.appearance_page.GetValues()
        AssertEqual(8, shadow_values["shadow_radius"], "The radius control was not read.")
        AssertEqual(-4, shadow_values["shadow_offset_x"], "The offset control rejected negative values.")
        local shadow_y, shadow_h, group_y, group_h
        window.appearance_page.shadow_radius.GetPos(, &shadow_y, , &shadow_h)
        window.appearance_page.tabs.GetPos(, &group_y, , &group_h)
        AssertTrue(shadow_y + shadow_h <= group_y + group_h, "Shadow controls overflowed the layout group.")

        AssertEqual(
            "候选及高亮圆角：",
            window.appearance_page.round_corner_label.Text,
            "The candidate and highlight corner label is inaccurate."
        )
        AssertEqual("窗口水平边距：", window.appearance_page.margin_x_label.Text,
            "The horizontal margin label is unclear.")
        AssertEqual("窗口垂直边距：", window.appearance_page.margin_y_label.Text,
            "The vertical margin label is unclear.")
        AssertEqual("水平边距：", window.appearance_page.preedit_margin_x_label.Text,
            "The preedit horizontal margin control is missing.")
        AssertEqual("垂直边距：", window.appearance_page.preedit_margin_y_label.Text,
            "The preedit vertical margin control is missing.")
        AssertEqual("边框宽度：", window.appearance_page.preedit_border_width_label.Text,
            "The preedit border control is missing.")
        AssertEqual("窗口圆角：", window.appearance_page.preedit_corner_radius_label.Text,
            "The preedit corner control is missing.")
        AssertEqual("高亮圆角：", window.appearance_page.preedit_round_corner_label.Text,
            "The preedit highlight corner control is missing.")
        AssertEqual("预编辑内容：", window.appearance_page.preedit_type_label.Text,
            "The preedit type control is missing.")
        AssertEqual("候选水平内边距：", window.appearance_page.candidate_padding_x_label.Text,
            "The horizontal candidate padding control is missing.")
        AssertEqual("候选垂直内边距：", window.appearance_page.candidate_padding_y_label.Text,
            "The vertical candidate padding control is missing.")
        AssertEqual("候选间距：", window.appearance_page.candidate_spacing_label.Text,
            "The candidate spacing control is missing.")
        AssertTrue(window.appearance_page.align_type.Enabled, "Stacked layout did not enable alignment.")
        AssertTrue(window.appearance_page.min_width.Enabled, "Stacked layout did not enable its minimum width.")
        AssertTrue(!window.appearance_page.min_height.Enabled, "Stacked layout enabled vertical text minimum height.")

        window.appearance_page.layout_type.Choose(2)
        window.appearance_page.OnControlsChanged()
        AssertTrue(window.appearance_page.align_type.Enabled, "Flow layout did not enable alignment.")
        AssertTrue(window.appearance_page.flow_rows.Enabled, "Flow layout did not enable expanded pages.")
        AssertTrue(!window.appearance_page.min_width.Enabled, "Flow layout enabled stacked minimum width.")
        AssertTrue(!window.appearance_page.min_height.Enabled, "Flow layout enabled vertical text minimum height.")
        AssertTrue(
            !window.appearance_page.vertical_direction.Enabled,
            "Flow layout enabled the vertical text direction setting."
        )

        window.appearance_page.layout_type.Choose(3)
        window.appearance_page.OnControlsChanged()
        AssertTrue(!window.appearance_page.align_type.Enabled, "Vertical text layout enabled alignment.")
        AssertTrue(!window.appearance_page.min_width.Enabled, "Vertical text layout enabled stacked minimum width.")
        AssertTrue(window.appearance_page.min_height.Enabled, "Vertical text layout did not enable its minimum height.")

        window.appearance_page.layout_type.Choose(2)
        window.appearance_page.OnControlsChanged()

        window.appearance_page.tabs.Choose(4)
        window.appearance_page.OnTabChanged()
        window.appearance_page.preedit_type.Choose(2)
        window.appearance_page.floating_preedit.Value := true
        window.appearance_page.OnControlsChanged()
        AssertTrue(
            window.appearance_page.floating_opacity.Enabled,
            "Floating preedit did not enable its opacity setting."
        )
        AssertTrue(
            window.appearance_page.settings.last_values["floating_preedit"],
            "The appearance page did not stage floating preedit."
        )
        AssertEqual(
            "preview",
            window.appearance_page.settings.last_values["preedit_type"],
            "The appearance page staged the wrong preedit type."
        )
        AssertEqual(
            "flow",
            window.appearance_page.settings.last_values["layout_type"],
            "The appearance page staged the wrong layout type."
        )
        AssertEqual(
            6,
            window.appearance_page.settings.last_values["candidate_spacing"],
            "The appearance page did not stage candidate spacing."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowBrowsesColorSchemes() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsAppearanceWorkflowProbe(calls))
    try {
        window.appearance_page.list.Modify(2, "Select Focus")
        window.appearance_page.OnSelectionChange()
        AssertTrue(!window.appearance_page.dirty, "Browsing a scheme changed the pending settings.")
        AssertTrue(window.appearance_page.UseSelectedColorScheme(), "The selected scheme could not be activated.")
        AssertTrue(window.appearance_page.dirty, "Activating a scheme did not mark the page dirty.")
        AssertEqual("theme_b", window.appearance_page.light_scheme, "The wrong light scheme was staged.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowStagesCustomColorSchemes() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsAppearanceWorkflowProbe(calls))
    try {
        RabbitSettingsColorSchemeDialogProbe.last_color_scheme := 0
        window.appearance_page.dialog_factory := RabbitSettingsColorSchemeDialogProbe
        AssertTrue(window.appearance_page.AddColorScheme(), "The appearance page rejected a new scheme.")
        AssertEqual(
            window.appearance_page.style.font_face,
            RabbitSettingsColorSchemeDialogProbe.last_color_scheme.style.font_face,
            "The new scheme preview did not inherit the active font."
        )
        AssertEqual(
            window.appearance_page.style.min_width,
            RabbitSettingsColorSchemeDialogProbe.last_color_scheme.style.min_width,
            "The new scheme preview did not inherit the active candidate width."
        )
        AssertEqual(3, window.appearance_page.presets.Length, "The new scheme was not added to the catalog.")
        AssertTrue(
            InStr(JoinSettingsWorkflowCalls(calls), "upsert:custom"),
            "The new scheme was not staged at the settings model."
        )
        AssertTrue(window.appearance_page.dirty, "Adding a scheme did not mark the page dirty.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowRestoresDarkSchemeFollowing() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsAppearanceWorkflowProbe(calls))
    try {
        window.appearance_page.target.Choose(2)
        window.appearance_page.OnTargetChange()
        AssertTrue(window.appearance_page.follow_light.Value, "Dark mode did not start by following the light scheme.")
        window.appearance_page.list.Modify(2, "Select Focus")
        AssertTrue(window.appearance_page.UseSelectedColorScheme(), "A dark scheme could not be staged.")
        AssertEqual("theme_b", window.appearance_page.dark_scheme, "The wrong dark scheme was staged.")
        window.appearance_page.follow_light.Value := true
        window.appearance_page.OnFollowLightChange()
        AssertEqual("", window.appearance_page.dark_scheme, "Dark mode did not return to following light mode.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowContainsPreviewFailures() {
    local calls := []
    local window := RabbitSettingsWindow(
        RabbitSettingsAppearanceWorkflowProbe(calls),
        RabbitSettingsFailingAppearancePreview
    )
    try {
        AssertTrue(
            InStr(window.appearance_page.status.Value, "无法显示预览：") != 1,
            "The settings window rendered its preview before it was shown."
        )
        AssertTrue(!window.appearance_page.RenderPreview(), "The appearance page ignored a preview failure.")
        AssertTrue(
            InStr(window.appearance_page.status.Value, "无法显示预览：") = 1,
            "The settings window did not report a requested preview failure."
        )
        window.appearance_page.target.Choose(2)
        window.appearance_page.OnTargetChange()
        AssertTrue(
            InStr(window.appearance_page.status.Value, "无法显示预览：") = 1,
            "The settings window let an event-driven preview failure escape."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowExposesOpenSourceLicenses() {
    local window := RabbitSettingsWindow()
    try {
        AssertEqual(684, window.GetPageWindowHeight(7), "The about page used the wrong window height.")
        AssertTrue(window.SelectPage(7), "The settings window rejected the about page.")
        AssertEqual(
            10,
            RabbitAboutPage.OPEN_SOURCE_PROJECTS.Length,
            "The about page did not keep the complete open source project list."
        )
        AssertEqual(
            "BSD 3-Clause",
            RabbitAboutPage.OPEN_SOURCE_PROJECTS[2].license,
            "The about page displayed the wrong librime license."
        )
        AssertEqual(
            "GPL-3.0",
            RabbitAboutPage.OPEN_SOURCE_PROJECTS[4].license,
            "The about page displayed the wrong RimeDepot license."
        )
        AssertEqual(
            "LGPL-3.0",
            RabbitAboutPage.OPEN_SOURCE_PROJECTS[9].license,
            "The about page displayed the wrong plum license."
        )
        AssertTrue(window.about_page.about_open_source_group.Visible,
            "The about page did not show the open source project section.")
        AssertEqual(
            10,
            window.about_page.about_open_source_project_links.Length,
            "The about page did not create a project link for every component."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowLoadsFontChoicesLazily() {
    static CB_GETDROPPEDSTATE := 0x0157
    static LB_GETCOUNT := 0x018B
    local expected_font, item_count, list_height, list_hwnd
    local window := RabbitSettingsWindow(RabbitSettingsAppearanceWorkflowProbe([]))
    try {
        window.appearance_page.tabs.Choose(2)
        window.appearance_page.OnTabChanged()
        Gui.Prototype.Show.Call(window, "NA x-32000 y-32000")
        expected_font := window.appearance_page.style.font_face
        AssertEqual(
            expected_font,
            window.appearance_page.font.Text,
            "The unloaded font list did not preserve the configured font text."
        )
        ControlShowDropDown(window.appearance_page.font)
        item_count := GetComboBoxItemCount(window.appearance_page.font)
        AssertTrue(item_count > 0, "The first drop-down did not populate the candidate font list.")
        AssertEqual(1, SendMessage(CB_GETDROPPEDSTATE, 0, 0, window.appearance_page.font.Hwnd),
            "The candidate font list did not remain expanded after lazy loading.")
        list_hwnd := RabbitWindowThemeNative.GetComboBoxListHwnd(window.appearance_page.font.Hwnd)
        AssertTrue(list_hwnd, "The expanded font combo box did not expose its list window.")
        AssertEqual(item_count, SendMessage(LB_GETCOUNT, 0, 0, list_hwnd),
            "The visible font list did not receive the combo box items.")
        WinGetPos(, , , &list_height, "ahk_id " . list_hwnd)
        AssertTrue(list_height > 30,
            Format("The populated font list remained too short to show items: {} px.", list_height))
        AssertEqual(
            expected_font,
            window.appearance_page.font.Text,
            "Populating the candidate font list changed the configured font text."
        )
        AssertTrue(
            window.appearance_page.loaded_font_controls.Has(window.appearance_page.font.Hwnd),
            "The populated font list was not marked as loaded."
        )
        AssertEqual(0, GetComboBoxItemCount(window.appearance_page.preedit_font),
            "Opening one font list populated another font control.")
        ControlHideDropDown(window.appearance_page.font)
        ControlShowDropDown(window.appearance_page.font)
        AssertEqual(
            item_count,
            GetComboBoxItemCount(window.appearance_page.font),
            "Opening an already loaded font list populated it again."
        )
    } finally {
        window.Dispose()
    }
}

GetComboBoxItemCount(ctrl) {
    static CB_GETCOUNT := 0x0146
    return SendMessage(CB_GETCOUNT, 0, 0, ctrl.Hwnd)
}

TestSettingsWindowOpensAdvancedFontEditor() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsAppearanceWorkflowProbe(calls))
    try {
        window.appearance_page.tabs.Choose(2)
        window.appearance_page.OnTabChanged()
        AssertEqual(
            "高级字体设置…",
            window.appearance_page.advanced_font.Text,
            "The typography page used the wrong advanced font action."
        )
        RabbitSettingsAdvancedFontDialogProbe.last_values := 0
        window.appearance_page.font_dialog_factory := RabbitSettingsAdvancedFontDialogProbe
        AssertTrue(window.appearance_page.OpenAdvancedFontSettings(), "The appearance page rejected advanced font edits.")
        AssertEqual(
            "Segoe UI Emoji:1f300:1faff, Microsoft YaHei UI",
            window.appearance_page.font.Text,
            "The advanced font result did not update the candidate font control."
        )
        AssertEqual(
            "Microsoft YaHei UI",
            RabbitSettingsAdvancedFontDialogProbe.last_values["comment_font_face"],
            "The font editor did not receive all four current font settings."
        )
        AssertEqual(
            "Segoe UI Emoji:1f300:1faff, Microsoft YaHei UI",
            window.appearance_page.settings.last_values["font_face"],
            "The advanced font result was not staged for saving."
        )
    } finally {
        window.Dispose()
    }
}

TestColorSchemeDialogPreviewsPendingTypesetting() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsAppearanceWorkflowProbe(calls))
    try {
        window.appearance_page.SelectTab(4)
        window.appearance_page.floating_preedit.Value := true
        window.appearance_page.OnControlsChanged()
        RabbitSettingsCancelingColorSchemeDialogProbe.last_preview_style_overrides := 0
        window.appearance_page.dialog_factory := RabbitSettingsCancelingColorSchemeDialogProbe
        AssertTrue(!window.appearance_page.EditColorScheme(), "The canceling color scheme dialog returned a result.")
        AssertTrue(
            RabbitSettingsCancelingColorSchemeDialogProbe.last_preview_style_overrides["floating_preedit"],
            "The color scheme dialog did not receive the pending floating preedit mode."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowPreviewsBrowsedColorScheme() {
    local calls := []
    local window := RabbitSettingsWindow(
        RabbitSettingsAppearanceWorkflowProbe(calls),
        RabbitSettingsCapturingAppearancePreview
    )
    try {
        AssertTrue(!window.appearance_page.style_controls.Count,
            "The regression test unexpectedly created the typesetting controls.")
        window.appearance_page.list.Modify(2, "Select Focus")
        window.appearance_page.OnSelectionChange()
        AssertEqual(
            0xff202020,
            RabbitSettingsCapturingAppearancePreview.last_style.back_color,
            "Browsing a color scheme kept the startup preview colors."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowDefersInitialPreview() {
    local calls := []
    local window := RabbitSettingsWindow(
        RabbitSettingsCombinedWorkflowProbe(calls),
        RabbitSettingsCapturingAppearancePreview
    )
    try {
        AssertEqual(0, RabbitSettingsCapturingAppearancePreview.render_count,
            "The settings window rendered its preview during construction.")
        AssertEqual("create_style", JoinSettingsWorkflowCalls(calls),
            "Constructing the appearance page loaded unrelated settings.")
        local labels := window.GetAppearancePreviewLabels()
        AssertEqual("①", labels[1], "The lightweight preview label reader returned the wrong label.")
        window.GetAppearancePreviewLabels()
        AssertEqual("create_style,read_labels", JoinSettingsWorkflowCalls(calls),
            "The preview labels were not cached independently of the behavior model.")
        AssertTrue(!window.behavior_page.model, "Reading preview labels initialized the behavior model.")
    } finally {
        window.Dispose()
    }
}

TestSettingsPreviewRebind() {
    local workflow := RabbitSettingsCombinedWorkflowProbe([])
    local window := RabbitSettingsWindow(workflow, RabbitSettingsCapturingAppearancePreview)
    try {
        window.SelectPage(3)
        window.SelectPage(1)
        window.window_shown := true
        window.appearance_page.dirty := true
        AssertTrue(window.PrepareForMaintenance(), "Maintenance preparation failed.")
        RabbitSettingsCapturingAppearancePreview.last_labels := []
        workflow.fresh_labels := true
        window.ResumeAfterMaintenance(workflow, 0)
        AssertTrue(window.appearance_page.dirty && !window.behavior_page.model,
            "Refreshing the preview replaced the draft or eagerly created a behavior model.")
        AssertEqual(1, RabbitSettingsCapturingAppearancePreview.last_labels.Length, "Maintenance skipped preview refresh.")
        AssertEqual("fresh", RabbitSettingsCapturingAppearancePreview.last_labels[1],
            "The preview reused labels from a detached model.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowPreviewsPendingLabels() {
    local calls := []
    local window := RabbitSettingsWindow(
        RabbitSettingsCombinedWorkflowProbe(calls),
        RabbitSettingsCapturingAppearancePreview
    )
    try {
        window.SelectPage(3)
        window.SelectPage(1)
        window.behavior_page.menu_labels_values := ["壹", "贰", "叁", "肆", "伍"]
        window.behavior_page.RefreshMenuLabels()
        AssertTrue(window.appearance_page.RenderPreview(), "The appearance page failed to refresh its preview.")
        AssertEqual(
            "壹",
            RabbitSettingsCapturingAppearancePreview.last_labels[1],
            "The appearance preview ignored a pending candidate label."
        )
        AssertEqual(
            "伍",
            RabbitSettingsCapturingAppearancePreview.last_labels[5],
            "The appearance preview used the wrong pending candidate label."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsSwitcherHotkeys() {
    local window := RabbitSettingsWindow(RabbitSettingsSwitcherWorkflowProbe([])), dialog := 0
    try {
        window.SelectPage(2)
        local page := window.switcher_page, keys := page.hotkeys
        page.SelectTab(2)
        keys.Value := "Control+grave,  F4"
        AssertEqual("Control+grave,  F4", page.GetValues().hotkeys, "Opening the page rewrote the expression.")
        AssertTrue(keys.shown = 2 && keys.more.Text = "+" && !page.dirty, "Short list did not fit.")
        AssertTrue(keys.tags[1].button.Text == "Control+grave", "The shortcut button replaced the Rime key name.")
        dialog := RabbitHotkeyListDialog(window, ["Control+grave", "Control+a", "Release+Shift_L"])
        local labels := ControlGetItems(dialog.list)
        AssertTrue(labels[1] == "Control+grave" && labels[2] == "Control+a" && labels[3] == "Release+Shift_L",
            "The management list changed key names or letter case.")
        dialog.Dispose()
        keys.MoveItem(2, 1)
        AssertTrue(page.dirty && page.GetValues().hotkeys == "F4, Control+grave", "Chip drag was not staged.")
        keys.RemoveItem(2)
        AssertEqual("F4", keys.Value, "Removing a chip removed the wrong entry.")
        keys.Value := "F1, F2, F3, F4, F5, F6"
        local added := "Control+Alt+Shift+F12"
        local draft := keys.items.Clone()
        draft.Push(added)
        keys.EndEdit(draft, 7)
        AssertTrue(keys.overflow && keys.more.Text = "…" && keys.shown = 7, "No preview of the new key.")
        local last := keys.tags[keys.shown], label := last.button.Text
        AssertTrue(last.button.Visible && last.remove.Visible && StrLen(label) > 1 && SubStr(label, -1) = "…",
            "The clipped label must show part of the shortcut and an ellipsis.")
        AssertEqual(added, RabbitConfigToolTip.GetText(last.button), "The preview lost the complete shortcut.")
        AssertEqual(added, keys.items[7], "The preview was saved as a truncated key.")
        local left, width, more_x
        last.remove.GetPos(&left, , &width)
        keys.more.GetPos(&more_x)
        AssertTrue(left + width <= more_x, "The partial key overlapped the management button.")
        keys.RemoveItem(7)
        AssertTrue(!keys.overflow && keys.more.Text = "+" && !last.button.Visible, "The overflow did not clear.")
        keys.Value := "F1, F2, F3, F4, F5, F6, F7, F8"
        dialog := RabbitHotkeyListDialog(window, keys.items, 8)
        dialog.MoveItem(-7)
        AssertEqual("F8", dialog.items[1], "A long move failed.")
        AssertEqual(1, dialog.list.Value, "Selection did not follow the item.")
        dialog.DeleteItem()
        dialog.Dispose()
        AssertTrue(!dialog.result && keys.items.Length = 8 && keys.items[8] = "F8", "Cancel changed the page.")
        dialog := RabbitHotkeyListDialog(window, keys.items, 1)
        dialog.MoveItem(7)
        dialog.Accept()
        keys.ApplyItems(dialog.result)
        AssertEqual("F2, F3, F4, F5, F6, F7, F8, F1", keys.Value, "The dialog lost the hidden shortcuts.")
        keys.Value := "0"
        AssertTrue(!keys.Overflow && keys.shown = 1 && keys.more.Text = "+", "Zero disappeared.")
        keys.RemoveItem(1)
        AssertTrue(keys.Value = "" && !keys.shown && keys.more.Visible, "Empty list cannot add shortcuts.")
        AssertEqual("Control+comma", RabbitRimeHotkey.Format(KeyDef.mask["Ctrl"], ","), "Unsafe comma name.")
        AssertEqual("Return", RabbitRimeHotkey.Format(0, "Enter"), "Incorrect Rime return key.")
        AssertEqual("Control_R", RabbitRimeHotkey.Standalone("RCtrl"), "Right Ctrl lost its side.")
    } finally {
        if dialog {
            dialog.Dispose()
        }
        window.Dispose()
    }
}

TestSettingsListDrops() {
    local window := RabbitSettingsWindow(RabbitSettingsSwitcherWorkflowProbe([])), dialog := 0
    try {
        window.SelectPage(2)
        local page := window.switcher_page, id
        for id in ["schema_c", "schema_d"] {
            page.items[page.list.Add("Check", id)] := {id: id, name: id, author: "", description: ""}
        }
        local reorder := RabbitListReorder(page.MoveSwitcherSchema.Bind(page), page.GetCheckedSwitcherRows.Bind(page))
        AssertEqual(0, reorder.Target(2, 5), "An unchecked schema can be dragged.")
        AssertEqual(0, reorder.Target(1, 3), "A drop in the same enabled slot moved an item.")
        AssertEqual(3, reorder.Target(1, 5), "The insertion slot counted unchecked schemas.")
        reorder.Drop(page.list, 1, 3)
        AssertEqual("schema_b", page.items[2].id, "An unchecked schema moved.")
        AssertEqual("schema_c", page.items[1].id, "Intermediate rows lost their order.")
        AssertEqual("schema_a", page.SelectedSchemaIds()[3], "The enabled schema did not move to the end.")
        dialog := RabbitPunctuatorEntryDialog(window, "punctuator/half_shape", ".", ["a", "b", "c"])
        dialog.candidate_list.Choose(1)
        reorder := RabbitListReorder(dialog.MoveCandidate.Bind(dialog), 0)
        reorder.Drop(dialog.candidate_list, 1, reorder.Target(1, 4))
        AssertEqual("a", dialog.GetCandidates()[3], "Candidate order was not persisted by a ListBox drop.")
        AssertEqual(3, dialog.candidate_list.Value, "ListBox selection did not follow the moved item.")
    } finally {
        if dialog {
            dialog.Dispose()
        }
        window.Dispose()
    }
}

TestSettingsWindowSavesSwitcherSettings() {
    local calls := []
    local workflow := RabbitSettingsSwitcherWorkflowProbe(calls)
    local window := RabbitSettingsWindow(workflow)
    try {
        AssertTrue(window.SelectPage(2), "The settings window rejected the switcher page.")
        AssertEqual(2, window.switcher_page.list.GetCount(), "The switcher page showed the wrong schema count.")
        AssertEqual("default · schema_list", RabbitConfigToolTip.GetText(window.switcher_page.list),
            "The schema list did not expose its configuration path.")
        window.switcher_page.tabs.Choose(2)
        window.switcher_page.OnTabChanged()
        AssertTrue(window.switcher_page.caption.Visible, "The switcher menu tab did not show its caption field.")
        AssertEqual("default · switcher/caption", RabbitConfigToolTip.GetText(window.switcher_page.caption),
            "The switcher caption did not expose its configuration path.")
        AssertEqual(1, window.switcher_page.save_list.GetCount(), "The switcher menu tab lost discovered options.")
        AssertTrue(window.switcher_page.prefix.Enabled, "Folded option formatting was unexpectedly disabled.")
        window.switcher_page.fold_options.Value := false
        window.switcher_page.OnSwitcherFoldChanged()
        AssertTrue(!window.switcher_page.prefix.Enabled, "Disabling folding left folded formatting enabled.")
        window.switcher_page.list.Modify(1, "-Check")
        window.switcher_page.list.Modify(2, "Check")
        window.switcher_page.hotkeys.Value := "F4"
        window.switcher_page.MarkSwitcherDirty()
        AssertTrue(window.ApplyAllPendingSettings(), "The switcher page failed to save valid settings.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_model,save:schema_b:F4,deploy,dispose_model",
        JoinSettingsWorkflowCalls(calls),
        "The switcher page did not save, deploy, and dispose in order."
    )
}

TestSettingsWindowExposesSchemaSettings() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsSwitcherWorkflowProbe(calls))
    try {
        AssertTrue(window.SelectPage(2), "The settings window rejected the switcher page.")
        AssertTrue(window.switcher_page.schema_settings.Visible, "The schema-settings action was not shown.")
        AssertTrue(window.switcher_page.schema_settings.Enabled, "The highlighted schema could not open settings.")
        window.switcher_page.list.Modify(2, "Select Focus")
        window.switcher_page.OnSwitcherSchemaSelected(2)
        AssertTrue(window.switcher_page.schema_settings.Enabled, "Changing the highlighted schema disabled its settings.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowReordersSelectedSchemas() {
    local calls := []
    local schema_ids
    local window := RabbitSettingsWindow(RabbitSettingsSwitcherWorkflowProbe(calls))
    try {
        AssertTrue(window.SelectPage(2), "The settings window rejected the switcher page.")
        window.switcher_page.list.Modify(2, "Check Select Focus")
        window.switcher_page.UpdateSwitcherMoveButtons(2, 1)
        AssertTrue(window.switcher_page.move_up.Enabled, "The second selected schema could not move up.")
        AssertTrue(window.switcher_page.MoveSwitcherSchema(-1), "The selected schema failed to move up.")
        schema_ids := window.switcher_page.SelectedSchemaIds()
        AssertEqual("schema_b", schema_ids[1], "Moving up did not update the first schema.")
        AssertEqual("schema_a", schema_ids[2], "Moving up did not update the second schema.")
        AssertTrue(!window.switcher_page.move_up.Enabled, "The first selected schema could still move up.")
        AssertTrue(window.switcher_page.move_down.Enabled, "The first selected schema could not move down.")
    } finally {
        window.Dispose()
    }
}

TestDarkSwitcherUsesThemedOptionHeaders() {
    local calls := []
    local list_y, name_y
    local window := RabbitSettingsWindow(
        RabbitSettingsSwitcherWorkflowProbe(calls),
        RabbitAppearancePreview,
        0,
        "input-schemes",
        false,
        RabbitSettingsDarkThemeProbe
    )
    try {
        window.switcher_page.tabs.Choose(2)
        window.switcher_page.OnTabChanged()
        AssertTrue(window.switcher_page.option_name_header.Visible, "The dark option-name header stayed hidden.")
        AssertTrue(window.switcher_page.option_source_header.Visible, "The dark option-source header stayed hidden.")
        window.switcher_page.option_name_header.GetPos(, &name_y)
        window.switcher_page.save_list.GetPos(, &list_y)
        AssertEqual(24, list_y - name_y, "The dark option list did not start below its themed header.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowSavesBehaviorSettings() {
    local calls := []
    local workflow := RabbitSettingsBehaviorWorkflowProbe(calls)
    local window := RabbitSettingsWindow(workflow)
    try {
        AssertTrue(window.SelectPage(3), "The settings window rejected the behavior page.")
        window.behavior_page.tabs.Choose(1)
        window.behavior_page.OnTabChanged()
        AssertTrue(window.behavior_page.language_choice.Visible, "Language control is hidden on the general tab.")
        AssertTrue(!HasProp(window.behavior_page, "language_help"), "The general tab retained the language behavior hint.")
        local bypass_x, bypass_y, global_ascii_width, global_ascii_x, global_ascii_y
        local language_y, language_choice_y, behavior_y
        window.behavior_page.language_label.GetPos(, &language_y)
        window.behavior_page.language_choice.GetPos(, &language_choice_y)
        window.behavior_page.rabbit_group.GetPos(, &behavior_y)
        window.behavior_page.global_ascii.GetPos(&global_ascii_x, &global_ascii_y, &global_ascii_width)
        window.behavior_page.bypass_password_fields.GetPos(&bypass_x, &bypass_y)
        AssertTrue(Abs(language_y - language_choice_y) <= 4,
            "Language label and picker were not placed on the same row.")
        AssertTrue(language_choice_y < behavior_y, "The language picker was placed below Rabbit behavior controls.")
        AssertTrue(language_y < behavior_y, "Language controls were not placed before Rabbit behavior controls.")
        AssertEqual(global_ascii_y, bypass_y, "The password bypass control did not share the global-ASCII row.")
        AssertTrue(global_ascii_x + global_ascii_width < bypass_x,
            "The password bypass control overlapped the global-ASCII control.")
        AssertEqual("密码输入时绕过 Rime", window.behavior_page.bypass_password_fields.Text,
            "The password bypass label was not shortened.")
        AssertEqual(1, window.behavior_page.language_choice.Value, "Language did not default to follow system.")
        window.behavior_page.language_choice.Choose(3)
        AssertEqual("en-US", window.behavior_page.GetValues().language, "Language selection used the wrong code.")
        window.behavior_page.show_tips.Value := false
        window.behavior_page.global_ascii.Value := true
        window.behavior_page.OnBehaviorChanged()
        AssertTrue(window.ApplyAllPendingSettings(), "The behavior page failed to save valid settings.")
        AssertEqual("en-US", window.behavior_page.model.saved_language, "Language did not reach the save model.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_behavior,save_behavior:0:1,deploy,dispose_behavior",
        JoinSettingsWorkflowCalls(calls),
        "The behavior page did not save, deploy, and dispose in order."
    )
}

TestSettingsWindowSavesApplicationSettings() {
    local calls := []
    local workflow := RabbitSettingsApplicationWorkflowProbe(calls)
    local window := RabbitSettingsWindow(workflow)
    try {
        AssertTrue(window.SelectPage(4), "The settings window rejected the application page.")
        AssertEqual(1, window.application_page.list.GetCount(), "The application page showed the wrong rule count.")
        AssertEqual(
            "cmd.exe",
            window.application_page.process.Value,
            "The application page did not show the selected process."
        )
        AssertTrue(
            window.application_page.ResetSelectedApplicationRule(),
            "The application page failed to stage a rule reset."
        )
        window.application_page.process.Value := "NOTEPAD.EXE"
        window.application_page.mode.Choose(2)
        AssertTrue(window.application_page.StageApplicationRule(), "The application page rejected a valid rule.")
        AssertTrue(window.ApplyAllPendingSettings(), "The application page failed to save valid settings.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_application,save_application:cmd.exe:reset,save_application:notepad.exe:0," .
            "deploy,load_application,dispose_application",
        JoinSettingsWorkflowCalls(calls),
        "The application page did not save, deploy, reload, and dispose in order."
    )
}

TestApplicationOverrideEditor() {
    local window := RabbitSettingsWindow(RabbitSettingsCombinedWorkflowProbe([]))
    local page := window.application_page, change
    try {
        window.SelectPage(4)
        AssertEqual("跟随全局", page.list.GetText(1, 3), "Existing mode rules must follow the global threshold.")
        AssertEqual(3, page.mode.Value, "The existing English rule was not selected.")
        page.clipboard_mode.Choose(3)
        page.OnClipboardModeChanged()
        AssertTrue(page.StageApplicationRule(), "The application editor rejected always-paste.")
        change := page.changes["cmd.exe"]
        AssertTrue(!change.Has("ascii_mode"), "Saving the clipboard setting rewrote the inherited preset.")
        AssertEqual(0, change["send_by_clipboard_length"], "An explicit zero became inheritance.")
        page.NewApplicationRule()
        AssertEqual(1, page.mode.Value, "New rules inherited the previous input mode.")
        AssertEqual(1, page.clipboard_mode.Value, "New rules inherited the previous clipboard mode.")
        AssertTrue(!page.clipboard_length.Enabled, "The length field for inherited thresholds stayed enabled.")
        page.process.Value := "CMD.EXE"
        page.clipboard_mode.Choose(2)
        AssertTrue(!page.StageApplicationRule(), "A duplicate process replaced a staged rule.")
        page.process.Value := "  Editor.EXE "
        page.clipboard_mode.Choose(1)
        AssertTrue(!page.StageApplicationRule(), "A new empty rule was staged.")
        page.clipboard_mode.Choose(4)
        page.OnClipboardModeChanged()
        AssertTrue(page.clipboard_length.Enabled, "The length field stayed disabled.")
        page.clipboard_length.Value := "0"
        AssertTrue(!page.StageApplicationRule(), "A zero threshold was accepted in length mode.")
        page.clipboard_length.Value := "2147483648"
        AssertTrue(!page.StageApplicationRule(), "An overflowing threshold was accepted.")
        page.clipboard_length.Value := "12"
        AssertTrue(page.StageApplicationRule(), "A clipboard-only rule could not be added.")
        change := page.changes["editor.exe"]
        AssertTrue(!change.Has("ascii_mode"), "A clipboard-only rule also set the input mode.")
        AssertEqual(12, change["send_by_clipboard_length"], "The application threshold changed.")
        AssertEqual("≥ 12 字", page.list.GetText(2, 3), "The threshold column showed the wrong value.")
        AssertEqual("不指定", page.list.GetText(2, 2), "The list lost the unspecified input mode.")
        AssertEqual("rabbit · app_options/editor.exe/send_by_clipboard_length",
            RabbitConfigToolTip.GetText(page.clipboard_mode), "The tooltip showed the wrong app option.")
        page.clipboard_mode.Choose(2)
        page.mode.Choose(2)
        AssertTrue(page.StageApplicationRule(), "The editor rejected a combined rule.")
        AssertEqual(-1, page.changes["editor.exe"]["send_by_clipboard_length"], "Never paste was lost.")
        AssertEqual(false, page.changes["editor.exe"]["ascii_mode"], "Explicit Chinese was lost.")
        page.clipboard_mode.Choose(1)
        AssertTrue(page.StageApplicationRule(), "The editor could not undo the clipboard override.")
        AssertTrue(!page.changes["editor.exe"].Has("send_by_clipboard_length"), "A reverted change survived.")
        AssertTrue(page.ResetSelectedApplicationRule(), "A newly staged rule could not be removed.")
        AssertTrue(!page.changes.Has("editor.exe"), "Resetting a new draft left a spurious patch.")
        page.list.Modify(1, "Select Focus")
        page.OnApplicationSelection(1, true)
        page.clipboard_mode.Choose(1)
        AssertTrue(page.StageApplicationRule() && !page.dirty, "Reverting all edits left a dirty page.")

        window.SelectPage(3)
        window.behavior_page.clipboard_mode.Choose(3)
        window.behavior_page.clipboard_length.Value := "16"
        window.behavior_page.OnClipboardModeChanged()
        window.SelectPage(4)
        AssertTrue(InStr(page.clipboard_mode.Text, "16"), "The global preview ignored a pending change.")
        AssertTrue(window.ApplyAllPendingSettings(), "Saving the global threshold failed.")
        window.SelectPage(3)
        window.SelectPage(4)
        AssertTrue(InStr(page.clipboard_mode.Text, "16"), "The preview reverted to the old global threshold.")
    } finally {
        window.Dispose()
    }
}

TestDarkApplicationHeaders() {
    local window := RabbitSettingsWindow(RabbitSettingsApplicationWorkflowProbe([]), RabbitAppearancePreview,
        0, "applications", false, RabbitSettingsDarkThemeProbe)
    local page := window.application_page, header, x, y, width, height, left, top, list_height, edit_y
    try {
        page.list.GetPos(&left, &top, , &list_height)
        AssertTrue(ControlGetStyle(page.list) & 0x4000, "The dark application list retained its native header.")
        for header in [page.process_header, page.mode_header, page.clipboard_header] {
            AssertTrue(header.Visible && window.window_theme.surfaces.Has(header.Hwnd),
                "A replacement header was hidden or not themed as a surface.")
            header.GetPos(&x, &y, &width, &height)
            AssertEqual(left, x, "An application header was horizontally misaligned.")
            AssertEqual(top, y + height, "An application header overlapped its list.")
            if A_Index < 3 {
                left += Round(SendMessage(0x101D, A_Index - 1, 0, page.list) * 96 / A_ScreenDPI)
            }
        }
        page.process_label.GetPos(, &edit_y)
        AssertTrue(edit_y > top + list_height, "The application editor is not below its list.")
        window.SelectPage(6)
        AssertTrue(!page.clipboard_header.Visible && !page.clipboard_mode.Visible, "The new controls leaked.")
    } finally {
        window.Dispose()
    }
}

TestSettingsDisposalFailure() {
    local window := RabbitSettingsWindow()
    local closed := [], message := ""
    window.closed_callback := (sender) => closed.Push(sender.disposed)
    window.behavior_page.model := RabbitFailingPageModelProbe()
    try {
        window.Dispose()
    } catch as err {
        message := err.Message
    }
    window.Dispose()
    AssertEqual("dispose failed", message, "The original release failure was lost.")
    AssertTrue(!window.behavior_page.owner && !window.dictionary_page.owner && !window.depot_tab,
        "A model failure prevented the remaining pages from releasing their owner.")
    AssertEqual(1, closed.Length, "The close callback was skipped or called twice.")
    AssertTrue(!window.closed_callback && !window.initial_page_load_callback && !window.language_reload_timer,
        "The closed window retained callbacks bound to itself.")
}

class RabbitFailingPageModelProbe {
    Dispose() {
        throw Error("dispose failed")
    }
}

TestApplicationDraftRebind() {
    local workflow := RabbitSettingsApplicationWorkflowProbe([])
    local window := RabbitSettingsWindow(workflow)
    try {
        window.SelectPage(4)
        window.application_page.NewApplicationRule()
        window.application_page.process.Value := "editor.exe"
        window.application_page.mode.Choose(3)
        AssertTrue(window.application_page.StageApplicationRule(), "Rule staging failed.")
        AssertTrue(window.PrepareForMaintenance(), "The application model did not detach.")
        workflow.fail_create := true
        window.ResumeAfterMaintenance(workflow, 0)
        AssertEqual("rebind failed", window.footer_status.Value, "Maintenance hid the model failure.")
        workflow.fail_create := false
        window.SelectPage(4)
        AssertTrue(window.application_page.model && window.application_page.dirty
            && window.application_page.changes.Has("editor.exe"), "Rebinding replaced the staged rule.")
    } finally {
        window.Dispose()
    }
}

TestDictionaryModelRetry() {
    local calls := []
    local workflow := RabbitSettingsDictionaryWorkflowProbe(calls)
    local window := RabbitSettingsWindow(workflow)
    local page := window.dictionary_page
    try {
        workflow.fail_population := true
        window.SelectPage(5)
        AssertTrue(!page.model && !page.restore.Enabled, "A failed model was left active.")
        workflow.fail_population := false
        window.SelectPage(5)
        AssertEqual(2, ControlGetItems(page.list).Length, "Retry did not populate the dictionary list.")
    } finally {
        window.Dispose()
    }
    page.OnDictionaryMaintenanceComplete("done", "failed", "", 0, true)
    AssertEqual("create_dictionary,dispose_dictionary,create_dictionary,dispose_dictionary",
        JoinSettingsWorkflowCalls(calls), "Dictionary model ownership was unbalanced.")
}

TestSettingsWindowEmbedsDictionaryManagement() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsDictionaryWorkflowProbe(calls))
    try {
        AssertTrue(window.SelectPage(5), "The settings window rejected the dictionary page.")
        AssertEqual(
            2,
            ControlGetItems(window.dictionary_page.list).Length,
            "The dictionary page showed the wrong item count."
        )
        AssertTrue(window.apply_button.Visible, "The dictionary page hid the global apply button.")
        AssertTrue(!window.apply_button.Enabled, "The dictionary page enabled apply without pending changes.")
        AssertTrue(!window.dictionary_page.backup.Enabled, "The dictionary page enabled backup without a selection.")
        AssertTrue(window.dictionary_page.restore.Enabled, "The dictionary page disabled snapshot restore.")
        window.dictionary_page.list.Choose(1)
        window.dictionary_page.OnDictionarySelectionChange()
        AssertTrue(window.dictionary_page.backup.Enabled, "The dictionary page did not enable backup for a selection.")
        AssertTrue(window.dictionary_page.export.Enabled, "The dictionary page did not enable export for a selection.")
        AssertTrue(window.dictionary_page.import.Enabled, "The dictionary page did not enable import for a selection.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_dictionary,dispose_dictionary",
        JoinSettingsWorkflowCalls(calls),
        "The dictionary page did not own its model."
    )
}

TestSettingsModelPreflight() {
    local calls := [], workflow := RabbitSettingsCombinedWorkflowProbe(calls)
    local window := RabbitSettingsWindow(workflow, RabbitSettingsCapturingAppearancePreview)
    try {
        window.SelectPage(4)
        window.application_page.NewApplicationRule()
        window.application_page.process.Value := "editor.exe"
        window.application_page.mode.Choose(3)
        AssertTrue(window.application_page.StageApplicationRule(), "Rule staging failed.")
        window.appearance_page.dirty := true
        window.application_page.DetachModel()
        workflow.fail_application := true
        calls.Length := 0
        AssertTrue(!window.ApplyAllPendingSettings(), "Apply accepted a missing model.")
        AssertEqual(0, calls.Length, "Apply wrote another page before acquiring all dirty models.")
        AssertTrue(window.appearance_page.dirty && window.application_page.changes.Has("editor.exe"),
            "Model failure discarded a draft.")
        workflow.fail_application := false
        AssertTrue(window.ApplyAllPendingSettings(), "Apply did not retry the detached model.")
        AssertTrue(!window.HasUnsavedSettings(), "Retry left saved changes pending.")
    } finally {
        window.Dispose()
    }
}

TestSettingsPreflight() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsCombinedWorkflowProbe(calls))
    try {
        window.appearance_page.dirty := true
        window.SelectPage(2)
        window.switcher_page.list.Modify(0, "-Check")
        window.switcher_page.MarkSwitcherDirty()
        AssertTrue(!window.ApplyAllPendingSettings(), "Saving without any schema unexpectedly succeeded.")
        AssertEqual("create_style,create_model", JoinSettingsWorkflowCalls(calls), "Preflight wrote a partial draft.")
        AssertTrue(window.appearance_page.dirty && window.switcher_page.dirty, "Preflight discarded an unsaved page.")
    } finally {
        window.Dispose()
    }
}

TestSettingsResetReload() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsBehaviorWorkflowProbe(calls))
    try {
        window.SelectPage(3)
        window.behavior_page.RestoreMenuLabels()
        AssertTrue(window.ApplyAllPendingSettings(), "A reset could not be saved.")
        AssertTrue(!window.behavior_page.menu_labels_reset && !window.behavior_page.dirty, "A saved reset remained pending.")
        AssertEqual("create_behavior,save_behavior:1:0,deploy,load_behavior", JoinSettingsWorkflowCalls(calls),
            "The reset did not load the deployed defaults.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowUsesGlobalApplyAction() {
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsCombinedWorkflowProbe(calls))
    try {
        AssertEqual(
            "应用并重新部署",
            window.apply_button.Text,
            "The global apply button used the wrong label."
        )
        AssertTrue(!HasProp(window, "close_button"), "The settings window retained a redundant close button.")
        AssertTrue(window.SelectPage(2), "The settings window rejected the switcher page.")
        window.switcher_page.dirty := true
        AssertTrue(window.SelectPage(5), "The settings window rejected the dictionary page.")
        AssertTrue(window.apply_button.Visible, "Changing pages hid the global apply button.")
        AssertTrue(window.apply_button.Enabled, "A dirty non-current page did not enable apply.")
        AssertTrue(window.ApplyAllPendingSettings(), "The settings window failed to save all dirty pages.")
        AssertTrue(!window.apply_button.Enabled, "Applying all changes left the global button enabled.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_style,create_model,save:schema_a:Control+grave,deploy,dispose_style,dispose_model",
        JoinSettingsWorkflowCalls(calls),
        "Save all did not save the dirty page and deploy exactly once."
    )
}

TestSettingsWindowPreservesCanceledClose() {
    local window := RabbitSettingsWindow(0, RabbitAppearancePreview, (*) => "Cancel")
    try {
        window.appearance_page.dirty := true
        AssertTrue(window.OnClose(), "The settings window did not handle a canceled close.")
        AssertTrue(!window.disposed, "The settings window closed after the user canceled.")
        window.close_prompt := (*) => "No"
        AssertTrue(window.OnClose(), "The settings window did not handle discarded changes.")
        AssertTrue(window.disposed, "The settings window stayed open after changes were discarded.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowSavesAllSettingsOnClose() {
    local calls := []
    local workflow := RabbitSettingsCombinedWorkflowProbe(calls)
    local window := RabbitSettingsWindow(
        workflow,
        RabbitAppearancePreview,
        RabbitSettingsClosePrompt.Bind(calls, "Yes")
    )
    try {
        AssertTrue(window.SelectPage(2), "The settings window rejected the switcher page.")
        AssertTrue(window.SelectPage(3), "The settings window rejected the behavior page.")
        AssertTrue(window.SelectPage(4), "The settings window rejected the application page.")
        window.appearance_page.dirty := true
        window.switcher_page.dirty := true
        window.behavior_page.dirty := true
        window.application_page.dirty := true
        window.application_page.changes["code.exe"] := Map("ascii_mode", false)
        AssertTrue(window.OnClose(), "The settings window did not handle a saved close.")
        AssertTrue(window.disposed, "The settings window stayed open after saving all settings.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_style,create_model,create_behavior,create_application,prompt," .
            "save_style,save:schema_a:Control+grave,save_behavior:1:0," .
            "save_application:code.exe:0,deploy,load_application,dispose_style,dispose_model," .
            "dispose_behavior,dispose_application",
        JoinSettingsWorkflowCalls(calls),
        "The settings window did not save every dirty page before one deployment."
    )
}

TestSettingsWindowCompletesFirstInstallInPlace() {
    local calls := []
    local window := RabbitSettingsWindow(
        RabbitSettingsInstallWorkflowProbe(calls),
        RabbitAppearancePreview,
        0,
        "input-schemes",
        true
    )
    try {
        AssertEqual(2, window.selected_page, "Install mode did not open the input-schemes page directly.")
        AssertEqual("create_model", JoinSettingsWorkflowCalls(calls), "Install mode eagerly loaded another page.")
        AssertTrue(!window.navigation.Enabled, "Install mode left other settings pages enabled.")
        AssertTrue(window.apply_button.Enabled, "Install mode disabled its mandatory deployment action.")
        AssertEqual("完成安装并部署", window.apply_button.Text, "Install mode used the regular apply label.")
        AssertTrue(!window.SelectPage(1), "Install mode allowed navigation before deployment.")

        AssertTrue(window.ApplyAllPendingSettings(), "Install mode failed to deploy without pending edits.")
        AssertTrue(!window.installing, "A successful deployment left the window in install mode.")
        AssertTrue(window.navigation.Enabled, "A successful deployment did not unlock settings navigation.")
        AssertEqual("应用并重新部署", window.apply_button.Text, "The unlocked window kept the install action label.")
        AssertTrue(window.SelectPage(7), "The unlocked window could not open another settings page.")
        AssertEqual(
            "create_model,force_schema_selection,save:schema_a:Control+grave,dispose_model," .
                "deploy:workspace+rabbit,create_model",
            JoinSettingsWorkflowCalls(calls),
            "Install mode did not perform a full deployment between disposing and recreating its model."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowDeploysFirstInstallWithoutSaving() {
    local calls := []
    local window := RabbitSettingsWindow(
        RabbitSettingsInstallWorkflowProbe(calls),
        RabbitAppearancePreview,
        RabbitSettingsClosePrompt.Bind(calls, "Yes"),
        "input-schemes",
        true
    )
    try {
        AssertTrue(window.OnClose(), "The settings window did not handle a confirmed install close.")
        AssertTrue(window.disposed, "The settings window stayed open after deploying without saving.")
    } finally {
        window.Dispose()
    }
    AssertEqual(
        "create_model,prompt,deploy:workspace+rabbit,dispose_model",
        JoinSettingsWorkflowCalls(calls),
        "Confirmed install close did not perform a full deployment without saving."
    )
}

TestSettingsWindowKeepsFailedFirstInstallLocked() {
    local calls := []
    local window := RabbitSettingsWindow(
        RabbitSettingsInstallWorkflowProbe(calls, 1),
        RabbitAppearancePreview,
        RabbitSettingsClosePrompt.Bind(calls, "No"),
        "input-schemes",
        true
    )
    try {
        AssertTrue(!window.CompleteInstallation(), "Install mode reported a failed deployment as successful.")
        AssertTrue(window.installing, "A failed deployment unlocked the settings window.")
        AssertTrue(!window.navigation.Enabled, "A failed deployment enabled settings navigation.")
        AssertTrue(window.OnClose(), "Install mode did not handle an early close request.")
        AssertTrue(!window.disposed, "Install mode closed before its mandatory deployment completed.")
    } finally {
        window.Dispose()
    }
}

RabbitSettingsClosePrompt(calls, decision) {
    calls.Push("prompt")
    return decision
}

JoinSettingsWorkflowCalls(calls) {
    local result := ""
    for call in calls {
        result .= (result ? "," : "") . call
    }
    return result
}

class RabbitSettingsWorkflowProbe {
    __New(calls) {
        this.calls := calls
    }

    UpdateWorkspace(report_errors := false) {
        this.calls.Push("deploy")
        return 0
    }

    SyncUserData() {
        this.calls.Push("sync")
        return 0
    }

}

class RabbitSettingsSwitcherWorkflowProbe {
    __New(calls) {
        this.calls := calls
    }

    CreateSwitcherSettingsModel() {
        this.calls.Push("create_model")
        return RabbitSettingsSwitcherModelProbe(this.calls)
    }

    UpdateWorkspace(report_errors := false) {
        this.calls.Push("deploy")
        return 0
    }
}

class RabbitSettingsAppearanceWorkflowProbe {
    __New(calls) {
        this.calls := calls
    }

    CreateUIStyleSettings() {
        this.calls.Push("create_style")
        return RabbitSettingsAppearanceModelProbe(this.calls)
    }

    UpdateWorkspace(report_errors := false) {
        this.calls.Push("deploy")
        return 0
    }
}

class RabbitSettingsBehaviorWorkflowProbe {
    __New(calls) {
        this.calls := calls
    }

    CreateBehaviorSettingsModel() {
        this.calls.Push("create_behavior")
        return RabbitSettingsBehaviorModelProbe(this.calls)
    }

    UpdateWorkspace(report_errors := false) {
        this.calls.Push("deploy")
        return 0
    }
}

class RabbitSettingsApplicationWorkflowProbe {
    fail_create := false

    __New(calls) {
        this.calls := calls
    }

    CreateApplicationSettingsModel() {
        if this.fail_create {
            throw Error("rebind failed")
        }
        this.calls.Push("create_application")
        return RabbitSettingsApplicationModelProbe(this.calls)
    }

    UpdateWorkspace(report_errors := false) {
        this.calls.Push("deploy")
        return 0
    }
}

class RabbitSettingsCombinedWorkflowProbe {
    fail_application := false

    __New(calls) {
        this.calls := calls
    }

    CreateUIStyleSettings() {
        this.calls.Push("create_style")
        return RabbitSettingsAppearanceModelProbe(this.calls)
    }

    CreateSwitcherSettingsModel() {
        this.calls.Push("create_model")
        return RabbitSettingsSwitcherModelProbe(this.calls)
    }

    CreateBehaviorSettingsModel() {
        this.calls.Push("create_behavior")
        return RabbitSettingsBehaviorModelProbe(this.calls)
    }

    ReadCandidateLabels() {
        this.calls.Push("read_labels")
        if HasProp(this, "fresh_labels") {
            return ["fresh"]
        }
        return ["①", "②", "③", "④", "⑤"]
    }

    CreateApplicationSettingsModel() {
        if this.fail_application {
            throw Error("application model unavailable")
        }
        this.calls.Push("create_application")
        return RabbitSettingsApplicationModelProbe(this.calls)
    }

    UpdateWorkspace(report_errors := false) {
        this.calls.Push("deploy")
        return 0
    }
}

class RabbitSettingsInstallWorkflowProbe {
    __New(calls, deploy_result := 0) {
        this.calls := calls
        this.deploy_result := deploy_result
    }

    CreateSwitcherSettingsModel() {
        this.calls.Push("create_model")
        return RabbitSettingsSwitcherModelProbe(this.calls)
    }

    Deploy(plan, report_errors := false) {
        local operation := plan.full_workspace_required ? "workspace" : "config"
        if plan.rabbit_config_changed {
            operation .= "+rabbit"
        }
        this.calls.Push("deploy:" . operation)
        return this.deploy_result
    }

    UpdateWorkspace(report_errors := false) {
        this.calls.Push("deploy")
        return this.deploy_result
    }
}

class RabbitSettingsDictionaryWorkflowProbe {
    fail_population := false

    __New(calls) {
        this.calls := calls
    }

    CreateDictionarySettingsModel() {
        this.calls.Push("create_dictionary")
        local model := RabbitSettingsDictionaryModelProbe(this.calls)
        if this.fail_population {
            model.dictionaries := 0
        }
        return model
    }
}

class RabbitSettingsDictionaryModelProbe {
    __New(calls) {
        this.calls := calls
        this.dictionaries := ["rabbit", "luna"]
    }

    Dispose() {
        this.calls.Push("dispose_dictionary")
    }
}

class RabbitSettingsApplicationModelProbe {
    __New(calls) {
        this.calls := calls
        this.rules := Map("cmd.exe", Map("ascii_mode", true))
        this.send_by_clipboard_length := 8
    }

    Save(changes) {
        local change, process_name
        for process_name, change in changes {
            this.calls.Push(
                "save_application:" . process_name . ":" . (change["ascii_mode"] = "" ? "reset" : change["ascii_mode"])
            )
        }
        return true
    }

    Load() {
        this.calls.Push("load_application")
        return true
    }

    Dispose() {
        this.calls.Push("dispose_application")
    }
}

class RabbitSettingsBehaviorModelProbe {
    __New(calls) {
        this.calls := calls
        this.language := "auto"
        this.show_tips := true
        this.show_tips_time := 1200
        this.suspend_hotkey := ""
        this.send_by_clipboard_length := 8
        this.global_ascii := false
        this.fix_candidate_box := false
        this.bypass_password_fields := true
        this.good_old_caps_lock := true
        this.switch_key := Map(
            "Shift_L", "inline_ascii",
            "Shift_R", "commit_text",
            "Control_L", "noop",
            "Control_R", "noop",
            "Caps_Lock", "clear",
            "Eisu_toggle", "clear"
        )
        this.page_size := 5
        this.alternative_select_labels := []
        this.alternative_select_keys := ""
        this.page_down_cycle := false
        this.bindings := [Map("accept", "Control+p", "send", "Up", "when", "composing")]
        this.punctuator_maps := Map(
            RabbitPunctuatorMap.FULL_SHAPE_PATH, Map("(", Map("pair", ["（", "）"])),
            RabbitPunctuatorMap.HALF_SHAPE_PATH, Map(")", ")"),
            RabbitPunctuatorMap.SYMBOLS_PATH, Map("...", ["…", "..."])
        )
        this.punctuator_use_space := false
        this.punctuator_digit_separators := ".:"
        this.punctuator_digit_separator_action := "forward"
        this.recognizer_use_space := false
        this.recognizer_patterns := Map("email", "email pattern", "url", "url pattern")
    }

    Load() {
        this.calls.Push("load_behavior")
        return true
    }

    GetBindings() {
        return RabbitConfigValue.Clone(this.bindings)
    }

    GetPunctuatorMaps() {
        return RabbitConfigValue.Clone(this.punctuator_maps)
    }

    GetRecognizerPatterns() {
        return RabbitConfigValue.Clone(this.recognizer_patterns)
    }

    GetDeploymentPlan(values) {
        return RabbitDeploymentPlan.RabbitConfig()
    }

    Save(values) {
        this.saved_language := values.language
        this.calls.Push("save_behavior:" . values.show_tips . ":" . values.global_ascii)
        return true
    }

    Dispose() {
        this.calls.Push("dispose_behavior")
    }
}

class RabbitSettingsAppearanceModelProbe {
    __New(calls) {
        this.calls := calls
        this.last_values := Map()
    }

    GetActiveColorScheme() {
        return "theme_a"
    }

    GetCurrentStyle() {
        return RabbitUIStyleSnapshot(0, Map(
            "font_face", "Current Preview Font",
            "font_point", 23,
            "min_width", 420,
            "back_color", 0xff101010
        ))
    }

    ListColorSchemes() {
        return [
            RabbitColorScheme(
                "theme_a",
                Map("name", "主题 A", "author", "甲", "color_format", "argb", "back_color", "0xff101010"),
                "builtin"
            ),
            RabbitColorScheme(
                "theme_b",
                Map("name", "主题 B", "author", "乙", "color_format", "argb", "back_color", "0xff202020"),
                "builtin"
            ),
        ]
    }

    SelectColorScheme(color_scheme_id) {
        this.calls.Push("select:" . color_scheme_id)
        return true
    }

    SetStyleValues(values) {
        this.last_values := values
    }

    UpsertColorScheme(color_scheme) {
        this.calls.Push("upsert:" . color_scheme.color_scheme_id)
    }

    DeleteColorScheme(color_scheme_id) {
        this.calls.Push("delete:" . color_scheme_id)
    }

    Save() {
        this.calls.Push("save_style")
        return true
    }

    Dispose() {
        this.calls.Push("dispose_style")
    }
}

class RabbitSettingsColorSchemeDialogProbe {
    static last_color_scheme := 0

    __New(owner, color_scheme, mode, preview, labels, preview_style_overrides, id_validator, dark_mode_reader) {
        RabbitSettingsColorSchemeDialogProbe.last_color_scheme := color_scheme
        this.result := color_scheme
    }

    ShowModal() {
        return this.result
    }

    Dispose() {
    }
}

class RabbitSettingsCancelingColorSchemeDialogProbe {
    static last_preview_style_overrides := 0

    __New(owner, color_scheme, mode, preview, labels, preview_style_overrides, id_validator, dark_mode_reader) {
        RabbitSettingsCancelingColorSchemeDialogProbe.last_preview_style_overrides := preview_style_overrides
    }

    ShowModal() {
        return 0
    }

    Dispose() {
    }
}

class RabbitSettingsAdvancedFontDialogProbe {
    static last_values := 0

    __New(owner, values, installed_fonts, dark_mode_reader) {
        RabbitSettingsAdvancedFontDialogProbe.last_values := values
        this.result := values.Clone()
        this.result["font_face"] := "Segoe UI Emoji:1f300:1faff, Microsoft YaHei UI"
    }

    ShowModal() {
        return this.result
    }

    Dispose() {
    }
}

TestSettingsHotkeyRecorder() {
    local window := RabbitSettingsWindow(RabbitSettingsBehaviorWorkflowProbe([]))
    try {
        window.SelectPage(3)
        local page := window.behavior_page, recorder := page.suspend_hotkey
        AssertTrue(recorder.record.Visible && !recorder.tag.remove.Visible, "Empty shortcut actions are incorrect.")
        AssertTrue(recorder.edit.Type = "Edit" && recorder.edit.Visible && !recorder.edit.Enabled,
            "The toggle shortcut can be typed manually.")
        AssertEqual("未设置", recorder.edit.Value, "An empty shortcut should have a placeholder.")
        recorder.Value := "future+CustomKey"
        AssertEqual("future+CustomKey", page.GetValues().suspend_hotkey, "Unknown shortcut was rewritten.")
        AssertTrue(!page.dirty, "Loading a shortcut dirtied the draft.")
        recorder.Commit("Control+Alt+k")
        AssertTrue(page.dirty && recorder.tag.remove.Visible && !recorder.edit.Visible, "The tag was not shown.")
        AssertTrue(recorder.tag.button.Text == "Control+Alt+k", "The recorded shortcut differs from the draft.")
        AssertEqual("×", recorder.tag.remove.Text, "The remove button is not part of the shortcut.")
        recorder.BeginPreview()
        AssertTrue(recorder.edit.Visible && !recorder.tag.button.Visible, "The preview overlaps the saved key.")
        AssertEqual(RabbitI18n.Text("controls.hotkey_prompt"), recorder.edit.Value, "Recording prompt is missing.")
        recorder.Preview("Control+Alt+k")
        AssertTrue(recorder.edit.Value == "Control+Alt+k", "The preview changed the Rime expression.")
        recorder.Preview("", "controls.hotkey_modifier")
        AssertEqual(RabbitI18n.Text("controls.hotkey_modifier"), recorder.edit.Value, "Error did not replace prompt.")
        recorder.Refresh()
        AssertEqual("Control+Alt+k", page.GetValues().suspend_hotkey, "Display formatting leaked into YAML.")
        page.SelectTab(2)
        AssertTrue(!recorder.record.Visible && !recorder.tag.button.Visible, "Recorder leaked onto another tab.")
        page.SelectTab(1)
        AssertTrue(recorder.tag.button.Visible && recorder.tag.remove.Visible, "Missing tag after return.")
        recorder.Commit("")
        AssertTrue(!recorder.tag.remove.Visible && page.GetValues().suspend_hotkey = "", "Remove did not clear.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowDefaultBehaviorControls() {
    static LB_GETCOUNT := 0x018B
    local calls := []
    local window := RabbitSettingsWindow(RabbitSettingsBehaviorWorkflowProbe(calls))
    try {
        AssertTrue(window.SelectPage(3), "The settings window rejected the behavior page.")
        window.behavior_page.tabs.Choose(3)
        window.behavior_page.OnTabChanged()
        AssertEqual(5, window.behavior_page.menu_page_size.Value, "The behavior page showed the wrong page size.")
        AssertEqual(1, window.behavior_page.binding_list.GetCount(), "The behavior page showed the wrong binding count.")
        AssertEqual("5", RabbitSettingsEditCue(window.behavior_page.menu_page_size), "The page-size placeholder was wrong.")
        AssertEqual(0, SendMessage(LB_GETCOUNT, 0, 0, window.behavior_page.menu_labels.Hwnd),
            "The candidate-label list showed unexpected entries.")
        window.behavior_page.tabs.Choose(2)
        window.behavior_page.OnTabChanged()
        AssertTrue(window.behavior_page.binding_list.Visible, "The key-binding tab did not show the binding list.")
        AssertTrue(!window.behavior_page.menu_page_size.Visible, "The key-binding tab left general controls visible.")
        window.behavior_page.tabs.Choose(3)
        window.behavior_page.OnTabChanged()
        window.behavior_page.menu_page_size.Value := 7
        window.behavior_page.menu_labels_values := ["①", "②"]
        window.behavior_page.RefreshMenuLabels(2)
        window.behavior_page.menu_alternative_select_keys.Value := "asdfg"
        window.behavior_page.menu_page_down_cycle.Value := true
        window.behavior_page.suspend_hotkey.Value := "Control+Shift+F12"
        window.behavior_page.clipboard_mode.Choose(2)
        window.behavior_page.OnClipboardModeChanged()
        local values := window.behavior_page.GetValues()
        AssertEqual(7, values.page_size, "The behavior page returned the wrong page size.")
        AssertEqual(
            2,
            values.alternative_select_labels.Length,
            "The behavior page parsed candidate labels incorrectly."
        )
        AssertEqual("asdfg", values.alternative_select_keys,
            "The behavior page returned the wrong candidate selection keys.")
        AssertTrue(values.page_down_cycle, "The behavior page returned the wrong page-cycle value.")
        AssertEqual("inline_ascii", values.switch_key["Shift_L"], "The behavior page returned the wrong switch action.")
        AssertTrue(values.good_old_caps_lock, "The behavior page returned the wrong Caps Lock compatibility value.")
        AssertTrue(
            window.behavior_page.SwitchActionIndex("set_ascii_mode", window.behavior_page.ascii_switch_controls["Shift_L"].values),
            "A regular switch key did not offer the set-ASCII action."
        )
        AssertTrue(
            window.behavior_page.SwitchActionIndex("unset_ascii_mode", window.behavior_page.ascii_switch_controls["Shift_R"].values),
            "A regular switch key did not offer the unset-ASCII action."
        )
        AssertEqual(
            0,
            window.behavior_page.SwitchActionIndex("set_ascii_mode", window.behavior_page.ascii_switch_controls["Caps_Lock"].values),
            "Caps Lock offered an action that librime coerces to clear."
        )
        window.behavior_page.SelectAsciiSwitchAction(window.behavior_page.ascii_switch_controls["Shift_L"], "future_action")
        values := window.behavior_page.GetValues()
        AssertEqual(
            "future_action",
            values.switch_key["Shift_L"],
            "The behavior page replaced an unknown switch action."
        )
        window.behavior_page.ascii_switch_controls["Caps_Lock"].dropdown.Choose(1)
        window.behavior_page.OnAsciiSwitchChanged("Caps_Lock")
        AssertTrue(
            !window.behavior_page.good_old_caps_lock.Enabled,
            "Disabling the Caps Lock switch left its compatibility option enabled."
        )
        AssertEqual(
            "Control+Shift+F12",
            values.suspend_hotkey,
            "The behavior page returned the wrong suspend hotkey."
        )
        AssertEqual(0, values.send_by_clipboard_length, "The always-use clipboard mode was encoded incorrectly.")
        AssertTrue(!window.behavior_page.clipboard_length.Enabled, "The always-use mode left the threshold enabled.")
        window.behavior_page.menu_page_size.Value := ""
        window.behavior_page.menu_labels_values := []
        window.behavior_page.RefreshMenuLabels()
        window.behavior_page.menu_alternative_select_keys.Value := ""
        window.behavior_page.menu_page_down_cycle.Value := false
        values := window.behavior_page.GetValues()
        AssertEqual(5, values.page_size, "An empty page size did not use its placeholder value.")
        AssertEqual(0, values.alternative_select_labels.Length, "An empty label field created custom labels.")
        AssertEqual("", values.alternative_select_keys, "An empty selection-key field did not remain empty.")
    } finally {
        window.Dispose()
    }
}

AssertInvalidBehaviorDraft(page, message) {
    try {
        page.GetValues()
    } catch ValueError {
        return
    }
    throw Error(message)
}

TestSettingsWindowMenuControls() {
    static LB_GETCOUNT := 0x018B
    local calls := [], values, window := RabbitSettingsWindow(RabbitSettingsBehaviorWorkflowProbe(calls))
    try {
        AssertTrue(window.SelectPage(3), "The settings window rejected the behavior page.")
        window.behavior_page.tabs.Choose(3)
        window.behavior_page.OnTabChanged()
        AssertTrue(window.behavior_page.menu_group.Visible, "The menu settings group stayed hidden.")
        AssertTrue(window.behavior_page.menu_alternative_select_keys.Visible, "The candidate selection-key control stayed hidden.")
        AssertEqual(
            "1234567890",
            RabbitSettingsEditCue(window.behavior_page.menu_alternative_select_keys),
            "The empty selection-key field did not show its cue."
        )
        AssertEqual("循环翻页", window.behavior_page.menu_page_down_cycle.Text, "The page-cycle label changed unexpectedly.")
        AssertTrue(!window.behavior_page.menu_page_down_cycle.Value, "The page-cycle control showed the wrong default.")
        window.behavior_page.menu_labels_values := ["①", "②", "③"]
        window.behavior_page.RefreshMenuLabels(2)
        AssertEqual(3, SendMessage(LB_GETCOUNT, 0, 0, window.behavior_page.menu_labels.Hwnd),
            "The candidate-label list showed the wrong item count.")
        AssertTrue(window.behavior_page.MoveMenuLabel(-1), "The candidate-label list could not move an item upward.")
        AssertEqual("②", window.behavior_page.menu_labels_values[1], "The candidate-label list changed order incorrectly.")
        AssertTrue(window.behavior_page.DeleteMenuLabel(), "The candidate-label list could not delete an item.")
        AssertEqual(2, window.behavior_page.menu_labels_values.Length, "The candidate-label list did not delete one item.")
        AssertTrue(window.behavior_page.RestoreMenuLabels(), "The candidate-label list could not stage a reset.")
        AssertTrue(window.behavior_page.menu_labels_reset, "The candidate-label reset was not staged.")
        AssertTrue(
            InStr(window.behavior_page.menu_help.Value, "保存后") = 1,
            "The candidate-label reset did not update its pending status."
        )

        window.behavior_page.menu_alternative_select_keys.Value := "aa"
        AssertInvalidBehaviorDraft(window.behavior_page,
            "The menu control accepted duplicate candidate selection keys."
        )
        window.behavior_page.menu_alternative_select_keys.Value := "asdfg"
        window.behavior_page.menu_page_down_cycle.Value := true
        values := window.behavior_page.GetValues()
        AssertEqual("asdfg", values.alternative_select_keys, "The menu control returned the wrong selection keys.")
        AssertTrue(values.page_down_cycle, "The menu control returned the wrong page-cycle value.")
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowPunctuatorControls() {
    local calls := [], values, action_label_x, action_label_width, action_dropdown_x, action_dropdown_width
    local window := RabbitSettingsWindow(RabbitSettingsBehaviorWorkflowProbe(calls))
    try {
        AssertTrue(window.SelectPage(3), "The settings window rejected the behavior page.")
        window.behavior_page.tabs.Choose(4)
        window.behavior_page.OnTabChanged()
        AssertTrue(!HasProp(window.behavior_page, "punctuator_help"), "The punctuation tab retained its ownership hint.")
        AssertTrue(
            !HasProp(window.behavior_page.punctuator_control_map[RabbitPunctuatorMap.FULL_SHAPE_PATH], "hint"),
            "The full-shape punctuation card retained its ownership hint."
        )
        AssertTrue(
            window.behavior_page.punctuator_control_map[RabbitPunctuatorMap.FULL_SHAPE_PATH].edit.Visible,
            "The full-shape punctuation editor stayed hidden."
        )
        AssertEqual(
            "1 个映射项",
            window.behavior_page.punctuator_control_map[RabbitPunctuatorMap.FULL_SHAPE_PATH].summary.Value,
            "The native punctuation editor did not summarize its map."
        )
        AssertTrue(
            window.behavior_page.RestorePunctuatorMap(RabbitPunctuatorMap.FULL_SHAPE_PATH),
            "The native punctuation editor could not stage a reset."
        )
        AssertEqual("空格标点", window.behavior_page.punctuator_use_space.Text,
            "The punctuation space setting label is unclear.")
        AssertEqual("default · punctuator/use_space", RabbitConfigToolTip.GetText(window.behavior_page.punctuator_use_space),
            "The punctuation space setting did not expose its configuration path.")
        AssertTrue(!window.behavior_page.punctuator_use_space.Value, "The punctuation spacing control showed the wrong value.")
        AssertEqual(".:", window.behavior_page.punctuator_digit_separators.Value,
            "The digit separator control showed the wrong value.")
        AssertEqual(1, window.behavior_page.punctuator_digit_separator_action.Value,
            "The digit separator action did not default to forward.")
        window.behavior_page.punctuator_digit_separator_action_label.GetPos(
            &action_label_x, , &action_label_width
        )
        window.behavior_page.punctuator_digit_separator_action.GetPos(
            &action_dropdown_x, , &action_dropdown_width
        )
        AssertTrue(action_label_width >= 110, "The digit separator action label remained too narrow.")
        AssertEqual(action_label_x + action_label_width + 6, action_dropdown_x,
            "The digit separator action label overlapped its dropdown.")
        AssertEqual(110, action_dropdown_width, "The digit separator action dropdown changed width.")
        window.behavior_page.punctuator_digit_separator_action.Choose(2)
        values := window.behavior_page.GetValues()
        AssertEqual("commit", values.punctuator_digit_separator_action,
            "The digit separator action dropdown returned the wrong value.")
        window.behavior_page.punctuator_digit_separators.Value := "a"
        AssertInvalidBehaviorDraft(window.behavior_page,
            "The native digit separator control accepted a non-punctuation value.")
        AssertTrue(
            values.punctuator_reset_fields.Has(RabbitPunctuatorMap.FULL_SHAPE_PATH),
            "The native punctuation reset did not reach the behavior values."
        )
    } finally {
        window.Dispose()
    }
}

TestSettingsWindowRecognizerControls() {
    local calls := [], pattern_card_height, punctuator_card_height, values
    local window := RabbitSettingsWindow(RabbitSettingsBehaviorWorkflowProbe(calls))
    try {
        AssertTrue(window.SelectPage(3), "The settings window rejected the behavior page.")
        window.behavior_page.tabs.Choose(5)
        window.behavior_page.OnTabChanged()
        AssertTrue(window.behavior_page.recognizer_use_space.Visible, "The recognizer spacing control stayed hidden.")
        window.behavior_page.recognizer_control_map.patterns.group.GetPos(, , , &pattern_card_height)
        window.behavior_page.punctuator_control_map[RabbitPunctuatorMap.FULL_SHAPE_PATH].group.GetPos(, , , &punctuator_card_height)
        AssertEqual(punctuator_card_height, pattern_card_height,
            "The recognizer-pattern card did not match the punctuation-map card height.")
        AssertEqual("识别空格", window.behavior_page.recognizer_use_space.Text,
            "The recognizer space setting label is unclear.")
        AssertEqual("default · recognizer/use_space", RabbitConfigToolTip.GetText(window.behavior_page.recognizer_use_space),
            "The recognizer space setting did not expose its configuration path.")
        AssertTrue(window.behavior_page.recognizer_control_map.patterns.edit.Visible,
            "The recognizer pattern editor stayed hidden.")
        AssertEqual(
            "2 个模式",
            window.behavior_page.recognizer_control_map.patterns.summary.Value,
            "The recognizer editor did not summarize its patterns."
        )
        AssertTrue(window.behavior_page.RestoreRecognizerPatterns(), "The recognizer editor could not stage a reset.")
        values := window.behavior_page.GetValues()
        AssertTrue(values.recognizer_reset_fields.Has(RabbitRecognizerPatterns.PATH),
            "The recognizer reset did not reach behavior values.")
    } finally {
        window.Dispose()
    }
}

RabbitSettingsEditCue(ctrl) {
    static EM_GETCUEBANNER := 0x1502
    local buf := Buffer(256, 0)
    DllCall(
        "User32\SendMessageW",
        "Ptr",
        ctrl.Hwnd,
        "UInt",
        EM_GETCUEBANNER,
        "Ptr",
        buf.Ptr,
        "Ptr",
        buf.Size / 2,
        "Ptr"
    )
    return StrGet(buf, "UTF-16")
}

TestKeyBindingDialogPreservesUnknownFields() {
    local owner := Gui()
    local dialog := RabbitKeyBindingDialog(
        owner,
        Map("accept", "Control+p", "send", "Up", "when", "composing", "custom_field", "kept")
    )
    try {
        AssertEqual("send", dialog.action_key.Text, "The binding dialog selected the wrong action field.")
        dialog.action_value.Value := "Down"
        AssertTrue(dialog.SaveBinding(), "The binding dialog rejected a valid rule.")
        AssertEqual("Down", dialog.result["send"], "The binding dialog did not update the action value.")
        AssertEqual("kept", dialog.result["custom_field"], "The binding dialog dropped an unknown field.")
    } finally {
        try dialog.Dispose()
        owner.Destroy()
    }
}

TestKeyBindingDialogSupportsLibrimeValues() {
    local owner := Gui(), cases := [
        Map("accept", "F1", "when", "predicting", "set_option", "ascii_mode"),
        Map("accept", "F2", "when", "always", "unset_option", "ascii_mode")
    ]
    try {
        for binding in cases {
            local dialog := RabbitKeyBindingDialog(owner, binding)
            try {
                AssertTrue(
                    RabbitSettingsWindowTestContains(RabbitKeyBindingDialog.STANDARD_ACTIONS, binding.Has("set_option")
                        ? "set_option" : "unset_option"),
                    "The key binding dialog did not expose the librime action."
                )
                AssertEqual(binding["when"], dialog.when.Text, "The key binding dialog lost the librime condition.")
                AssertEqual(
                    binding.Has("set_option") ? "set_option" : "unset_option",
                    dialog.action_key.Text,
                    "The key binding dialog selected the wrong librime action."
                )
                AssertTrue(dialog.SaveBinding(), "The key binding dialog rejected a librime binding.")
                AssertEqual(binding["when"], dialog.result["when"], "The saved binding lost its condition.")
                AssertEqual(
                    binding.Has("set_option") ? binding["set_option"] : binding["unset_option"],
                    binding.Has("set_option") ? dialog.result["set_option"] : dialog.result["unset_option"],
                    "The saved binding lost its librime action value."
                )
            } finally {
                try dialog.Dispose()
            }
        }
    } finally {
        owner.Destroy()
    }
}

RabbitSettingsWindowTestContains(values, expected) {
    local value
    for value in values {
        if value = expected {
            return true
        }
    }
    return false
}

class RabbitSettingsFailingAppearancePreview {
    __New(ctrl) {
    }

    Render(style, select_labels := 0) {
        throw Error("preview probe failure")
    }

    Hide() {
    }

    Dispose() {
    }
}

class RabbitSettingsCapturingAppearancePreview {
    static last_labels := []
    static last_style := 0
    static render_count := 0

    __New(ctrl) {
        RabbitSettingsCapturingAppearancePreview.last_labels := []
        RabbitSettingsCapturingAppearancePreview.last_style := 0
        RabbitSettingsCapturingAppearancePreview.render_count := 0
    }

    Render(style, select_labels := 0) {
        RabbitSettingsCapturingAppearancePreview.render_count += 1
        RabbitSettingsCapturingAppearancePreview.last_style := style
        RabbitSettingsCapturingAppearancePreview.last_labels := select_labels is Array
            ? select_labels.Clone()
            : []
        return true
    }

    Hide() {
    }

    Dispose() {
    }
}

class RabbitSettingsSwitcherModelProbe {
    __New(calls) {
        this.calls := calls
        this.hotkeys := "Control+grave"
        this.caption := "〔方案选单〕"
        this.save_options := ["full_shape"]
        this.fold_options := true
        this.abbreviate_options := true
        this.option_list_prefix := ""
        this.option_list_suffix := ""
        this.option_list_separator := "／"
        this.fix_schema_list_order := false
        this.items := [
            { id: "schema_a", name: "方案 A", author: "", description: "A", selected: true },
            { id: "schema_b", name: "方案 B", author: "", description: "B", selected: false },
        ]
    }

    GetOptionItems(schema_ids) {
        return [{
            name: "full_shape",
            source: "方案 A",
            custom: false,
            selected: true,
        }]
    }

    GetDeploymentPlan(values, force_schema_selection := false) {
        return RabbitDeploymentPlan.Workspace()
    }

    Save(values, force_schema_selection := false) {
        if force_schema_selection {
            this.calls.Push("force_schema_selection")
        }
        this.calls.Push("save:" . values.schema_ids[1] . ":" . values.hotkeys)
        return true
    }

    Dispose() {
        this.calls.Push("dispose_model")
    }
}

class RabbitSettingsDarkThemeProbe {
    surfaces := Map()
    static Prepare() {
        return true
    }

    __New(window) {
        this.dark_mode_reader := (*) => true
    }

    RegisterMuted(controls*) {
    }

    RegisterSurface(controls*) {
        local control
        for control in controls {
            this.surfaces[control.Hwnd] := true
        }
    }

    Register() {
    }

    Apply() {
    }

    Dispose() {
    }
}

RunTest("failed deployment cancels pending language refresh", TestFailedLanguageDeployment.Bind())

TestFailedLanguageDeployment() {
    local window := RabbitSettingsWindow()
    try {
        window.workflow := RabbitLanguageDeployProbe()
        AssertEqual(0, window.UpdateWorkspace(), "Successful deployment result changed.")
        AssertTrue(window.deployment_pending, "Successful deployment did not request a locale check.")
        window.workflow.result := 1
        AssertEqual(1, window.UpdateWorkspace(), "Deployment failure result changed.")
        AssertTrue(!window.deployment_pending, "Failed deployment retained a locale refresh request.")
    } finally {
        window.Dispose()
    }
}

class RabbitLanguageDeployProbe {
    result := 0
    UpdateWorkspace(*) {
        return this.result
    }
}

RunTest("language refresh waits for the save callback to finish", TestLanguageRefreshAfterCallback.Bind())

TestLanguageRefreshAfterCallback() {
    local window := RabbitSettingsWindow(), completed := false, refreshed := false
    local hidden_windows := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    local deploy_callback := DeployForTest
    local timeout_callback := window.Dispose.Bind(window)
    try {
        window.workflow := RabbitLanguageDeployProbe()
        window.language_reload_callback := RefreshForTest
        SetTimer(deploy_callback, -1)
        SetTimer(timeout_callback, -2000)
        window.WaitClose()
        AssertTrue(refreshed, "The waiting settings session did not process a successful deployment.")
    } finally {
        SetTimer(deploy_callback, 0)
        SetTimer(timeout_callback, 0)
        window.Dispose()
        DetectHiddenWindows(hidden_windows)
    }

    DeployForTest() {
        window.UpdateWorkspace()
        Sleep(150)
        completed := true
    }

    RefreshForTest(current) {
        try {
            AssertTrue(completed, "Language refresh interrupted an active save callback.")
            refreshed := true
        } finally {
            current.Dispose()
        }
    }
}
