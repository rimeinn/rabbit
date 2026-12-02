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
#Include RabbitDeployerContext.ahk
#Include RabbitDeploymentPlan.ahk
#Include RabbitMaintenanceWorkflow.ahk
#Include RabbitMaintenanceIpc.ahk
#Include RabbitTrayMenu.ahk

class RabbitDeployerApplication {
    __New(rime_api) {
        this.context := RabbitDeployerContext(rime_api)
        this.application_gate := 0
        this.exit_callback := this.OnExit.Bind(this)
        this.shutting_down := false
    }

    Run(args) {
        RabbitI18n.LoadStartupConfig(this.context.rime, RabbitUserDataPath() . "\build\rabbit.yaml")
        A_IconTip := RabbitI18n.Text("tray.maintenance")
        local command := RabbitParseDeployerCommand(args)
        local ipc_result := RabbitMaintenanceIpcClient.Submit(
            command,
            command = "deploy" ? RabbitDeploymentPlan.FullRedeploy() : 0
        )
        if ipc_result.found {
            return ipc_result.result = RabbitMaintenanceIpcServer.ACCEPTED ? 0 : 1
        }
        this.application_gate := RabbitAcquireApplicationStartupGate()
        if !this.application_gate {
            return 1
        }

        OnExit(this.exit_callback)
        try {
            TrayTip()
            TrayTip(RabbitI18n.Text("frontend.maintenance"), RabbitI18n.Text("settings.product"))
            this.context.Initialize()
            RabbitI18n.LoadConfig(this.context.rime)
            RabbitSetupMaintenanceTray()
            local workflow := RabbitMaintenanceWorkflow(this.context.rime, false)
            return command = "deploy" ? workflow.UpdateWorkspace() : workflow.SyncUserData()
        } finally {
            this.Shutdown()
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
        try {
            this.context.Dispose()
        } finally {
            if this.application_gate {
                this.application_gate.Close()
                this.application_gate := 0
            }
        }
    }
}
