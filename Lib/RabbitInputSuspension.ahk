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

class RabbitInputSuspension {
    user_suspended := A_IsSuspended
    password_bypass_active := false
    remote_desktop_bypass_active := false
    resume_timer := 0
    held_vk := 0
    classifying_down := ""
    pending_releases := Map()
    space_down_replayed := false

    suspend_requested => this.user_suspended || this.password_bypass_active || this.remote_desktop_bypass_active

    BypassesKey(key) {
        return this.suspend_requested || A_IsSuspended || this.pending_releases.Has(key)
    }

    SetUserSuspended(enabled) {
        this.user_suspended := !!enabled
        this.Apply()
    }

    SetFocusBypass(password, remote_desktop) {
        ; Moving directly between two bypassed targets must not briefly resume the hook.
        local changed := this.password_bypass_active != !!password
            || this.remote_desktop_bypass_active != !!remote_desktop
        this.password_bypass_active := !!password
        this.remote_desktop_bypass_active := !!remote_desktop
        this.Apply()
        return changed
    }

    Apply() {
        local suspend_input := this.suspend_requested
        if suspend_input && !A_IsSuspended {
            ; The hook may already have swallowed and queued both transitions.
            ; Keep their callbacks eligible until the intercepted release is forwarded.
            if this.classifying_down != "" {
                this.pending_releases[this.classifying_down] := true
            }
            ; Unhandled plain Space is sent as Down-only until its release.
            if this.space_down_replayed {
                this.pending_releases["Space"] := true
            }
            if this.pending_releases.Count {
                return
            }
        }
        if !suspend_input && A_IsSuspended && this.HasHeldKey() {
            ; Keep a native down and its release on the same side of the hook.
            if !this.resume_timer {
                this.resume_timer := this.Apply.Bind(this)
                SetTimer(this.resume_timer, 15)
            }
            return
        }
        if this.resume_timer {
            SetTimer(this.resume_timer, 0)
            this.resume_timer := 0
        }
        this.held_vk := 0
        ; A focus callback can interrupt a Win32 query; apply the latest request.
        local desired := this.suspend_requested
        if A_IsSuspended != desired {
            Suspend(desired)
        }
    }

    HasHeldKey() {
        if this.held_vk && DllCall("GetAsyncKeyState", "Int", this.held_vk, "Short") < 0 {
            return true
        }
        ; Check keyboard VKs only. The low toggle bit and mouse buttons do not represent held keys here.
        Loop 0xFE - 7 {
            local vk := A_Index + 7
            if DllCall("GetAsyncKeyState", "Int", vk, "Short") < 0 {
                this.held_vk := vk
                return true
            }
        }
        return false
    }
}
