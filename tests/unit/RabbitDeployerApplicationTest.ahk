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
#Include ..\..\Lib\RabbitDeployerApplication.ahk

RunTest("standalone deployer releases the application startup gate", TestDeployerReleasesStartupGate.Bind())
RunTest("standalone deployer reports the result after cleanup", TestStandaloneDeployerResults.Bind())
RunTest("standalone deployer reports exceptions as failures", TestStandaloneDeployerErrors.Bind())
RunTest("deployer leaves resident notifications to the resident", TestForwardedDeployerRequests.Bind())

TestDeployerReleasesStartupGate() {
    local calls := []
    local application := RabbitDeployerApplication(0)
    application.context := RabbitDeployerDisposeProbe(calls, "context")
    application.application_gate := RabbitDeployerDisposeProbe(calls, "gate")
    application.Shutdown()
    application.Shutdown()
    AssertEqual("context,gate", JoinDeployerCalls(calls), "The startup gate was not released after the context.")
}

TestStandaloneDeployerResults() {
    local command, result, calls, application
    for command in ["deploy", "sync"] {
        for result in [0, 7] {
            calls := []
            application := RabbitStandaloneDeployerProbe(calls, result)
            AssertEqual(result, application.RunCommand(command, {found: false}), "Unexpected maintenance exit code.")
            application.OnExit("Exit", result)
            AssertEqual(
                "acquire,indicator,initialize," . command . ",context,gate,result:" . result,
                JoinDeployerCalls(calls),
                "The operation must finish and release both locks before its only result."
            )
        }
    }
}

TestStandaloneDeployerErrors() {
    local failure, calls, application, expected
    for failure in ["initialize", "sync", "context"] {
        calls := []
        application := RabbitStandaloneDeployerProbe(calls, 0, failure)
        AssertEqual(1, application.RunCommand("sync", {found: false}), "An exception returned success.")
        expected := "acquire,indicator,initialize," . (failure = "initialize" ? "" : "sync,")
        AssertEqual(expected . "context,gate,result:1", JoinDeployerCalls(calls), "Unexpected failure notification.")
    }
}

TestForwardedDeployerRequests() {
    local calls := [], application := RabbitStandaloneDeployerProbe(calls, 0)
    local accepted := {found: true, result: RabbitMaintenanceIpcServer.ACCEPTED}
    local busy := {found: true, result: RabbitMaintenanceIpcServer.BUSY}
    AssertEqual(0, application.RunCommand("deploy", accepted), "An accepted request must exit successfully.")
    AssertEqual(1, application.RunCommand("sync", busy), "A busy resident did not reject the request.")
    AssertEqual("", JoinDeployerCalls(calls), "The IPC client started local work or displayed a notification.")
}

JoinDeployerCalls(calls) {
    local call, result := ""
    for call in calls {
        result .= (result ? "," : "") . call
    }
    return result
}

class RabbitStandaloneDeployerProbe extends RabbitDeployerApplication {
    __New(calls, result, failure := "") {
        super.__New(0)
        this.calls := calls
        this.result := result
        this.failure := failure
        this.context := RabbitDeployerDisposeProbe(calls, "context", failure)
        this.application_gate := RabbitDeployerDisposeProbe(calls, "gate")
    }

    PrepareWorkflow() {
        return {
            UpdateWorkspace: (*) => this.Execute("deploy"),
            SyncUserData: (*) => this.Execute("sync")
        }
    }

    Execute(command) {
        this.calls.Push(command)
        if this.failure = command {
            throw Error("Injected maintenance failure.")
        }
        return this.result
    }

    ShowMaintenanceIndicator() {
        this.calls.Push("indicator")
    }

    ShowMaintenanceResult(result) {
        this.calls.Push("result:" . result)
    }
}

class RabbitDeployerDisposeProbe {
    __New(calls, label, failure := "") {
        this.calls := calls
        this.label := label
        this.failure := failure
    }

    TryAcquire() {
        this.calls.Push("acquire")
        return true
    }

    Initialize() {
        this.calls.Push("initialize")
        if this.failure = "initialize" {
            throw Error("Injected initialization failure.")
        }
    }

    Dispose() {
        this.calls.Push(this.label)
        if this.failure = this.label {
            throw Error("Injected disposal failure.")
        }
    }

    Close() {
        this.calls.Push(this.label)
    }
}
