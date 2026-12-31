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

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitApplication.ahk
#Include ..\..\Lib\RabbitCommon.ahk
#Include ..\..\Lib\RabbitDeploymentCoordinator.ahk
#Include ..\..\Lib\RabbitFrontendRuntime.ahk
#Include ..\..\Lib\RabbitI18n.ahk

global runtime_test_events := []

RunTest("frontend runtime supports repeated replacement", TestFrontendRuntimeReplacement.Bind())
RunTest("frontend runtime rolls back startup failures", TestFrontendRuntimeStartupRollback.Bind())
RunTest("stopping during input setup cannot revive a runtime", TestStopDuringInputSetup.Bind())
RunTest("frontend runtime can defer first installation", TestFrontendRuntimeDefersInstallation.Bind())
RunTest("startup reports maintenance after input is ready", TestStartupNotificationOrder.Bind())
RunTest("startup requires a terminal result for requested maintenance", TestStartupMissingResult.Bind())
RunTest("coordinated restart owns its result even during dictionary recovery", TestRestartNotifications.Bind())

; Intercept the native boundary so an accidental direct notification in the runtime is visible too.
TrayTip(text := "", *) {
    global runtime_test_events
    if text != "" {
        runtime_test_events.Push("tip:" . text)
    }
}

TestStartupNotificationOrder() {
    global runtime_test_events, RABBIT_PARTIAL_MAINTENANCE, RABBIT_FULL_MAINTENANCE
    local mode, app, events, progress := RabbitI18n.Text("frontend.maintenance")
    local done := RabbitI18n.Text("frontend.maintenance_done")
    for mode in [RABBIT_PARTIAL_MAINTENANCE, RABBIT_FULL_MAINTENANCE] {
        runtime_test_events := []
        app := RabbitStartupApplicationProbe(runtime_test_events, ["start", "success"])
        AssertTrue(app.StartFrontendRuntime(mode), "Startup failed.")
        events := RuntimeNoticeEvents(runtime_test_events)
        AssertEqual(progress . "|join|drain|register_hotkeys|timer_start|" . done, events,
            "The completion must follow join, session creation and input registration.")
        app.StopFrontendRuntime()
    }
    runtime_test_events := []
    app := RabbitStartupApplicationProbe(runtime_test_events, [])
    app.StartFrontendRuntime(RABBIT_PARTIAL_MAINTENANCE)
    AssertEqual("drain|register_hotkeys|timer_start", RuntimeNoticeEvents(runtime_test_events), "Unexpected idle tip.")
    app.StopFrontendRuntime()

    runtime_test_events := []
    app := RabbitStartupApplicationProbe(runtime_test_events, ["start", "failure", "success"])
    app.StartFrontendRuntime(RABBIT_FULL_MAINTENANCE)
    local failed := RabbitI18n.Text("frontend.maintenance_failed", Map("detail", "failure", "session", 42))
    AssertEqual(progress . "|join|drain|register_hotkeys|timer_start|" . failed,
        RuntimeNoticeEvents(runtime_test_events),
        "A later success hid a startup failure.")
    app.StopFrontendRuntime()

    runtime_test_events := []
    app := RabbitStartupApplicationProbe(runtime_test_events, ["start", "success"])
    app.rime.create_session_result := 0
    AssertThrows(app.StartFrontendRuntime.Bind(app, RABBIT_FULL_MAINTENANCE), "A missing session was accepted.")
    AssertEqual(0, CountRuntimeCalls(runtime_test_events, "tip:" . done), "A failed session reported success.")
    SetTimer(TrayTip, 0)
}

TestStartupMissingResult() {
    global runtime_test_events, RABBIT_FULL_MAINTENANCE
    local events, app, failed := RabbitI18n.Text("frontend.maintenance_failed", Map("detail", 1, "session", 0))
    for events in [[], ["start"]] {
        runtime_test_events := []
        app := RabbitStartupApplicationProbe(runtime_test_events, events)
        app.rime.recover := "success"
        app.StartFrontendRuntime(RABBIT_FULL_MAINTENANCE)
        AssertEqual(1, CountRuntimeCalls(runtime_test_events, "tip:" . failed), "Missing terminal result was hidden.")
        app.StopFrontendRuntime()
    }
    SetTimer(TrayTip, 0)
}

TestRestartNotifications() {
    global runtime_test_events
    runtime_test_events := []
    local app := RabbitStartupApplicationProbe(runtime_test_events, [])
    local done := "tip:" . RabbitI18n.Text("frontend.maintenance_done")
    app.coordinator := {state: RabbitDeploymentCoordinator.RESUMING_RUNTIME}
    app.rime.recover := "success"
    app.StartFrontendRuntime()
    AssertEqual("drain|register_hotkeys|timer_start", RuntimeNoticeEvents(runtime_test_events), "Early restart notice.")
    app.coordinator.state := RabbitDeploymentCoordinator.IDLE
    app.OnMaintenanceComplete(0, true)
    app.rime.Notify("success")
    AssertEqual(1, CountRuntimeCalls(runtime_test_events, done), "A single request produced duplicate tips.")
    app.rime.Notify("start")
    app.rime.Notify("success")
    AssertEqual(2, CountRuntimeCalls(runtime_test_events, done), "Independent recovery was silenced.")
    app.StopFrontendRuntime()

    runtime_test_events := []
    app := RabbitStartupApplicationProbe(runtime_test_events, [])
    app.coordinator := {state: RabbitDeploymentCoordinator.RESUMING_RUNTIME}
    app.rime.recover := "failure"
    app.StartFrontendRuntime()
    app.coordinator.state := RabbitDeploymentCoordinator.IDLE
    app.OnMaintenanceComplete(0, true)
    local failed := RabbitI18n.Text("frontend.maintenance_failed", Map("detail", "failure", "session", 42))
    AssertEqual("drain|register_hotkeys|timer_start|" . failed, RuntimeNoticeEvents(runtime_test_events),
        "A successful deployment hid a failed dictionary recovery.")
    app.StopFrontendRuntime()
    SetTimer(TrayTip, 0)
}

RuntimeNoticeEvents(calls) {
    local value, events := ""
    for value in calls {
        if SubStr(value, 1, 4) = "tip:" {
            events .= (events ? "|" : "") . SubStr(value, 5)
        } else if value = "join" || value = "drain" || value = "register_hotkeys" || value = "timer_start" {
            events .= (events ? "|" : "") . value
        }
    }
    return events
}

class RabbitStartupApplicationProbe extends RabbitApplication {
    __New(calls, events) {
        super.__New(RabbitFrontendRuntimeRimeProbe(calls))
        this.rime.events := events
        this.tray := RabbitFrontendRuntimeTrayProbe(calls)
    }

    CreateDeploymentStartupGate() {
        return {TryAcquire: (*) => true, Close: (*) => 0}
    }

    CreateFrontendRuntime() {
        local runtime := RabbitFrontendRuntimeProbe(this.rime, this.tray, this.rime.calls)
        runtime.notification_callback := this.rime_message_callback
        return runtime
    }

    EnsureIpcServer() {
    }

    RestoreTrayAfterMaintenance() {
    }
}

TestFrontendRuntimeReplacement() {
    local calls := []
    local rime := RabbitFrontendRuntimeRimeProbe(calls)
    local tray := RabbitFrontendRuntimeTrayProbe(calls)
    local first := RabbitFrontendRuntimeProbe(rime, tray, calls)
    AssertTrue(first.Start(), "The first frontend runtime did not start.")
    first.Stop()
    first.Stop()

    local second := RabbitFrontendRuntimeProbe(rime, tray, calls)
    AssertTrue(second.Start(), "The replacement frontend runtime did not start.")
    second.Stop()

    AssertEqual(2, CountRuntimeCalls(calls, "setup"), "Rime was not initialized for each runtime.")
    AssertEqual(2, CountRuntimeCalls(calls, "finalize"), "Rime was not finalized for each runtime.")
    AssertEqual(2, CountRuntimeCalls(calls, "bind"), "The persistent tray was not rebound.")
    AssertEqual(2, CountRuntimeCalls(calls, "unbind"), "The persistent tray retained a stopped runtime.")
    AssertEqual(2, CountRuntimeCalls(calls, "register_hotkeys"), "Hotkeys were not registered exactly once per runtime.")
    AssertEqual(2, CountRuntimeCalls(calls, "input_dispose"), "Input owners were not disposed exactly once.")
    AssertEqual(2, CountRuntimeCalls(calls, "candidate_dispose"), "Each runtime must dispose its candidate window.")
    AssertEqual(2, CountRuntimeCalls(calls, "status_dispose"), "Each runtime must dispose its status tip.")
    AssertEqual(2, CountRuntimeCalls(calls, "timer_start"), "Runtime timers were not recreated.")
    AssertEqual(2, CountRuntimeCalls(calls, "state_dispose"), "Runtime timers were not disposed.")
}

TestFrontendRuntimeStartupRollback() {
    local calls := []
    local rime := RabbitFrontendRuntimeRimeProbe(calls, false)
    local tray := RabbitFrontendRuntimeTrayProbe(calls)
    local runtime := RabbitFrontendRuntimeProbe(rime, tray, calls)
    AssertThrows(runtime.Start.Bind(runtime), "A missing Rime session did not fail startup.")
    AssertEqual(1, CountRuntimeCalls(calls, "finalize"), "Failed startup did not finalize Rime.")
    AssertEqual(1, CountRuntimeCalls(calls, "unbind"), "Failed startup did not detach the tray.")
    runtime.Stop()
    AssertEqual(1, CountRuntimeCalls(calls, "finalize"), "Failed startup cleanup was not idempotent.")
}

TestStopDuringInputSetup() {
    local stage, calls, runtime, event
    for stage in ["focus_start", "register_hotkeys"] {
        calls := []
        runtime := RabbitFrontendRuntimeProbe(RabbitFrontendRuntimeRimeProbe(calls),
            RabbitFrontendRuntimeTrayProbe(calls), calls)
        runtime.stop_during := stage
        AssertTrue(!runtime.Start() && !runtime.started && runtime.stopped, "Startup resumed after " . stage)
        runtime.Stop()
        AssertEqual(1, CountRuntimeCalls(calls, "focus_start"), "Focus initialization did not run.")
        AssertEqual(stage = "register_hotkeys" ? 1 : 0, CountRuntimeCalls(calls, "register_hotkeys"),
            "Hotkey registration continued after shutdown.")
        for event in ["state_labels", "appearance_register", "timer_start"] {
            AssertEqual(0, CountRuntimeCalls(calls, event), event . " ran after shutdown.")
        }
        for event in ["input_dispose", "destroy_session", "finalize", "unbind"] {
            AssertEqual(1, CountRuntimeCalls(calls, event), event . " must run exactly once.")
        }
    }
}

TestFrontendRuntimeDefersInstallation() {
    local calls := []
    local runtime := RabbitFrontendRuntimeProbe(
        RabbitFrontendRuntimeRimeProbe(calls),
        RabbitFrontendRuntimeTrayProbe(calls),
        calls
    )
    AssertTrue(
        !runtime.Start(RABBIT_PARTIAL_MAINTENANCE, true, (*) => (calls.Push("install"), false)),
        "First installation continued into a normal input session."
    )
    AssertEqual(0, CountRuntimeCalls(calls, "create_session"), "Deferred installation created an input session.")
    runtime.Stop()
    AssertEqual(1, CountRuntimeCalls(calls, "finalize"), "Deferred installation did not release Rime.")
}

CountRuntimeCalls(calls, expected) {
    local call, count := 0
    for call in calls {
        if call = expected {
            count += 1
        }
    }
    return count
}

class RabbitFrontendRuntimeProbe extends RabbitFrontendRuntime {
    stop_during := ""

    __New(rime_api, tray, calls) {
        this.calls := calls
        super.__New(rime_api, tray, (*) => 0)
    }

    CreateTraits() {
        return 1
    }

    PrepareRuntimeFiles() {
    }

    LoadRuntimeLocale() {
    }

    LoadConfig() {
        return {
            config: {},
            style: 0,
            dark_mode: false
        }
    }

    CreateCandidateBox(*) {
        return RabbitFrontendRuntimeOwnerProbe(this.calls, "candidate_dispose")
    }

    CreateStatusTip(*) {
        return RabbitFrontendRuntimeOwnerProbe(this.calls, "status_dispose")
    }

    CreateRuntimeState(*) {
        return RabbitFrontendRuntimeStateProbe(this.calls)
    }

    CreateInputController(*) {
        local input := RabbitFrontendRuntimeInputProbe(this.calls)
        if this.stop_during {
            input.on_setup := (stage) => (stage = this.stop_during && this.Stop())
        }
        return input
    }

    CreateAppearanceController(*) {
        return RabbitFrontendRuntimeAppearanceProbe(this.calls)
    }
}

class RabbitFrontendRuntimeRimeProbe {
    events := []
    recover := false
    session_created := false

    __New(calls, create_session := true) {
        this.calls := calls
        this.create_session_result := create_session ? 42 : 0
    }

    setup(*) {
        this.calls.Push("setup")
    }

    set_notification_handler(callback, *) {
        this.callback := callback
        this.calls.Push("notify")
    }

    start_maintenance(*) {
        return !!this.events.Length
    }

    join_maintenance_thread() {
        local value
        if this.session_created {
            this.calls.Push("drain")
            if this.recover {
                this.Notify("start")
                this.Notify(this.recover)
            }
            return
        }
        this.calls.Push("join")
        for value in this.events {
            this.Notify(value)
        }
    }

    Notify(value) {
        local kind := RimeString("deploy"), message := RimeString(value)
        this.callback.Call(0, 42, kind.Ptr, message.Ptr)
    }

    initialize(*) {
        this.calls.Push("initialize")
    }

    create_session() {
        this.session_created := true
        this.calls.Push("create_session")
        return this.create_session_result
    }

    get_status(*) {
        return 0
    }

    destroy_session(*) {
        this.session_created := false
        this.calls.Push("destroy_session")
    }

    finalize() {
        this.calls.Push("finalize")
    }
}

class RabbitFrontendRuntimeTrayProbe {
    __New(calls) {
        this.calls := calls
    }

    BindRuntime(*) {
        this.calls.Push("bind")
    }

    UnbindRuntime() {
        this.calls.Push("unbind")
    }
}

class RabbitFrontendRuntimeOwnerProbe {
    __New(calls, label) {
        this.calls := calls
        this.label := label
    }

    Dispose() {
        this.calls.Push(this.label)
    }
}

class RabbitFrontendRuntimeStateProbe extends RabbitFrontendRuntimeOwnerProbe {
    __New(calls) {
        super.__New(calls, "state_dispose")
    }

    SetTray(*) {
        this.calls.Push("set_tray")
    }

    UpdateStateLabels() {
        this.calls.Push("state_labels")
    }

    StartTimer() {
        this.calls.Push("timer_start")
    }
}

class RabbitFrontendRuntimeInputProbe extends RabbitFrontendRuntimeOwnerProbe {
    focus_monitor_started := false
    on_setup := 0

    __New(calls) {
        super.__New(calls, "input_dispose")
    }

    RegisterHotKeys() {
        AssertTrue(this.focus_monitor_started, "The frontend registered input before checking password focus.")
        this.calls.Push("register_hotkeys")
        if this.on_setup {
            this.on_setup.Call("register_hotkeys")
        }
    }

    StartFocusMonitor() {
        this.focus_monitor_started := true
        this.calls.Push("focus_start")
        if this.on_setup {
            this.on_setup.Call("focus_start")
        }
    }

    Dispose() {
        this.on_setup := 0
        super.Dispose()
    }
}

class RabbitFrontendRuntimeAppearanceProbe extends RabbitFrontendRuntimeOwnerProbe {
    __New(calls) {
        super.__New(calls, "appearance_dispose")
    }

    Register() {
        this.calls.Push("appearance_register")
    }
}
