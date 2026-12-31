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

; A worker may drain more than one group of tasks before join returns.
; Copy borrowed strings during the callback and keep the first failure.
class RabbitMaintenanceResult {
    expected := false
    finished := false
    code := 1
    session_id := 0
    detail := ""

    ; A later dictionary recovery must not turn a missing deployment result into success.
    RequireCompletion() {
        this.expected := true
        this.finished := true
    }

    Call(context_object, session_id, message_type, message_value) {
        if StrGet(message_type, "UTF-8") != "deploy" || (this.finished && this.code) {
            return
        }
        this.expected := true
        local value := StrGet(message_value, "UTF-8")
        if value != "start" {
            this.finished := true
            this.code := value = "success" ? 0 : 1
            this.session_id := session_id
            this.detail := value
        }
    }
}
