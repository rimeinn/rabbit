#Requires AutoHotkey v2.0
#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitSettingsWindow.ahk
#Include ..\..\Lib\RabbitUIStyleSettings.ahk
#Include ..\..\Lib\RabbitWindowTheme.ahk
#Include ..\..\Lib\RabbitConfigToolTip.ahk

RunTest("appearance resolves presets once and retries failed reads", TestAppearanceLazyPresets)
RunTest("appearance creates only the requested style tab", TestAppearanceLazyTabs)
RunTest("opening a tab before startup loads only its controls", TestAppearanceEarlyTab)
RunTest("partial style drafts survive tab changes and save unvisited fields", TestAppearancePartialDraft)
RunTest("appearance groups contain their localized controls", TestAppearanceGroupBounds)
RunTest("floating preedit controls follow the enable switch", TestFloatingPreeditControlState)
RunTest("appearance drafts survive replacing the native model", TestAppearanceDraftRebind)
RunTest("each writable style field has one visible editor and matching hint", TestAppearanceFieldBindings)
RunTest("dark scheme headers stay aligned above the color list", TestAppearanceDarkHeaders)

TestAppearanceLazyPresets() {
    local window := RabbitSettingsWindow(RabbitAppearanceDraftWorkflow())
    local page := window.appearance_page, model := page.settings
    try {
        page.RenderPreview()
        page.RenderPreview()
        AssertEqual(1, model.reads, "The preview eagerly loaded other schemes or reloaded its own.")
        page.list.Modify(2, "Select Focus Vis")
        model.fail_next_read := true
        AssertTrue(!page.RenderPreview(), "A failed read returned a partial preset.")
        AssertEqual("Injected read failure", page.status.Value, "A read failure was hidden.")
        AssertTrue(!page.preview.enabled, "A failed preview left the old palette visible.")
        model.fail_next_read := true
        AssertTrue(!page.UseSelectedColorScheme() && !page.dirty, "An unreadable palette became active.")
        AssertTrue(page.RenderPreview(), "A failed preview did not retry.")
        AssertEqual("", page.status.Value, "A successful retry left the old error visible.")
        local scheme := page.ResolvePreset(2)
        AssertEqual("new", scheme.color_scheme_id, "Retry did not resolve the requested scheme.")
        AssertTrue(scheme = page.ResolvePreset(2), "The resolved scheme was not reused.")
        AssertEqual(4, model.reads, "A failed read poisoned the cache or triggered duplicate reads.")
        AssertTrue(!page.dirty, "Browsing schemes changed the draft.")
    } finally {
        window.Dispose()
    }
}

TestAppearanceLazyTabs() {
    local tab, window, page, control, index, hwnd
    for tab in [2, 3, 4] {
        window := RabbitSettingsWindow(RabbitAppearanceDraftWorkflow())
        page := window.appearance_page
        try {
            page.SelectTab(tab)
            for index, control in ["font", "layout_type", "preedit_type"] {
                AssertEqual(index + 1 = tab, HasProp(page, control), "Unexpected editor on first visit: " . control)
                if index + 1 = tab {
                    hwnd := page.%control%.Hwnd
                    page.SelectTab(1)
                    page.SelectTab(tab)
                    AssertEqual(hwnd, page.%control%.Hwnd, "Returning to a tab recreated the editor.")
                }
            }
            AssertTrue(!page.dirty, "Visiting a tab created a draft.")
        } finally {
            window.Dispose()
        }
    }
}

TestAppearanceEarlyTab() {
    local workflow := RabbitAppearanceDraftWorkflow()
    local window := RabbitSettingsWindow(workflow, , , , , , true)
    local page := window.appearance_page
    try {
        page.SelectTab(4)
        AssertTrue(!page.settings && !HasProp(page, "font"), "A tab bypassed deferred model loading.")
        window.LoadInitialPage()
        AssertEqual(13, page.preedit_margin_y.Value, "Deferred loading skipped a created editor.")
        AssertTrue(!page.dirty && !HasProp(page, "layout_type"), "Loading a draft created an unrelated editor.")
    } finally {
        window.Dispose()
    }
}

TestAppearancePartialDraft() {
    local workflow := RabbitAppearanceDraftWorkflow()
    local window := RabbitSettingsWindow(workflow)
    local page := window.appearance_page
    try {
        page.SelectTab(3)
        page.margin_x.Value := 42
        page.OnControlsChanged()
        page.margin_x.Value := ""
        page.SelectTab(2)
        AssertTrue(!window.ApplyAllPendingSettings() && !workflow.writes.Count,
            "An invalid value hidden on a previously visited tab bypassed preflight.")
        AssertEqual("", page.margin_x.Value, "Opening fonts overwrote a pending invalid margin.")
        page.margin_x.Value := 42
        page.font_point.Value := 23
        page.OnControlsChanged()
        AssertTrue(window.ApplyAllPendingSettings(), "Saving a draft with an unopened preedit tab failed.")
        AssertTrue(!HasProp(page, "preedit_type"), "Saving forced the preedit tab to load.")
        AssertEqual(42, workflow.writes["style/layout/margin_x"], "The layout change was lost.")
        AssertEqual(23, workflow.writes["style/font_point"], "The font change was lost.")
        AssertEqual(0, workflow.writes["style/layout/preedit_margin_x"], "An inherited margin became explicit.")
        AssertEqual(13, workflow.writes["style/layout/preedit_margin_y"], "An explicit margin was lost.")
        AssertEqual(0.83, workflow.writes["style/floating_preedit_opacity"], "An unopened opacity was rounded.")
    } finally {
        window.Dispose()
    }
}

TestAppearanceDarkHeaders() {
    local window := RabbitSettingsWindow(RabbitAppearanceDraftWorkflow(), , , , , RabbitAppearanceDarkTheme)
    local page := window.appearance_page, header, x, y, width, height, left, top
    try {
        AssertTrue(WinGetStyle("ahk_id " . page.list.Hwnd) & 0x4000, "Dark mode retained native column headers.")
        page.list.GetPos(&left, &top)
        for header in [page.current_header, page.name_header, page.id_header, page.source_header] {
            AssertTrue(header.Visible, "A replacement column header was hidden.")
            AssertEqual("surface", window.window_theme.roles[header.Hwnd], "A replacement header lost its theme.")
            header.GetPos(&x, &y, &width, &height)
            AssertEqual(left, x, "A replacement header did not align with the column.")
            AssertEqual(top, y + height, "The list did not reserve the replacement header height.")
            left += width
        }
        page.SelectTab(2)
        AssertTrue(!page.current_header.Visible && page.font.Visible, "Switching tabs retained a dark header.")
    } finally {
        window.Dispose()
    }
}

class RabbitAppearanceDarkTheme extends RabbitWindowThemeController {
    static Prepare() => true

    __New(window) {
        super.__New(window, (*) => true)
    }
}

TestAppearanceFieldBindings() {
    local window := RabbitSettingsWindow(RabbitAppearanceDraftWorkflow())
    local page := window.appearance_page, fields := UIStyleSettings.STYLE_FIELDS
    local editors := Map(), ctrl, tab, tip, paths, name, path
    try {
        for tab in [2, 3, 4] {
            page.SelectTab(tab)
            for ctrl in page.style_controls[tab] {
                AssertTrue(ctrl.Visible, "A control was grouped under the wrong tab: " . ctrl.Type)
                if ctrl.Type = "Text" || ctrl.Type = "Button" {
                    continue
                }
                tip := RabbitConfigToolTip.GetText(ctrl)
                AssertTrue(tip && !editors.Has(tip), "Missing or duplicate style field: " . tip)
                editors[tip] := ctrl
            }
        }
        AssertEqual(fields.names.Length, editors.Count, "The editor and persistence field counts differ.")
        for paths in [fields.strings, fields.integers, fields.booleans, fields.doubles] {
            for name, path in paths {
                AssertTrue(editors.Has(RabbitConfigToolTip.Format("rabbit", path)), "Missing editor for " . name)
            }
        }
        AssertEqual("rabbit · style/vertical_text_left_to_right", RabbitConfigToolTip.GetText(page.vertical_direction),
            "The vertical writing checkbox lost its alias.")
        AssertEqual("rabbit · style/floating_preedit_opacity", RabbitConfigToolTip.GetText(page.floating_opacity_label),
            "The floating opacity label lost its alias.")
    } finally {
        window.Dispose()
    }
}

TestAppearanceDraftRebind() {
    local workflow := RabbitAppearanceDraftWorkflow()
    local window := RabbitSettingsWindow(workflow)
    local page := window.appearance_page
    local preview := page.preview
    try {
        page.SelectTab(2)
        page.font_point.Value := 23
        page.OnControlsChanged()
        local cached := page.ResolvePreset(1)
        AssertTrue(cached.IsCustom(), "The initial catalog lost its custom origin.")
        page.settings.UpsertColorScheme(RabbitColorScheme.CreateDefault("added", "Draft"))
        page.settings.DeleteColorScheme("removed")
        AssertTrue(window.PrepareForMaintenance(), "The appearance model did not detach.")
        workflow.active := "new"
        workflow.fail_next_load := true
        window.ResumeAfterMaintenance(workflow, 0)
        AssertTrue(!page.settings && page.dirty, "A failed rebind left a model or discarded the draft.")
        page.SelectTab(3)
        AssertEqual(18, page.margin_x.Value, "A tab opened during rebind failure lost its loaded draft.")
        AssertTrue(page.EnsureSettings(), "The appearance model could not be rebound on retry.")
        AssertTrue(preview && page.preview = preview, "Rebinding replaced the preview instance.")
        AssertTrue(page.dirty && !page.selection_dirty, "Rebinding changed the draft selection state.")
        AssertEqual(23, page.font_point.Value, "Rebinding lost the pending font size.")
        AssertEqual(18, page.margin_x.Value, "Retry discarded the newly opened tab.")
        AssertEqual("new", page.light_scheme, "The page retained a stale unedited selection.")
        AssertEqual(1, page.SelectedSchemeIndex(), "Rebinding changed the browsed preset.")
        AssertTrue(!page.ResolvePreset(1).IsCustom(), "Rebinding retained a stale custom origin.")
        AssertTrue(!page.FindPreset("removed") && page.FindPreset("added"), "Rebinding lost catalog edits.")
        AssertEqual("Updated", page.presets[page.FindPreset("new")].name, "An unread listing stayed stale.")
        AssertTrue(window.ApplyAllPendingSettings(), "The rebound model could not save the draft.")
        AssertEqual("new", workflow.writes["style/color_scheme"], "Saving overwrote the new active scheme.")
        AssertTrue(!workflow.writes.Has("style/color_scheme_dark"), "An untouched dark selection was written.")
        AssertEqual(23, workflow.writes["style/font_point"], "The saved font size lost its draft value.")
        AssertTrue(InStr(workflow.writes["preset_color_schemes/added"], "Draft"), "A pending scheme was lost.")
        AssertEqual(0, workflow.writes["preset_color_schemes/removed"], "A pending deletion was lost.")

        page.UseSelectedColorScheme()
        workflow.writes.Clear()
        AssertTrue(window.PrepareForMaintenance(), "The edited selection did not detach.")
        window.ResumeAfterMaintenance(workflow, 0)
        AssertTrue(window.ApplyAllPendingSettings(), "The edited selection could not be saved.")
        AssertEqual("old", workflow.writes["style/color_scheme"], "Rebinding discarded an explicit selection.")
        AssertTrue(!workflow.writes.Has("preset_color_schemes/added"), "An accepted edit was replayed.")
    } finally {
        window.Dispose()
    }
}

class RabbitAppearanceDraftWorkflow {
    active := "old"
    writes := Map()
    fail_next_load := false

    CreateUIStyleSettings() {
        if this.fail_next_load {
            this.fail_next_load := false
            throw Error("Injected load failure")
        }
        return RabbitAppearanceDraftModel(this, this)
    }

    Deploy(*) => 0
    custom_settings_init(*) => 1
    custom_settings_destroy(*) => 0
    settings_get_config(*) => 1
    load_settings(*) => true
    save_settings(*) => true
    config_get_cstring(config, key) => key = "style/color_scheme" ? this.active : ""
    config_load_string(yaml) => yaml
    config_close(*) => 0

    customize_string(settings, path, value) {
        this.writes[path] := value
        return true
    }

    customize_int(args*) => this.customize_string(args*)
    customize_bool(args*) => this.customize_string(args*)
    customize_double(args*) => this.customize_string(args*)
    customize_item(args*) => this.customize_string(args*)
}

class RabbitAppearanceDraftModel extends UIStyleSettings {
    GetCurrentStyle() => RabbitUIStyleSnapshot(0, Map(
        "preedit_margin_y", 13, "margin_x", 18, "floating_preedit_opacity", 0.83
    ))

    ReadColorSchemeCatalog() {
        local refreshed := this.api.active = "new"
        return [
            RabbitColorSchemeInfo("old", "Old", "", refreshed ? "builtin" : "custom"),
            RabbitColorSchemeInfo("new", refreshed ? "Updated" : "New", "", "builtin"),
            RabbitColorSchemeInfo("removed", "Removed", "", "custom")
        ]
    }

    reads := 0
    fail_next_read := false

    ReadColorScheme(info) {
        this.reads++
        if this.fail_next_read {
            this.fail_next_read := false
            throw Error("Injected read failure")
        }
        return RabbitColorScheme(info.color_scheme_id, Map("name", info.name), info.origin)
    }
}

TestFloatingPreeditControlState() {
    local window := RabbitSettingsWindow(), name, enabled, index
    local names := ["floating_opacity", "floating_height", "preedit_margin_x", "preedit_margin_y",
        "preedit_border_width", "preedit_corner_radius", "preedit_round_corner"]
    try {
        window.appearance_page.tabs.Choose(4)
        window.appearance_page.OnTabChanged()
        for index, name in names {
            window.appearance_page.%name%.Value := index = 3 ? "" : index + 10
        }
        for enabled in [true, false, true] {
            window.appearance_page.floating_preedit.Value := enabled
            window.appearance_page.UpdateConditionalControls()
            window.appearance_page.tabs.Choose(2)
            window.appearance_page.OnTabChanged()
            AssertTrue(window.appearance_page.preedit_font.Enabled, "Shared preedit font was disabled.")
            window.appearance_page.tabs.Choose(4)
            window.appearance_page.OnTabChanged()
            AssertTrue(window.appearance_page.floating_preedit.Enabled, "The enable switch disabled itself.")
            for index, name in names {
                AssertEqual(enabled, window.appearance_page.%name%.Enabled, "Wrong input state: " . name)
                AssertEqual(enabled, window.appearance_page.%name . "_label"%.Enabled,
                    "Wrong label state: " . name)
                AssertEqual(index = 3 ? "" : index + 10, window.appearance_page.%name%.Value,
                    "Toggling floating preedit changed a stored value: " . name)
            }
            AssertEqual(enabled, window.appearance_page.preedit_hint.Enabled, "Wrong fallback hint state.")
        }
    } finally {
        window.Dispose()
    }
}

TestAppearanceGroupBounds() {
    local locale, window := 0, dialog := 0, field, controls, group, name, measure
    local x, y, w, h, gx, gy, gw, gh, text_width, label_x, label_width, edit_x, status_y
    try {
        for locale in ["zh-CN", "en-US", "ja-JP", "zh-HK", "zh-TW"] {
            RabbitI18n.Initialize(A_ScriptDir . "\..\..\Locales", locale)
            window := RabbitSettingsWindow()
            window.appearance_page.tabs.Choose(4)
            window.appearance_page.OnTabChanged()
            AssertTrue(window.appearance_page.floating_preedit.Visible,
                "Opening the preedit tab first did not initialize its controls.")
            AssertTrue(window.appearance_page.preedit_type.Visible,
                "Opening the preedit tab first did not show the preedit type control.")
            AssertTrue(!HasProp(window.appearance_page, "font"), "The preedit tab created typography controls.")
            window.appearance_page.tabs.Choose(2)
            window.appearance_page.OnTabChanged()
            AssertTrue(window.appearance_page.font.Visible, "The typography tab did not show fonts.")
            AssertTrue(!HasProp(window.appearance_page, "font_group")
                && !HasProp(window.appearance_page, "layout_group")
                && !HasProp(window.appearance_page, "preedit_group"), "Redundant tab groups remain.")
            for name in ["font", "preedit_font", "label_font", "comment_font", "label_format",
                "font_point", "label_font_point", "comment_font_point"] {
                controls := window.appearance_page.%name . "_label"%
                AssertTrue(controls.Visible, locale . ": font label is hidden: " . name)
                measure := window.AddText("Hidden", controls.Text)
                measure.GetPos(, , &text_width)
                controls.GetPos(&label_x, , &label_width)
                window.appearance_page.%name%.GetPos(&edit_x)
                AssertTrue(label_width >= text_width && label_x + label_width <= edit_x,
                    locale . ": font label is clipped or overlaps its input: " . name)
            }
            measure := window.AddText("Hidden", window.appearance_page.advanced_font.Text)
            measure.GetPos(, , &text_width)
            window.appearance_page.advanced_font.GetPos(&x, , &w)
            window.appearance_page.label_format.GetPos(&edit_x, , &label_width)
            AssertTrue(w >= text_width + 24 && edit_x + label_width + 12 <= x,
                locale . ": advanced font button lacks text space or overlaps the input.")
            AssertTrue(!window.appearance_page.floating_preedit.Visible,
                "The typography tab exposed floating preedit controls.")
            AssertTrue(!HasProp(window.appearance_page, "layout_type"), "The font tab created layout controls.")
            window.appearance_page.tabs.Choose(3)
            window.appearance_page.OnTabChanged()
            AssertTrue(window.appearance_page.layout_type.Visible, "The layout tab did not show its controls.")
            AssertTrue(!window.appearance_page.font.Visible, "The layout tab exposed font controls.")
            window.appearance_page.tabs.GetPos(&gx, &gy, &gw, &gh)
            window.appearance_page.shadow_radius.GetPos(&x, &y, &w, &h)
            AssertTrue(y + h + 8 <= gy + gh, "The layout group lacks bottom padding.")
            window.appearance_page.tabs.Choose(4)
            window.appearance_page.OnTabChanged()
            AssertTrue(window.GetPageWindowHeight() * 1.5 + 48 <= 1040,
                "The appearance window exceeds a 1080p work area at 150% scale.")
            window.appearance_page.tabs.GetPos(&gx, &gy, &gw, &gh)
            window.appearance_page.status.GetPos(, &status_y)
            AssertTrue(gy + gh < status_y, locale . ": preedit group overlaps the status line.")
            window.appearance_page.preedit_hint.GetPos(, &y, , &h)
            AssertTrue(y + h <= gy + gh, locale . ": fallback hint is outside the preedit group.")
            window.appearance_page.preedit_type.GetPos(&x, &y, &w, &h)
            AssertTrue(x >= gx && y >= gy && x + w <= gx + gw && y + h <= gy + gh,
                locale . ": preedit type control is outside its group.")
            window.appearance_page.preedit_type_label.GetPos(&label_x, , &label_width)
            measure := window.AddText("Hidden", window.appearance_page.preedit_type_label.Text)
            measure.GetPos(, , &text_width)
            AssertTrue(text_width <= label_width && label_x + label_width <= x,
                locale . ": clipped preedit type label.")
            for name in ["preedit_margin_x", "preedit_margin_y", "preedit_border_width",
                "preedit_corner_radius", "preedit_round_corner", "floating_opacity", "floating_height"] {
                controls := window.appearance_page.%name%
                controls.GetPos(&x, &y, &w, &h)
                AssertTrue(x >= gx && y >= gy && x + w <= gx + gw && y + h <= gy + gh,
                    locale . ": preedit field outside its group: " . name)
                controls := window.appearance_page.%name . "_label"%
                controls.GetPos(&label_x, , &label_width)
                measure := window.AddText("Hidden", controls.Text)
                measure.GetPos(, , &text_width)
                AssertTrue(text_width <= label_width && label_x + label_width <= x,
                    locale . ": clipped preedit label: " . name)
            }
            dialog := RabbitColorSchemeDialog(window, RabbitColorScheme.CreateDefault("test", "Test"))
            for field in RabbitColorScheme.EDITABLE_COLOR_FIELDS {
                group := field.group = "window" ? dialog.window_group : dialog.candidate_group
                group.GetPos(&gx, &gy, &gw, &gh)
                controls := dialog.color_controls[field.key]
                controls.edit.GetPos(&x, &y, &w, &h)
                AssertTrue(x >= gx && y >= gy && x + w <= gx + gw && y + h <= gy + gh,
                    locale . ": color field outside its group: " . field.key)
                controls.label.GetPos(&label_x, , &label_width)
                measure := dialog.AddText("Hidden", controls.label.Text)
                measure.GetPos(, , &text_width)
                controls.swatch.GetPos(&edit_x)
                AssertTrue(text_width <= label_width && label_x + label_width <= edit_x,
                    locale . ": clipped color label: " . field.key)
            }
            for field in RabbitColorScheme.EDITABLE_COLOR_FIELDS {
                if field.key = "hilited_back_color" {
                    AssertEqual("window", field.group,
                        "The highlighted preedit background belongs to the window group.")
                }
            }
            dialog.Dispose()
            dialog := 0
            window.Dispose()
            window := 0
        }
    } finally {
        if dialog {
            dialog.Dispose()
        }
        if window {
            window.Dispose()
        }
        RabbitI18n.Initialize(A_ScriptDir . "\..\..\Locales", "zh-CN")
    }
}
