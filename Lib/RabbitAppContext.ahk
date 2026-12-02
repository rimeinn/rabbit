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

class RabbitAppContext {
    __New(rime_api) {
        this.rime := rime_api
        this.traits := 0
        this.session_id := 0
        this.candidate_box := 0
        this.status_tip := 0
        this.config := 0
        this.rime_initialized := false
        this.input := 0
        this.runtime_state := 0
        this.appearance := 0
        this.disposed := false
    }

    Dispose() {
        local owners, owner, window, cleanup_error
        if this.disposed {
            return
        }
        this.disposed := true
        RabbitDebug(
            Format(
                "disposing app context: input={} runtime_state={} appearance={} candidate_box={} status_tip={} session={} rime_initialized={}",
                !!this.input,
                !!this.runtime_state,
                !!this.appearance,
                !!this.candidate_box,
                !!this.status_tip,
                this.session_id,
                this.rime_initialized
            ),
            Format("RabbitAppContext.ahk:{}", A_LineNumber)
        )
        ; Release every initialized owner before destroying its Rime session, including on partial startup.
        owners := [this.input, this.runtime_state, this.appearance]
        for window in [this.candidate_box, this.status_tip] {
            if window && HasMethod(window, "Dispose") {
                owners.Push(window)
            }
        }
        for owner in owners {
            if !owner {
                continue
            }
            try {
                owner.Dispose()
            } catch Any as err {
                cleanup_error := err
            }
        }
        try {
            if this.session_id {
                this.rime.destroy_session(this.session_id)
            }
        } finally {
            if this.rime_initialized {
                this.rime.finalize()
            }
        }
        if IsSet(cleanup_error) {
            throw cleanup_error
        }
    }
}
