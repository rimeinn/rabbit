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

#Include RabbitAppContext.ahk
#Include RabbitCandidateBox.ahk
#Include RabbitCommon.ahk
#Include RabbitConfig.ahk
#Include RabbitI18n.ahk
#Include RabbitInput.ahk
#Include RabbitMaintenanceResult.ahk
#Include RabbitRuntimeState.ahk
#Include RabbitStatusTip.ahk
#Include RabbitTrayMenu.ahk
#Include RabbitUIStyle.ahk

class RabbitFrontendRuntime {
    __New(rime_api, tray, notification_callback) {
        this.rime := rime_api
        this.tray := tray
        this.notification_callback := notification_callback
        this.startup_result := RabbitMaintenanceResult()
        this.context := RabbitAppContext(rime_api)
        this.started := false
        this.stopped := false
    }

    Start(maintenance := RABBIT_PARTIAL_MAINTENANCE, first_run := false, first_install_callback := 0) {
        if this.started || this.stopped {
            throw Error("A frontend runtime can only be started once.")
        }
        try {
            this.context.traits := this.CreateTraits()
            this.rime.setup(this.context.traits)
            this.rime.set_notification_handler(this.startup_result, 0)
            this.rime.initialize(this.context.traits)
            this.context.rime_initialized := true

            RabbitDebug(
                Format("runtime startup: maintenance={} first_run={}", maintenance, first_run),
                Format("RabbitFrontendRuntime.ahk:{}", A_LineNumber)
            )
            if !this.RunStartupMaintenance(maintenance, first_run, first_install_callback) {
                return false
            }
            if this.stopped {
                return false
            }

            this.context.session_id := this.rime.create_session()
            if !this.context.session_id {
                throw Error(RabbitI18n.Text("frontend.session_error"))
            }
            ; Opening a user dictionary can start recovery outside maintenance mode.
            ; Drain it before handing future jobs to the live notification handler.
            this.rime.join_maintenance_thread()
            this.rime.set_notification_handler(this.notification_callback, 0)
            RabbitDebug(
                Format("runtime startup: rime session created (id={})", this.context.session_id),
                Format("RabbitFrontendRuntime.ahk:{}", A_LineNumber)
            )

            this.PrepareRuntimeFiles()
            this.LoadRuntimeLocale()
            local loaded := this.LoadConfig()
            this.context.config := loaded.config
            if loaded.dark_mode {
                DarkMode.set(loaded.dark_mode)
            }

            this.context.candidate_box := this.CreateCandidateBox(loaded.style)
            this.context.status_tip := this.CreateStatusTip(loaded.style, this.context.config)
            this.context.runtime_state := this.CreateRuntimeState(
                this.rime,
                this.context.session_id,
                this.context.config
            )
            this.tray.BindRuntime(
                this.rime,
                this.context.session_id,
                this.context.candidate_box,
                this.context.config,
                this.context.runtime_state,
                this.context.status_tip
            )
            this.context.runtime_state.SetTray(this.tray)
            this.context.input := this.CreateInputController(
                this.rime,
                this.context.session_id,
                this.context.candidate_box,
                this.context.config,
                this.context.runtime_state,
                this.tray
            )
            this.context.appearance := this.CreateAppearanceController(
                this.rime,
                this.context.candidate_box,
                loaded.style,
                loaded.dark_mode,
                this.context.status_tip
            )

            ; Focus queries and hotkey changes can dispatch a nested shutdown.
            ; Never publish input or restart timers for an already released session.
            this.context.input.StartFocusMonitor()
            if this.stopped {
                return false
            }
            this.context.input.RegisterHotKeys()
            if this.stopped {
                return false
            }
            this.context.runtime_state.UpdateStateLabels()
            this.RefreshTrayStatus()
            this.context.appearance.Register()
            this.context.runtime_state.StartTimer()
            this.started := true
            return true
        } catch {
            this.Stop()
            throw
        }
    }

    CreateTraits() {
        return RabbitCreateTraits()
    }

    RunStartupMaintenance(maintenance, first_run, first_install_callback) {
        if maintenance = RABBIT_NO_MAINTENANCE {
            return true
        }
        RabbitUpdateMaintenanceTrayIcon()
        if first_run && first_install_callback {
            return first_install_callback.Call()
        }
        local full := maintenance = RABBIT_FULL_MAINTENANCE
        local started := this.rime.start_maintenance(full)
        if started {
            ; Both worker notifications may be delivered together at the end of join.
            try RabbitShowMaintenanceProgress()
            this.rime.join_maintenance_thread()
        }
        ; Only a partial check can legitimately return false when nothing changed.
        if full || started {
            this.startup_result.RequireCompletion()
        }
        return true
    }

    PrepareRuntimeFiles() {
        RabbitCleanOldLogs()
        RabbitCleanMisplacedConfigs()
    }

    LoadRuntimeLocale() {
        RabbitI18n.LoadConfig(this.rime)
    }

    LoadConfig() {
        return RabbitConfigLoader.Load(this.rime)
    }

    CreateCandidateBox(style) {
        return CandidateBox(style)
    }

    CreateStatusTip(style, config) {
        return RabbitStatusTip(style, config)
    }

    CreateRuntimeState(rime_api, session_id, config) {
        return RabbitRuntimeState(rime_api, session_id, config, this.tray.input_suspension)
    }

    CreateInputController(rime_api, session_id, candidate_box, config, runtime_state, tray) {
        return RabbitInputController(rime_api, session_id, candidate_box, config, runtime_state, tray,
            0, 0, tray.input_suspension)
    }

    CreateAppearanceController(rime_api, candidate_box, style, dark_mode, status_tip) {
        return RabbitAppearanceController(rime_api, candidate_box, style, dark_mode, status_tip)
    }

    RefreshTrayStatus() {
        local status := RabbitReadSessionStatus(this.rime, this.context.session_id)
        if status {
            this.tray.UpdateTip(status.schema_name, status.ascii_mode, status.full_shape, status.ascii_punct)
            this.tray.UpdateSchemaIcon(status.schema_id)
        }
    }

    Stop() {
        if this.stopped {
            return
        }
        this.stopped := true
        try {
            this.context.Dispose()
        } finally {
            this.tray.UnbindRuntime()
            this.started := false
        }
    }

    Dispose() {
        this.Stop()
    }
}
