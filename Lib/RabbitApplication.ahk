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

#Include RabbitCommon.ahk
#Include RabbitI18n.ahk
#Include RabbitCommandLine.ahk
#Include RabbitDeploymentCoordinator.ahk
#Include RabbitDeploymentPlan.ahk
#Include RabbitFrontendRuntime.ahk
#Include RabbitMaintenanceIpc.ahk
#Include RabbitSettingsHost.ahk
#Include RabbitTrayMenu.ahk

class RabbitApplication {
    __New(rime_api) {
        this.rime := rime_api
        this.application_mutex := RabbitApplicationMutex()
        this.runtime := 0
        this.coordinator := 0
        this.ipc_server := 0
        this.tray := 0
        this.settings := 0
        this.tray_click_callback := 0
        this.rime_message_callback := this.OnRimeMessage.Bind(this)
        this.restart_failure := 0
        this.background_maintenance := false
        this.exit_callback := this.OnExit.Bind(this)
        this.exit_registered := false
        this.tray_message_registered := false
        this.shutting_down := false
    }

    Run(args) {
        RabbitI18n.LoadStartupConfig(this.rime, RabbitUserDataPath() . "\build\rabbit.yaml")
        A_IconTip := RabbitI18n.Text("tray.maintenance")
        local options := RabbitApplicationOptions.Parse(args)
        OnExit(this.exit_callback)
        this.exit_registered := true

        local fail_count := 0
        while !this.application_mutex.TryAcquire() {
            fail_count += 1
            if fail_count > 500 {
                TrayTip()
                TrayTip(RabbitI18n.Text("frontend.startup_busy"))
                Sleep(2000)
                ExitApp()
            }
        }

        local first_run := !FileExist(RabbitUserDataPath() . "\default.custom.yaml")
            || !FileExist(RabbitUserDataPath() . "\rabbit.custom.yaml")
            || !FileExist(RabbitUserDataPath() . "\user.yaml")
            || !FileExist(RabbitUserDataPath() . "\installation.yaml")
            || !FileExist(RabbitUserDataPath() . "\build\rabbit.yaml")

        this.settings := this.CreateSettingsHost()
        this.tray := this.CreateTrayController()
        this.settings.input_suspension := this.tray.input_suspension
        this.coordinator := this.CreateDeploymentCoordinator()
        this.tray.SetupMenu()
        this.tray.UpdateIcon()
        this.tray_click_callback := this.tray.OnClick.Bind(this.tray)
        OnMessage(AHK_NOTIFYICON, this.tray_click_callback)
        this.tray_message_registered := true
        if !this.StartFrontendRuntime(options.maintenance, first_run) {
            return
        }
        this.EnsureIpcServer()
    }

    CreateTrayController() {
        return RabbitTrayController(
            0,
            0,
            0,
            0,
            0,
            this.settings.Show.Bind(this.settings),
            this.SubmitMaintenance.Bind(this)
        )
    }

    CreateDeploymentCoordinator() {
        return RabbitDeploymentCoordinator(
            this.settings,
            this.StopFrontendRuntime.Bind(this),
            this.StartFrontendRuntime.Bind(this),
            this.OnMaintenanceComplete.Bind(this)
        )
    }

    EnsureIpcServer() {
        if !this.ipc_server {
            this.ipc_server := RabbitMaintenanceIpcServer(this.SubmitMaintenance.Bind(this))
        }
        return this.ipc_server
    }

    CreateFrontendRuntime() {
        return RabbitFrontendRuntime(
            this.rime,
            this.tray,
            this.rime_message_callback
        )
    }

    CreateDeploymentStartupGate() {
        return RabbitDeploymentMutex()
    }

    WaitForDeploymentStartupGate() {
        Sleep(100)
    }

    AcquireDeploymentStartupGate() {
        local mutex
        loop {
            mutex := this.CreateDeploymentStartupGate()
            if mutex.TryAcquire() {
                return mutex
            }
            this.WaitForDeploymentStartupGate()
        }
    }

    StartFrontendRuntime(maintenance := RABBIT_NO_MAINTENANCE, first_run := false) {
        local deployment_gate, started, result
        if this.runtime && this.runtime.started {
            return true
        }
        deployment_gate := this.AcquireDeploymentStartupGate()
        try {
            this.runtime := this.CreateFrontendRuntime()
            started := this.runtime.Start(maintenance, first_run, this.RunFirstInstallation.Bind(this))
        } catch {
            this.runtime := 0
            throw
        } finally {
            deployment_gate.Close()
        }
        if started {
            result := this.runtime.startup_result
            if this.coordinator && this.coordinator.state = RabbitDeploymentCoordinator.RESUMING_RUNTIME {
                this.restart_failure := result.expected && result.code ? result : 0
            } else if result.expected {
                this.ShowMaintenanceResult(result.code, true, result.session_id, result.detail)
            }
        }
        return started
    }

    StopFrontendRuntime() {
        this.restart_failure := 0
        this.background_maintenance := false
        if !this.runtime {
            return
        }
        this.runtime.Stop()
        this.runtime := 0
    }

    SubmitMaintenance(command, args*) {
        local installing := this.settings && this.settings.installing
        local accepted
        switch command {
            case "deploy", "install":
                local plan := args.Length && args[1] is RabbitDeploymentPlan
                    ? args[1]
                    : RabbitDeploymentPlan.FullRedeploy()
                local completion_callback := args.Length >= 2 ? args[2] : 0
                if command = "install" && (!installing || !plan.full_workspace_required
                    || !plan.rabbit_config_changed) {
                    return false
                }
                accepted := this.coordinator.Submit(plan, completion_callback, command = "install")
                if plan.IsEmpty() {
                    return accepted
                }
            case "sync":
                accepted := this.coordinator.SubmitSync(args.Length ? args[1] : 0)
            case "dictionary":
                accepted := this.coordinator.SubmitDictionary(
                    args.Length >= 1 ? args[1] : "",
                    args.Length >= 2 ? args[2] : "",
                    args.Length >= 3 ? args[3] : "",
                    args.Length >= 4 ? args[4] : 0
                )
            default:
                return false
        }
        if accepted && (!installing || command = "install") {
            this.ShowMaintenanceIndicator()
        }
        return accepted
    }

    CreateSettingsHost() {
        return RabbitSettingsHost(
            this.SubmitMaintenance.Bind(this),
            this.OnSettingsLanguageChanged.Bind(this)
        )
    }

    OnMaintenanceComplete(result, resumed) {
        local failure := this.restart_failure
        this.restart_failure := 0
        if !resumed {
            this.ShowMaintenanceResult(result, resumed)
            return
        }
        if this.settings && this.settings.installing {
            ; A local wizard change is acknowledged in the settings window.
            if result {
                this.ShowMaintenanceResult(result, true)
            }
            return
        }
        this.EnsureIpcServer()
        this.RestoreTrayAfterMaintenance()
        if !result && failure {
            this.ShowMaintenanceResult(failure.code, resumed, failure.session_id, failure.detail)
        } else {
            this.ShowMaintenanceResult(result, resumed)
        }
    }

    ShowMaintenanceIndicator() {
        if this.tray {
            this.tray.last_icon_key := ""
        }
        RabbitUpdateMaintenanceTrayIcon()
        RabbitShowMaintenanceProgress()
    }

    RestoreTrayAfterMaintenance() {
        if !this.tray || !this.runtime || !this.runtime.started {
            return
        }
        this.tray.last_icon_key := ""
        this.tray.UpdateTip()
        this.tray.UpdateIcon()
    }

    ShowMaintenanceResult(result, resumed, session_id := 0, detail := "") {
        RabbitShowMaintenanceResult(result, resumed, session_id, detail)
        SetTimer(TrayTip, -2000)
    }

    OnSettingsLanguageChanged() {
        if this.tray {
            this.tray.SetupMenu()
            if this.runtime && this.runtime.started {
                this.runtime.context.runtime_state.UpdateStateLabels()
                this.tray.UpdateTip()
            }
        }
    }

    RunFirstInstallation() {
        this.settings.ShowInstallation("input-schemes")
        return false
    }

    OnRimeMessage(context_object, session_id, message_type, message_value) {
        if this.shutting_down || !this.runtime || this.runtime.stopped {
            return
        }
        ; Reopening a user dictionary can start a separate recovery job. A
        ; coordinated restart already has a single owner for its final notice.
        if !this.runtime.started || (this.coordinator && this.coordinator.state != RabbitDeploymentCoordinator.IDLE)
            || StrGet(message_type, "UTF-8") != "deploy" {
            return
        }
        local value := StrGet(message_value, "UTF-8")
        if value = "start" {
            this.background_maintenance := true
            RabbitShowMaintenanceProgress()
        } else if this.background_maintenance {
            this.background_maintenance := false
            this.ShowMaintenanceResult(value = "success" ? 0 : 1, true, session_id, value)
        }
    }

    OnExit(reason, code) {
        this.Shutdown()
    }

    Shutdown() {
        if this.shutting_down {
            return
        }
        this.shutting_down := true
        TrayTip()
        ToolTip(, , , STATUS_TOOLTIP)
        if this.tray_message_registered {
            OnMessage(AHK_NOTIFYICON, this.tray_click_callback, 0)
            this.tray_message_registered := false
        }
        if this.ipc_server {
            this.ipc_server.Dispose()
            this.ipc_server := 0
        }
        if this.coordinator {
            this.coordinator.Dispose()
            this.coordinator := 0
        }
        if this.settings {
            this.settings.Dispose()
            this.settings := 0
        }
        this.StopFrontendRuntime()
        if this.tray && HasMethod(this.tray, "Dispose") {
            this.tray.Dispose()
            this.tray := 0
        }
        this.application_mutex.Close()
    }
}
