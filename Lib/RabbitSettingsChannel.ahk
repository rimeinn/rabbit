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

; One private window per endpoint. No title lookup or global settings server.
class RabbitSettingsChannel {
    static WM_COPYDATA := 0x004A
    static PROTOCOL := 0x52535431 ; RST1
    static MAX_BYTES := 65536

    __New(token, receiver, peer_hwnd := 0) {
        if !RegExMatch(token, "^[a-f0-9]{32}$") {
            throw ValueError("Invalid settings token.")
        }
        this.token := token
        this.receiver := receiver
        this.peer_hwnd := peer_hwnd
        this.peer_pid := RabbitSettingsChannel.WindowPid(peer_hwnd)
        this.window := Gui("+ToolWindow -Caption", "")
        this.message_callback := this.OnCopyData.Bind(this)
        OnMessage(RabbitSettingsChannel.WM_COPYDATA, this.message_callback)
    }

    static WindowPid(hwnd) {
        local pid := 0
        if hwnd {
            DllCall("GetWindowThreadProcessId", "Ptr", hwnd, "UInt*", &pid)
        }
        return pid
    }

    Connected() {
        return this.peer_pid && RabbitSettingsChannel.WindowPid(this.peer_hwnd) = this.peer_pid
    }

    Send(command, args*) {
        if !this.window || !this.Connected() {
            return false
        }
        local payload := this.token . "`n" . command, field
        for field in args {
            if RegExMatch(field, "[`r`n]") {
                return false
            }
            payload .= "`n" . field
        }
        local size := (StrLen(payload) + 1) * 2
        if size > RabbitSettingsChannel.MAX_BYTES {
            return false
        }
        local data := Buffer(A_PtrSize * 3, 0), response := 0
        NumPut("UPtr", RabbitSettingsChannel.PROTOCOL, "UInt", size, data)
        NumPut("Ptr", StrPtr(payload), data, 2 * A_PtrSize)
        ; The resident can retry these notifications on its next poll. Avoid
        ; stalling the keyboard hook while a settings dialog is busy.
        local timeout := command = "show" || command = "resume" || command = "shutdown" ? 100 : 2000
        return DllCall("SendMessageTimeoutW", "Ptr", this.peer_hwnd, "UInt", RabbitSettingsChannel.WM_COPYDATA,
            "Ptr", this.window.Hwnd, "Ptr", data, "UInt", 0x2, "UInt", timeout, "UPtr*", &response) && response = 1
    }

    OnCopyData(sender, data, message, target) {
        if !this.window || target != this.window.Hwnd {
            return
        }
        if !data || !this.peer_pid || RabbitSettingsChannel.WindowPid(sender) != this.peer_pid
            || (this.peer_hwnd && sender != this.peer_hwnd)
            || NumGet(data, "UPtr") != RabbitSettingsChannel.PROTOCOL {
            return 0
        }
        local size := NumGet(data, A_PtrSize, "UInt"), ptr := NumGet(data, 2 * A_PtrSize, "Ptr")
        if !ptr || size < 2 || size > RabbitSettingsChannel.MAX_BYTES || Mod(size, 2)
            || NumGet(ptr, size - 2, "UShort") {
            return 0
        }
        local payload := StrGet(ptr, size // 2, "UTF-16")
        local fields := StrSplit(payload, "`n")
        if StrLen(payload) * 2 + 2 != size || fields.Length < 2 || fields.RemoveAt(1) !== this.token {
            return 0
        }
        if !this.peer_hwnd {
            if fields[1] != "hello" || fields.Length != 1 {
                return 0
            }
            this.peer_hwnd := sender
            return 1
        }
        return !!this.receiver.Call(fields*)
    }

    Dispose() {
        if this.window {
            OnMessage(RabbitSettingsChannel.WM_COPYDATA, this.message_callback, 0)
            this.window.Destroy()
            this.window := 0
            this.message_callback := 0
            this.receiver := 0
        }
    }
}
