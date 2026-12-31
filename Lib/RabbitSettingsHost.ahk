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

#Include RabbitCommandLine.ahk
#Include RabbitCommon.ahk
#Include RabbitDeploymentCoordinator.ahk
#Include RabbitDeploymentPlan.ahk
#Include RabbitMaintenanceIpc.ahk
#Include RabbitRimeBootstrap.ahk
#Include RabbitSettingsChannel.ahk

; Only this proxy and the small message protocol belong to the resident frontend.
class RabbitSettingsHost {
    input_suspension := 0
    process := 0
    channel := 0
    window_hwnd := 0
    pending_show := 0
    pending_resume := 0
    installing := false
    closing := false
    operation := ""
    disposed := false

    __New(maintenance_callback, language_callback) {
        this.maintenance_callback := maintenance_callback
        this.language_callback := language_callback
        this.poll_callback := this.Poll.Bind(this)
    }

    ShowInstallation(page_id := "input-schemes") {
        this.installing := true
        return this.Show(page_id)
    }

    Show(page_id := "") {
        if this.disposed {
            return false
        }
        this.pending_show := {page: this.installing ? "input-schemes" : page_id}
        return this.FlushShow()
    }

    FlushShow() {
        if !this.pending_show || this.operation || this.pending_resume {
            return true
        }
        if this.process && !this.process.IsRunning() {
            this.Disconnect()
        }
        local page := this.pending_show.page
        if this.process {
            if this.closing || !this.window_hwnd {
                return true
            }
            DllCall("AllowSetForegroundWindow", "UInt", this.process.pid)
            if !this.channel.Send("show", page) {
                return false
            }
            this.pending_show := 0
            return true
        }
        this.pending_show := 0
        this.Launch(page)
        return true
    }

    Launch(page) {
        local command := A_IsCompiled
            ? [A_ScriptFullPath, "/script", "/ErrorStdOut", "*SETTINGS"]
            : [A_AhkPath, "/ErrorStdOut", A_ScriptDir . "\RabbitSettings.ahk"]
        local token := RabbitCreateIpcToken(), pid := 0
        this.channel := RabbitSettingsChannel(token, this.Receive.Bind(this))
        ; Publish the child's PID before accepting its first WM_COPYDATA.
        local previous := Critical("On")
        try {
            command.Push(this.channel.window.Hwnd, token, page, this.installing,
                A_IsCompiled ? RabbitRimeBootstrap.EmbeddedVersion() : "")
            Run(RabbitBuildCommandLine(command), A_ScriptDir, , &pid)
            this.channel.peer_pid := pid
            this.process := RabbitWorkerProcess(pid)
            DllCall("AllowSetForegroundWindow", "UInt", pid)
            SetTimer(this.poll_callback, 200)
        } catch {
            this.Disconnect()
            throw
        } finally {
            Critical(previous)
        }
    }

    Receive(command, args*) {
        switch command {
            case "ready":
                if args.Length != 1 || !IsInteger(args[1])
                    || RabbitSettingsChannel.WindowPid(args[1]) != this.process.pid {
                    return false
                }
                this.window_hwnd := Integer(args[1])
                return true
            case "closed":
                if args.Length {
                    return false
                }
                this.closing := true
                this.window_hwnd := 0
                return true
            case "recording":
                if args.Length != 1 || !RegExMatch(args[1], "^[01]$") || (this.operation && args[1]) {
                    return false
                }
                this.input_suspension.SetRecording(Integer(args[1]))
                return true
            case "language":
                if args.Length {
                    return false
                }
                this.language_callback.Call()
                return true
            case "deploy", "install":
                if args.Length != 1 {
                    return false
                }
                local plan
                try {
                    plan := RabbitDeploymentPlan.Parse(args[1])
                } catch ValueError {
                    return false
                }
                if command = "install" && (!this.installing || !plan.full_workspace_required
                    || !plan.rabbit_config_changed) {
                    return false
                }
                return !plan.IsEmpty() && this.maintenance_callback.Call(command, plan)
            case "sync":
                return !args.Length && this.maintenance_callback.Call(command)
            case "dictionary":
                if args.Length != 3 {
                    return false
                }
                local options := RabbitWorkerOptions()
                options.dictionary_action := args[1]
                options.dictionary_name := args[2]
                options.path := args[3]
                try {
                    options.ValidateDictionary()
                } catch ValueError {
                    return false
                }
                return this.maintenance_callback.Call(command, args*)
        }
        return false
    }

    BeginMaintenance(operation) {
        ; The coordinator schedules PrepareForMaintenance after the sender returns.
        ; Never synchronously call the child back inside its submission.
        this.operation := operation
    }

    PrepareForMaintenance() {
        return !this.process || !this.process.IsRunning() || this.closing
            || (this.window_hwnd && !this.pending_resume && !this.input_suspension.recording
                && this.channel.Send("prepare", this.operation))
    }

    ResumeAfterMaintenance(result) {
        if this.operation = "install" && !result {
            this.installing := false
        }
        this.operation := ""
        if this.window_hwnd && !this.pending_resume && !this.channel.Send("resume", result) {
            this.pending_resume := {result: result}
        }
        ; A launch error must not report a failed restart of a healthy input session.
        if this.pending_show && !this.process {
            SetTimer(this.poll_callback, -1)
        }
    }

    RuntimeResumeFailed(err) {
        if this.window_hwnd {
            this.channel.Send("failed", RegExReplace(err.Message, "[`r`n]+", " "))
        }
    }

    Poll() {
        if this.process && !this.process.IsRunning() {
            local code := this.process.ExitCode()
            this.Disconnect()
            if code {
                RabbitError("Settings process exited with code " . code, "RabbitSettingsHost.ahk")
            }
        }
        if this.pending_resume && this.channel.Send("resume", this.pending_resume.result) {
            this.pending_resume := 0
        }
        this.FlushShow()
    }

    Disconnect() {
        SetTimer(this.poll_callback, 0)
        if this.channel {
            this.channel.Dispose()
            this.channel := 0
        }
        if this.process {
            this.process.Close()
            this.process := 0
        }
        this.window_hwnd := 0
        this.pending_resume := 0
        this.closing := false
        if this.input_suspension && this.input_suspension.recording {
            this.input_suspension.SetRecording(false)
        }
    }

    Dispose() {
        if this.disposed {
            return
        }
        this.disposed := true
        this.pending_show := 0
        if this.channel {
            this.channel.Send("shutdown")
        }
        this.Disconnect()
        this.poll_callback := 0
        this.maintenance_callback := 0
        this.language_callback := 0
    }
}
