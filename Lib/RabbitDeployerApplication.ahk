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
        this.application_gate := RabbitApplicationMutex()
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
        return this.RunCommand(command, ipc_result)
    }

    RunCommand(command, ipc_result) {
        ; The resident owns the operation and its notifications once an endpoint is found.
        if ipc_result.found {
            return ipc_result.result = RabbitMaintenanceIpcServer.ACCEPTED ? 0 : 1
        }
        if !this.application_gate.TryAcquire() {
            return 1
        }

        local result := 1
        try {
            result := this.RunStandalone(command)
        } catch as err {
            RabbitError(
                err.Message . (err.Stack ? "`r`n" . err.Stack : ""),
                Format("RabbitDeployerApplication.ahk:{}", A_LineNumber)
            )
        }
        ; Publish only after finalization. A missing notification area must not change the exit code.
        try this.ShowMaintenanceResult(result)
        return result
    }

    RunStandalone(command) {
        try {
            OnExit(this.exit_callback)
            try this.ShowMaintenanceIndicator()
            this.context.Initialize()
            local workflow := this.PrepareWorkflow()
            return command = "deploy" ? workflow.UpdateWorkspace() : workflow.SyncUserData()
        } finally {
            this.Shutdown()
        }
    }

    PrepareWorkflow() {
        RabbitI18n.LoadConfig(this.context.rime)
        RabbitSetupMaintenanceTray()
        return RabbitMaintenanceWorkflow(this.context.rime, false)
    }

    ShowMaintenanceIndicator() {
        RabbitShowMaintenanceProgress()
    }

    ShowMaintenanceResult(result) {
        RabbitShowMaintenanceResult(result)
    }

    OnExit(reason, code) {
        this.Shutdown()
    }

    Shutdown() {
        if this.shutting_down {
            return
        }
        this.shutting_down := true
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
