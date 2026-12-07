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

; Controls and drafts survive maintenance. Only the model owns native resources.
class RabbitModelSettingsPage {
    model := 0
    dirty := false

    __New(owner) {
        this.owner := owner
    }

    EnsureSettings() {
        local workflow := this.owner.workflow, factory := this.factory_method
        if this.model {
            return true
        }
        if !workflow || !HasMethod(workflow, factory) {
            this.status.Value := RabbitI18n.Text(this.unavailable_key)
            return false
        }
        try {
            this.Resume()
            if !this.dirty {
                this.PopulateSettings()
            }
            return true
        } catch as err {
            this.DetachModel()
            this.status.Value := err.Message
            return false
        }
    }

    Resume() {
        local factory := this.factory_method
        this.model := this.owner.workflow.%factory%()
    }

    DetachModel() {
        local model := this.model
        this.model := 0
        if model {
            model.Dispose()
        }
    }

    Dispose() {
        try {
            this.DetachModel()
        } finally {
            this.owner := 0
        }
    }
}
