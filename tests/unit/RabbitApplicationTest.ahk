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
#Include ..\..\Lib\RabbitApplication.ahk
#Include ..\..\Lib\RabbitDeploymentPlan.ahk
#Include ..\..\Lib\RabbitMaintenanceResult.ahk

RunTest("tray routes unified settings", TestTrayRoutesUnifiedSettings.Bind())
RunTest("first install opens the resident input schemes page", TestFirstInstallOpensInputSchemes.Bind())
RunTest("frontend startup waits for deployment ownership", TestFrontendStartupWaitsForDeploymentOwnership.Bind())
RunTest("accepted deployment shows maintenance indicator", TestDeploymentShowsMaintenanceIndicator.Bind())
RunTest("all accepted maintenance operations follow one notification sequence", TestMaintenanceIndicators.Bind())
RunTest("maintenance completion restores tray after runtime resumes", TestMaintenanceCompletionRestoresTray.Bind())
RunTest("wizard edits do not publish a ready frontend", TestWizardMaintenanceNotifications.Bind())

TestMaintenanceIndicators() {
    local plan, command, calls := [], application := RabbitApplicationMaintenanceProbe(calls)
    application.coordinator := RabbitApplicationCoordinatorProbe(calls, true)
    for plan in [
        RabbitDeploymentPlan(), RabbitDeploymentPlan.RabbitConfig(), RabbitDeploymentPlan.SchemaConfig("jiandao"),
        RabbitDeploymentPlan.DefaultConfig(), RabbitDeploymentPlan.RabbitConfig().RequireDefaultConfig(),
        RabbitDeploymentPlan.FullRedeploy()
    ] {
        calls.Length := 0
        AssertTrue(application.SubmitMaintenance("deploy", plan), "Deployment rejected.")
        if plan.IsEmpty() {
            AssertEqual("submit", JoinApplicationCalls(calls), "Empty deployment announced maintenance.")
            continue
        }
        application.OnMaintenanceComplete(0, true)
        AssertEqual("submit,indicator,ipc,restore,result:0:1", JoinApplicationCalls(calls), "Deployment notices.")
    }
    for command in ["sync", "dictionary"] {
        calls.Length := 0
        AssertTrue(application.SubmitMaintenance(command), "Operation rejected.")
        application.OnMaintenanceComplete(0, true)
        AssertEqual("submit,indicator,ipc,restore,result:0:1", JoinApplicationCalls(calls), "Maintenance notices.")
    }
}

TestWizardMaintenanceNotifications() {
    local calls := [], application := RabbitApplicationMaintenanceProbe(calls)
    application.coordinator := RabbitApplicationCoordinatorProbe(calls, true)
    application.settings := {installing: true}
    local options := RabbitDeploymentPlan.RabbitConfig()
    AssertTrue(application.SubmitMaintenance("deploy", options), "Downloader edit rejected.")
    application.OnMaintenanceComplete(0, true)
    AssertEqual("submit", JoinApplicationCalls(calls), "A downloader edit advertised a ready session.")
    AssertTrue(!application.SubmitMaintenance("install", options), "Accepted partial install.")
    AssertTrue(application.SubmitMaintenance("install", RabbitDeploymentPlan.FullRedeploy()), "Install rejected.")
    application.OnMaintenanceComplete(1, true)
    AssertEqual("submit,install,indicator,result:1:1", JoinApplicationCalls(calls), "Failed install opened IPC.")
    application.settings.installing := false
    AssertTrue(!application.SubmitMaintenance("install", RabbitDeploymentPlan.FullRedeploy()), "Repeated installation.")
}

TestTrayRoutesUnifiedSettings() {
    local calls := []
    local tray := RabbitTrayController(
        0,
        0,
        0,
        0,
        0,
        (page_id := "") => calls.Push("settings:" . page_id),
        (*) => calls.Push("maintenance")
    )

    tray.StartSettings()
    tray.StartSettings("dictionary")
    tray.StartSettings("maintenance")

    AssertEqual(
        "settings:,settings:dictionary,settings:maintenance",
        JoinApplicationCalls(calls),
        "The modern tray did not route settings pages to the resident controller."
    )
}

TestFirstInstallOpensInputSchemes() {
    local calls := []
    local application := RabbitApplication(0)
    application.settings := RabbitApplicationSettingsProbe(calls)
    AssertTrue(!application.RunFirstInstallation(), "The frontend continued before initial settings were applied.")
    AssertEqual("install:input-schemes", JoinApplicationCalls(calls), "First installation opened the wrong page.")
}

TestDeploymentShowsMaintenanceIndicator() {
    local calls := []
    local application := RabbitApplicationMaintenanceProbe(calls)
    application.coordinator := RabbitApplicationCoordinatorProbe(calls, true)

    AssertTrue(
        application.SubmitMaintenance("deploy", RabbitDeploymentPlan.FullRedeploy()),
        "The deployment request was not accepted."
    )
    AssertEqual(
        "submit,indicator",
        JoinApplicationCalls(calls),
        "An accepted deployment did not switch the tray to maintenance state."
    )

    calls := []
    application := RabbitApplicationMaintenanceProbe(calls)
    application.coordinator := RabbitApplicationCoordinatorProbe(calls, false)
    AssertTrue(
        !application.SubmitMaintenance("deploy", RabbitDeploymentPlan.FullRedeploy()),
        "A rejected deployment request was reported as accepted."
    )
    AssertEqual(
        "submit",
        JoinApplicationCalls(calls),
        "A rejected deployment switched the tray to maintenance state."
    )
}

TestMaintenanceCompletionRestoresTray() {
    local calls := []
    local application := RabbitApplicationMaintenanceProbe(calls)

    application.OnMaintenanceComplete(0, true)
    AssertEqual(
        "ipc,restore,result:0:1",
        JoinApplicationCalls(calls),
        "The tray was not restored after the frontend runtime resumed."
    )

    calls := []
    application := RabbitApplicationMaintenanceProbe(calls)
    application.OnMaintenanceComplete(1, false)
    AssertEqual(
        "result:1:0",
        JoinApplicationCalls(calls),
        "The maintenance indicator was cleared after the frontend failed to resume."
    )
}

JoinApplicationCalls(calls) {
    local result := ""
    for call in calls {
        result .= (result ? "," : "") . call
    }
    return result
}

class RabbitApplicationMaintenanceProbe extends RabbitApplication {
    __New(calls) {
        super.__New(0)
        this.calls := calls
    }

    ShowMaintenanceIndicator() {
        this.calls.Push("indicator")
    }

    EnsureIpcServer() {
        this.calls.Push("ipc")
    }

    RestoreTrayAfterMaintenance() {
        this.calls.Push("restore")
    }

    ShowMaintenanceResult(result, resumed) {
        this.calls.Push(Format("result:{}:{}", result, resumed))
    }
}

class RabbitApplicationCoordinatorProbe {
    __New(calls, accepted) {
        this.calls := calls
        this.accepted := accepted
    }

    Submit(plan, completion_callback := 0, installation := false) {
        this.calls.Push(installation ? "install" : "submit")
        return this.accepted
    }

    SubmitSync(*) {
        return this.Submit(0)
    }

    SubmitDictionary(*) {
        return this.Submit(0)
    }
}

TestFrontendStartupWaitsForDeploymentOwnership() {
    local calls := []
    local application := RabbitApplicationStartupProbe(calls)

    AssertTrue(application.StartFrontendRuntime(), "The frontend runtime did not start.")
    AssertEqual(
        "gate_create:busy,wait,gate_create:free,runtime_create,runtime_start,gate_close:free",
        JoinApplicationCalls(calls),
        "The frontend initialized while a deployment worker still owned Rime."
    )
}

class RabbitApplicationSettingsProbe {
    __New(calls) {
        this.calls := calls
    }

    ShowInstallation(page_id) {
        this.calls.Push("install:" . page_id)
        return true
    }
}

class RabbitApplicationStartupProbe extends RabbitApplication {
    __New(calls) {
        super.__New(0)
        this.calls := calls
        this.gate_index := 0
    }

    CreateDeploymentStartupGate() {
        this.gate_index += 1
        return RabbitApplicationDeploymentGateProbe(this.calls, this.gate_index = 1)
    }

    WaitForDeploymentStartupGate() {
        this.calls.Push("wait")
    }

    CreateFrontendRuntime() {
        this.calls.Push("runtime_create")
        return RabbitApplicationRuntimeStartProbe(this.calls)
    }
}

class RabbitApplicationDeploymentGateProbe {
    __New(calls, busy) {
        this.calls := calls
        this.busy := busy
    }

    TryAcquire() {
        this.calls.Push("gate_create:" . (this.busy ? "busy" : "free"))
        return !this.busy
    }

    Close() {
        this.calls.Push("gate_close:" . (this.busy ? "busy" : "free"))
    }
}

class RabbitApplicationRuntimeStartProbe {
    started := false
    startup_result := RabbitMaintenanceResult()

    __New(calls) {
        this.calls := calls
    }

    Start(*) {
        this.calls.Push("runtime_start")
        this.started := true
        return true
    }
}
