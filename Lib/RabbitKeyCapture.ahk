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

#Include RabbitI18n.ahk
#Include RabbitKeyTable.ahk
#Include RabbitRimeHotkey.ahk

; Both recorders show the same Rime expression that will be saved.
; The policy decides whether a lone modifier or Escape is a meaningful binding.
class RabbitKeyCapture {
    hook := 0

    __New(suspension, policy) {
        this.suspension := suspension
        this.policy := policy
    }

    Toggle() {
        if this.hook {
            this.Cancel()
            return
        }
        this.record.Focus()
        local hook := InputHook("L0")
        ; Suppress modifiers too, so the existing suspend-exempt shortcut cannot fire.
        hook.KeyOpt("{All}", "NS")
        hook.OnKeyDown := this.OnKey.Bind(this, true)
        hook.OnKeyUp := this.OnKey.Bind(this, false)
        this.hook := hook
        try {
            this.held := Map()
            this.pending := ""
            this.invalid := false
            this.record.Text := RabbitI18n.Text("common.cancel")
            this.solo := ""
            this.BeginPreview()
            if this.suspension {
                this.suspension.SetRecording(true)
            }
            hook.Start()
        } catch {
            this.Cancel()
            throw
        }
    }

    BeginPreview() {
        this.edit.Value := RabbitI18n.Text("controls.hotkey_prompt")
    }

    Preview(combo, error_key := "") {
        this.edit.Value := error_key != "" ? RabbitI18n.Text(error_key) : combo
    }

    Cancel() {
        if !this.hook {
            return
        }
        local hook := this.hook
        this.hook := 0
        try {
            hook.Stop()
        } finally {
            if this.suspension {
                this.suspension.SetRecording(false)
            }
            this.Refresh()
        }
    }

    OnKey(down, hook, vk, sc) {
        if hook != this.hook {
            return
        }
        local key := GetKeyName(Format("vk{:02X}sc{:03X}", vk, sc))
        ; GetKeyName returns LControl/RControl, while KeyDef uses LCtrl/RCtrl.
        try {
            this.HandleKey(down, StrReplace(key, "Control", "Ctrl"))
        } catch {
            this.Cancel()
            throw
        }
    }

    HandleKey(down, key) {
        if down = this.held.Has(key) {
            return
        }
        if down {
            this.held[key] := true
            this.solo := this.held.Count = 1 ? this.policy.Standalone(key) : ""
        } else {
            this.held.Delete(key)
        }
        ; Keep Escape's release in the recorder too, even if the key repeats.
        if key = "Escape" && this.policy.escape_cancels {
            if !down {
                this.Cancel()
            }
            return
        }
        ; Freeze the chord at the first main key, independent of release order.
        if !this.held.Count {
            if this.pending != "" {
                this.Commit(this.pending)
            } else if !this.invalid && this.solo != "" {
                this.Commit(this.solo)
            } else {
                if !this.invalid {
                    this.Preview("", "controls.hotkey_main")
                }
                this.invalid := false
            }
            return
        }
        if this.pending != "" || this.invalid {
            return
        }
        local held_key, mask := 0
        for held_key in this.held {
            mask |= KeyDef.mask.Get(held_key, 0)
        }
        if KeyDef.modifier_code.Has(key) && !(mask & KeyDef.mask["Win"]) {
            this.Preview(RabbitRimeHotkey.Format(mask, "…"))
            return
        }
        local error_key := this.policy.Validate(mask, key)
        if error_key != "" {
            this.invalid := true
            this.Preview("", error_key)
            return
        }
        this.pending := RabbitRimeHotkey.Format(mask, StrLen(key) = 1 ? StrLower(key) : key)
        this.Preview(this.pending)
    }
}
