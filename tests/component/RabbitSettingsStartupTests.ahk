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

#Requires AutoHotkey v2.0
#SingleInstance Off

#Include ..\..\Lib\RabbitSettingsWindow.ahk
#Include ..\support\RabbitTestCommon.ahk
#Include ..\support\RabbitPerformance.ahk

RunTest("settings window reaches first show before loading config", TestSettingsStartupFirstShow.Bind())
ExitApp()

TestSettingsStartupFirstShow() {
    ; Native GUI creation varies with desktop load. Treat time as a gross regression guard;
    ; config ordering and the deterministic control count provide the tighter checks.
    static FIRST_SHOW_GOLDEN_MS := 1000
    static INITIAL_CONTROL_GOLDEN := 30
    ; The lazy typesetting tab takes about 60-160 ms locally; the former eager font lists took about 300 ms.
    static TYPESETTING_LOAD_GOLDEN_MS := 200
    local calls := []
    local control_count := 0
    local construction_elapsed, elapsed, show_elapsed, show_start, start
    local typesetting_elapsed
    local window := 0
    RabbitSettingsStartupPreview.render_count := 0
    start := A_TickCount
    window := RabbitSettingsWindow(
        RabbitSettingsStartupWorkflow(calls),
        RabbitSettingsStartupPreview,
        0,
        "",
        false,
        RabbitWindowThemeController,
        true
    )
    construction_elapsed := A_TickCount - start
    try {
        for hwnd, control in window {
            control_count += 1
        }
        show_start := A_TickCount
        window.Show("Center")
        show_elapsed := A_TickCount - show_start
        elapsed := A_TickCount - start
        AssertTrue(
            elapsed <= FIRST_SHOW_GOLDEN_MS,
            Format("First show took {} ms; golden is {} ms.", elapsed, FIRST_SHOW_GOLDEN_MS)
        )
        AssertTrue(
            control_count <= INITIAL_CONTROL_GOLDEN,
            Format("First show created {} controls; golden is {}.", control_count, INITIAL_CONTROL_GOLDEN)
        )
        AssertEqual(0, calls.Length, "The settings window loaded config before its first show returned.")
        WaitForSettingsStartup(calls)
        AssertEqual("load_start,load_end,read_labels", JoinSettingsStartupCalls(calls),
            "The deferred settings load ran in the wrong order.")
        AssertEqual(1, RabbitSettingsStartupPreview.render_count,
            "The deferred startup rendered the preview more than once.")
        typesetting_elapsed := MeasureTypesettingLoad(window)
        ExerciseLazySettingsPages(window)
        CheckNavigationWork(window)
        if EnvGet("RABBIT_PERF") = "1" {
            MeasureSettingsNavigation(window)
        }
        FileAppend Format(
            "METRIC: first_show_ms={} construction_ms={} show_ms={} initial_controls={} "
                . "typesetting_load_ms={}`n",
            elapsed,
            construction_elapsed,
            show_elapsed,
            control_count,
            typesetting_elapsed
        ), "*"
        AssertTrue(
            typesetting_elapsed <= TYPESETTING_LOAD_GOLDEN_MS,
            Format(
                "Typesetting load took {} ms; golden is {} ms.",
                typesetting_elapsed,
                TYPESETTING_LOAD_GOLDEN_MS
            )
        )
    } finally {
        if window {
            window.Dispose()
        }
    }
}

CheckNavigationWork(window) {
    local layouts := 0, visibility_writes := 0
    local layout := window.LayoutSharedControls, set_visible := window.appearance_page.SetVisible
    window.SelectPage(4)
    window.DefineProp("LayoutSharedControls", {Call: CountLayout})
    window.appearance_page.DefineProp("SetVisible", {Call: CountVisibility})
    try {
        window.SelectPage(6)
        window.SelectPage(6)
        window.SelectPage(4)
        AssertEqual(0, layouts, "Equal-height navigation moved shared controls.")
        AssertEqual(0, visibility_writes, "Navigation updated an unrelated hidden page.")
        AssertTrue(window.application_page.process.Visible && !window.maintenance_group.Visible,
            "Navigation left the previous page visible.")
    } finally {
        window.DeleteProp("LayoutSharedControls")
        window.appearance_page.DeleteProp("SetVisible")
    }

    CountLayout(sender, height) {
        layouts++
        layout.Call(sender, height)
    }

    CountVisibility(sender, visible) {
        visibility_writes++
        set_visible.Call(sender, visible)
    }
}

MeasureSettingsNavigation(window) {
    ; Materialize all controls before timing the same navigation sequence.
    window.SelectPage(1)
    for tab in [2, 3, 4, 1] {
        window.appearance_page.SelectTab(tab)
    }
    window.SelectPage(4)
    RabbitPerformance.Measure("settings_equal_height_roundtrip", SwitchCompactPages.Bind(window), 30, 2)
    AssertTrue(window.selected_page = 4 && window.application_page.process.Visible,
        "Navigation timed a hidden or incorrect destination.")
    window.SelectPage(2)
    RabbitPerformance.Measure("settings_switcher_reselect", window.SelectPage.Bind(window, 2), 30, 2)
}

SwitchCompactPages(window) {
    window.SelectPage(6)
    window.SelectPage(4)
}

ExerciseLazySettingsPages(window) {
    for index in [2, 3, 4, 5, 6, 7, 1] {
        AssertTrue(window.SelectPage(index), "The GUI smoke test could not open page " . index . ".")
        Sleep(20)
    }
    AssertTrue(window.SelectPage(2), "The GUI smoke test could not reopen the input-schemes page.")
    window.switcher_page.tabs.Choose(3)
    window.switcher_page.OnTabChanged()
    AssertTrue(window.depot_tab.settings && window.depot_tab.url_edit.Visible
        && window.depot_tab.open_button.Visible,
        "The GUI smoke test did not reveal the lazy third downloader tab.")
    window.switcher_page.tabs.Choose(1)
    window.switcher_page.OnTabChanged()
    AssertTrue(!window.depot_tab.url_edit.Visible,
        "The GUI smoke test left downloader controls visible on the schemes tab.")
}

MeasureTypesettingLoad(window) {
    local typesetting_elapsed, typesetting_started_at
    window.appearance_page.tabs.Choose(2)
    typesetting_started_at := A_TickCount
    window.appearance_page.OnTabChanged()
    typesetting_elapsed := A_TickCount - typesetting_started_at
    AssertTrue(window.appearance_page.font.Visible,
        "The GUI smoke test did not show the lazy typesetting controls.")
    return typesetting_elapsed
}

WaitForSettingsStartup(calls) {
    local deadline := A_TickCount + 2000
    while calls.Length < 3 && A_TickCount < deadline {
        Sleep(20)
    }
    AssertEqual(3, calls.Length, "The deferred settings load did not finish before its timeout.")
}

JoinSettingsStartupCalls(calls) {
    local result := ""
    for call in calls {
        result .= (result ? "," : "") . call
    }
    return result
}

class RabbitSettingsStartupWorkflow {
    __New(calls) {
        this.calls := calls
    }

    CreateUIStyleSettings() {
        this.calls.Push("load_start")
        Sleep(250)
        this.calls.Push("load_end")
        return RabbitSettingsStartupStyleSettings()
    }

    ReadCandidateLabels() {
        this.calls.Push("read_labels")
        return ["1", "2", "3", "4", "5"]
    }

    CreateRimeDepotSettings() {
        return RabbitRimeDepotSettings()
    }
}

class RabbitSettingsStartupStyleSettings {
    GetActiveColorScheme() {
        return "startup"
    }

    GetActiveColorSchemeDark() {
        return ""
    }

    GetCurrentStyle() {
        return RabbitUIStyleSnapshot()
    }

    GetPresetColorSchemes() {
        return [RabbitColorScheme.CreateDefault("startup", "Startup")]
    }

    Dispose() {
    }
}

class RabbitSettingsStartupPreview {
    static render_count := 0

    __New(owner) {
    }

    Render(style, select_labels := 0) {
        RabbitSettingsStartupPreview.render_count += 1
        return true
    }

    Hide() {
    }

    Dispose() {
    }
}
