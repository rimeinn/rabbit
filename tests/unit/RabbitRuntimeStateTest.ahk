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

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitConfigSnapshot.ahk
#Include ..\..\Lib\RabbitRuntimeState.ahk

RunTest("per-process ASCII mode restores presets and user choices", TestRuntimeProcessAscii.Bind())
RunTest("runtime timers release their owner and can restart", TestRuntimeTimerLifetime)

TestRuntimeTimerLifetime() {
    local runtime := RabbitRuntimeTimerProbe(0, 0, RabbitConfigSnapshot())
    RabbitRuntimeTimerProbe.released := false
    runtime.Dispose()
    Loop 2 {
        try {
            runtime.StartTimer()
            runtime.StartTimer()
            runtime.BeginTrayIconClick()
            runtime.BeginTrayIconClick()
            AssertTrue(runtime.timer_callback && runtime.tray_click_timeout_callback, "Runtime timers failed to start.")
        } finally {
            runtime.Dispose()
        }
        AssertTrue(!runtime.timer_callback && !runtime.tray_click_timeout_callback, "Runtime timers stayed active.")
    }
    runtime.EndTrayIconClick()
    runtime.Dispose()
    runtime := 0
    AssertTrue(RabbitRuntimeTimerProbe.released, "A runtime timer retained its owner.")
}

class RabbitRuntimeTimerProbe extends RabbitRuntimeState {
    static released := false

    __Delete() {
        RabbitRuntimeTimerProbe.released := true
    }
}

TestRuntimeProcessAscii() {
    local rime := RabbitProcessAsciiRimeProbe()
    local config := RabbitConfigSnapshot(Map("app_options", Map(
        "code.exe", Map("ascii_mode", true),
        "editor.exe", Map("ascii_mode", false)
    )))
    local runtime := RabbitRuntimeState(rime, 1, config)
    try {
        runtime.UpdateWinAscii(, , "code.exe")
        AssertTrue(rime.ascii_mode, "The first visit ignored the configured ASCII mode.")
        runtime.UpdateWinAscii(, , "code.exe")
        AssertEqual(1, rime.writes, "An unchanged process mode was written twice.")
        runtime.UpdateWinAscii(, , "editor.exe")
        AssertTrue(!rime.ascii_mode, "The explicit false preset did not restore Chinese input.")
        runtime.UpdateWinAscii(, , "code.exe")
        AssertTrue(rime.ascii_mode, "Switching back to the first process lost its mode.")
        runtime.UpdateWinAscii(, , "CODE.EXE")
        AssertTrue(!rime.ascii_mode, "An unknown case-sensitive process key did not default to Chinese input.")

        ; Input and tray notifications arrive after Rime has changed the option.
        runtime.UpdateWinAscii(false, true, "code.exe")
        rime.ascii_mode := true
        runtime.UpdateWinAscii(true, true, "editor.exe")
        AssertEqual(4, rime.writes, "Remembering a user change rewrote the Rime option.")
        runtime.UpdateWinAscii(, , "code.exe")
        AssertTrue(!rime.ascii_mode, "An explicit false user choice was replaced by the configured preset.")
        runtime.UpdateWinAscii(, , "editor.exe")
        AssertTrue(rime.ascii_mode, "A true user choice was replaced by the configured false preset.")
    } finally {
        runtime.Dispose()
    }
}

class RabbitProcessAsciiRimeProbe {
    ascii_mode := false
    writes := 0

    get_option(session_id, option) {
        return this.ascii_mode
    }

    set_option(session_id, option, value) {
        this.ascii_mode := !!value
        this.writes++
    }
}
