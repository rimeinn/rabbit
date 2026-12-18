/*
 * Copyright (c) 2026 Xuesong Peng <pengxuesong.cn@gmail.com>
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

#Include ..\..\Lib\RabbitApplication.ahk
#Include ..\..\Lib\RabbitCommandLine.ahk
#Include ..\..\Lib\RabbitDeployerWorkerApplication.ahk
#Include ..\support\RabbitTestCommon.ahk

global runtime_maintenance_application := 0
global runtime_maintenance_hwnd := 0
global runtime_maintenance_started := false
global runtime_maintenance_observed := false
global runtime_maintenance_client := 0
global runtime_maintenance_deadline := 0

try {
    SetWorkingDir(A_ScriptDir . "\..\..")
    RunRuntimeMaintenanceIntegration()
} catch as err {
    ReportRuntimeMaintenanceFailure(err)
}

RunRuntimeMaintenanceIntegration() {
    global runtime_maintenance_application
    global runtime_maintenance_deadline
    ; The coordinator relaunches this harness for the worker. All three modes
    ; must resolve the same test data directory, including in portable mode.
    EnvSet("LIBRIME_LIB_DIR", A_ScriptDir . "\..\..\Lib\librime-ahk")
    local rime := RimeApi(EnvGet("LIBRIME_LIB_DIR") . "\rime.dll")
    local options := RabbitEntryOptions.Parse(A_Args)
    if options.is_worker {
        RabbitDeployerWorkerApplication(rime).Run(options.application_args)
        return
    }
    runtime_maintenance_application := RabbitApplication(rime)
    runtime_maintenance_application.Run(["--maintenance", "none"])
    if runtime_maintenance_application.settings.process {
        throw Error("The settings process started before a tray request.")
    }
    runtime_maintenance_deadline := A_TickCount + 30000
    SetTimer(StartRuntimeMaintenanceRequest, -100)
    SetTimer(CheckRuntimeMaintenanceTimeout, 250)
}

StartRuntimeMaintenanceRequest() {
    global runtime_maintenance_application
    global runtime_maintenance_hwnd
    global runtime_maintenance_started
    global runtime_maintenance_client
    try {
        if !runtime_maintenance_application.runtime || !runtime_maintenance_application.runtime.started {
            throw Error("The initial frontend runtime did not start.")
        }
        local host := runtime_maintenance_application.settings
        runtime_maintenance_application.tray.StartSettings("maintenance")
        local pid := host.process.pid
        runtime_maintenance_application.tray.StartSettings("maintenance")
        while !host.window_hwnd {
            if !host.process || !host.process.IsRunning() {
                throw Error("Settings exited before creating a window.")
            }
            Sleep(50)
        }
        runtime_maintenance_hwnd := host.window_hwnd
        if pid = ProcessExist() || host.process.pid != pid || WinGetPID("ahk_id " . runtime_maintenance_hwnd) != pid {
            throw Error("Tray requests did not reuse one separate settings process.")
        }
        local command_line := RabbitBuildCommandLine([
            A_AhkPath,
            "/force",
            "/ErrorStdOut",
            A_ScriptDir . "\RabbitExternalMaintenanceClient.ahk"
        ])
        local client_pid := 0
        Run(command_line, A_ScriptDir . "\..\..", "Hide", &client_pid)
        runtime_maintenance_client := RabbitWorkerProcess(client_pid)
        if !runtime_maintenance_client.handle {
            throw Error("The external maintenance client did not start.")
        }
        runtime_maintenance_started := true
        SetTimer(CheckRuntimeMaintenanceComplete, 100)
    } catch as err {
        ReportRuntimeMaintenanceFailure(err)
    }
}

CheckRuntimeMaintenanceComplete() {
    global runtime_maintenance_application
    global runtime_maintenance_hwnd
    global runtime_maintenance_started
    global runtime_maintenance_observed
    global runtime_maintenance_client
    if !runtime_maintenance_started {
        return
    }
    try {
        if runtime_maintenance_application.coordinator.state != RabbitDeploymentCoordinator.IDLE {
            runtime_maintenance_observed := true
        }
        if runtime_maintenance_client {
            if runtime_maintenance_client.IsRunning() {
                return
            }
            local client_result := runtime_maintenance_client.ExitCode()
            runtime_maintenance_client.Close()
            runtime_maintenance_client := 0
            if client_result != 0 {
                throw Error("The external deployer command was not accepted by the resident application.")
            }
        }
        if runtime_maintenance_application.coordinator.state != RabbitDeploymentCoordinator.IDLE {
            return
        }
        SetTimer(CheckRuntimeMaintenanceComplete, 0)
        if !runtime_maintenance_application.runtime || !runtime_maintenance_application.runtime.started {
            throw Error("The frontend runtime did not recover after deployment.")
        }
        if !runtime_maintenance_observed {
            throw Error("The external deployer command did not start resident maintenance.")
        }
        local host := runtime_maintenance_application.settings
        if host.window_hwnd != runtime_maintenance_hwnd || !WinExist("ahk_id " . runtime_maintenance_hwnd) {
            throw Error("Deployment replaced the top-level settings window.")
        }
        while !DllCall("IsWindowEnabled", "Ptr", runtime_maintenance_hwnd) {
            Sleep(50)
        }
        WinClose("ahk_id " . runtime_maintenance_hwnd)
        while host.process {
            Sleep(50)
        }
        SetTimer(CheckRuntimeMaintenanceTimeout, 0)
        FileAppend("PASS: resident runtime maintenance lifecycle`n", "*")
        runtime_maintenance_application.Shutdown()
        ExitApp(0)
    } catch as err {
        ReportRuntimeMaintenanceFailure(err)
    }
}

CheckRuntimeMaintenanceTimeout() {
    global runtime_maintenance_deadline
    if A_TickCount <= runtime_maintenance_deadline {
        return
    }
    ReportRuntimeMaintenanceFailure(Error("Runtime maintenance integration timed out."))
}

ReportRuntimeMaintenanceFailure(err) {
    global runtime_maintenance_application
    global runtime_maintenance_client
    SetTimer(StartRuntimeMaintenanceRequest, 0)
    SetTimer(CheckRuntimeMaintenanceComplete, 0)
    SetTimer(CheckRuntimeMaintenanceTimeout, 0)
    FileAppend(
        "FAIL: resident runtime maintenance lifecycle`n  Error: " . err.Message
            . "`n  at " . err.What . "`n  " . err.Line . "`nStack:`n" . err.Stack . "`n",
        "*"
    )
    if runtime_maintenance_application {
        try runtime_maintenance_application.Shutdown()
    }
    if runtime_maintenance_client {
        try runtime_maintenance_client.Close()
    }
    ExitApp(1)
}
