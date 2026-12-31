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
#Include RabbitRimeBootstrap.ahk
#Include RabbitSettingsChannel.ahk
#Include RabbitSettingsController.ahk
#Include librime-ahk\rime_api.ahk

class RabbitSettingsApplication {
    controller := 0
    initialized := false
    completion_callback := 0
    resuming := false
    release_pending := false

    Run(args) {
        if args.Length != 5 || !IsInteger(args[1]) || !RegExMatch(args[4], "^[01]$") {
            throw ValueError("Expected a resident settings host.")
        }
        this.channel := RabbitSettingsChannel(args[2], this.Receive.Bind(this), Integer(args[1]))
        OnExit(this.Shutdown.Bind(this))
        if !this.channel.Send("hello") {
            throw Error("The settings host is unavailable.")
        }
        this.rime := this.CreateRimeApi(args[5])
        RabbitI18n.LoadStartupConfig(this.rime, RabbitUserDataPath() . "\build\rabbit.yaml")
        this.Initialize()
        this.controller := RabbitSettingsController(this.rime, this.SubmitMaintenance.Bind(this),
            this.channel.Send.Bind(this.channel, "language"))
        this.controller.window_callback := this.WindowChanged.Bind(this)
        this.controller.input_suspension := this
        if args[4] {
            this.controller.ShowInstallation(args[3])
        } else {
            this.controller.Show(args[3])
        }
        SetTimer(this.CheckHost.Bind(this), 250)
    }

    CreateRimeApi(required_version) {
        if !A_IsCompiled {
            return RimeApi(RabbitRimeBootstrap.Prepare())
        }
        ; The resident has already extracted the resources. Reuse its selection
        ; policy without embedding another installer or accepting a DLL path.
        if !RabbitRimeBootstrap.IsNumericVersion(required_version) {
            throw ValueError("Expected the embedded librime version.")
        }
        local selected := RabbitRimeBootstrap.SelectCandidate(
            RabbitRimeBootstrap.Candidates(), required_version, A_PtrSize * 8)
        if !selected {
            throw Error("The host's librime DLL is unavailable.")
        }
        RimeApi.rimeDll := selected.handle
        return RimeApi(selected.path)
    }

    Initialize() {
        ; Settings only need the configuration and levers APIs, never an input session.
        this.traits := RabbitCreateTraits()
        this.rime.setup(this.traits)
        this.rime.deployer_initialize(0)
        this.initialized := true
    }

    Finalize() {
        if this.initialized {
            this.initialized := false
            this.rime.finalize()
            this.traits := 0
        }
    }

    WindowChanged(hwnd) {
        if hwnd {
            if !this.channel.Send("ready", hwnd) {
                throw Error("The settings host did not accept the window.")
            }
        } else {
            this.channel.Send("closed")
            SetTimer(ExitApp, -1)
        }
    }

    CheckHost() {
        if !this.channel.Connected() {
            ExitApp()
        }
        if this.release_pending {
            this.SetRecording(false)
        }
    }

    SetRecording(enabled) {
        this.release_pending := false
        if !this.channel.Send("recording", enabled) {
            if enabled {
                throw Error("Cannot suspend input for key capture.")
            }
            this.release_pending := true
        }
    }

    SubmitMaintenance(command, args*) {
        if this.completion_callback || this.resuming {
            return false
        }
        local callback := args.Pop()
        if command = "deploy" || command = "install" {
            args[1] := args[1].Serialize()
        }
        if !this.channel.Send(command, args*) {
            return false
        }
        this.completion_callback := callback
        return true
    }

    Receive(command, args*) {
        switch command {
            case "show":
                if args.Length != 1 || this.resuming || !this.controller || !this.controller.window {
                    return false
                }
                SetTimer(this.ShowPage.Bind(this, args[1]), -1)
            case "prepare":
                if args.Length != 1 || this.resuming || !this.initialized {
                    return false
                }
                this.controller.BeginMaintenance(args[1])
                if !this.controller.PrepareForMaintenance() {
                    return false
                }
                this.Finalize()
            case "resume", "failed":
                if args.Length != 1 || this.resuming {
                    return false
                }
                ; Rebuilding pages or running a completion can show modal UI.
                ; Release the resident's SendMessage before invoking either.
                this.resuming := true
                SetTimer(this.Complete.Bind(this, command, args[1]), -1)
            case "shutdown":
                SetTimer(ExitApp, -1)
            default:
                return false
        }
        return true
    }

    ShowPage(page) {
        ; This one-shot timer must finish switching controls before a language
        ; reload can dispose them. A close may already have won the race.
        Thread("NoTimers")
        if this.controller.window && !this.controller.window.disposed {
            this.controller.Show(page)
        }
    }

    Complete(command, value) {
        local callback := this.completion_callback, resumed := command = "resume"
        local result := resumed ? Integer(value) : 1
        this.completion_callback := 0
        try {
            if resumed {
                ; A rejected preparation never detached the pages. Leave their
                ; drafts and busy state alone, but still complete the request.
                if !this.initialized {
                    this.Initialize()
                    this.controller.ResumeAfterMaintenance(result)
                }
            } else {
                this.controller.RuntimeResumeFailed(Error(value))
            }
        } finally {
            this.resuming := false
        }
        if callback {
            callback.Call(result, resumed)
        }
    }

    Shutdown(*) {
        try {
            if this.controller {
                this.controller.Dispose()
            }
            this.Finalize()
        } finally {
            this.channel.Dispose()
        }
    }
}
