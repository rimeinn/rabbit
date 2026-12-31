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
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitConfigSnapshot.ahk
#Include ..\..\Lib\RabbitHotkeyRecorder.ahk
#Include ..\..\Lib\RabbitRimeKeyRecorder.ahk
#Include ..\..\Lib\RabbitInput.ahk
#Include ..\..\Lib\RabbitInputHotkeys.ahk
#Include ..\..\Lib\RabbitInputTarget.ahk
#Include ..\..\Lib\RabbitKeyTable.ahk
#Include ..\..\Lib\RabbitPasswordField.ahk
#Include ..\..\Lib\RabbitTrayMenu.ahk

if A_Args.Length {
    RunTest("native keyboard messages", TestHookOnDesktop.Bind(A_Args[1], A_Args.Length > 1))
} else {
    RunTest("hotkey recording with active input hooks", RunOnTestDesktop.Bind(true))
    RunTest("password bypass and manual suspension with real keyboard hooks", RunOnTestDesktop)
}
ExitApp(test_failure_count ? 1 : 0)

; SendInput routes to the input desktop. A hidden GUI or ControlSend would bypass
; the very hook suppression this test exercises. Only the child installs hotkeys.
RunOnTestDesktop(recording := false) {
    local name := "RabbitPasswordHooks" . DllCall("GetCurrentProcessId", "UInt") . "_" . A_TickCount
    local original := DllCall("OpenInputDesktop", "UInt", 0, "Int", 0, "UInt", 0x101, "Ptr")
    local desktop := 0, child := 0, switched := false
    local log := A_Temp . "\" . name . ".log", runner_log := EnvGet("RABBIT_TEST_LOG_FILE")
    try {
        AssertEqual("Default", DesktopName(original), "An interactive default desktop is required.")
        desktop := DllCall("CreateDesktopW", "Str", name, "Ptr", 0, "Ptr", 0, "UInt", 0, "UInt", 0x10000000,
            "Ptr", 0, "Ptr")
        AssertTrue(desktop, "Failed to create the test desktop.")
        local startup := Buffer(A_PtrSize = 8 ? 104 : 68, 0), process := Buffer(2 * A_PtrSize + 8, 0)
        NumPut("UInt", startup.Size, startup)
        NumPut("Ptr", StrPtr(name), startup, 2 * A_PtrSize)
        local command := '"' . A_AhkPath . '" /ErrorStdOut "' . A_ScriptFullPath . '" ' . name
            . (recording ? " record" : "")
        EnvSet("RABBIT_TEST_LOG_FILE", log)
        if !DllCall("CreateProcessW", "Str", A_AhkPath, "Str", command, "Ptr", 0, "Ptr", 0, "Int", 0, "UInt", 0,
            "Ptr", 0, "Str", A_ScriptDir, "Ptr", startup, "Ptr", process) {
            throw OSError()
        }
        child := NumGet(process, 0, "Ptr")
        DllCall("CloseHandle", "Ptr", NumGet(process, A_PtrSize, "Ptr"))
        switched := DllCall("SwitchDesktop", "Ptr", desktop)
        AssertTrue(switched, "Failed to activate the test desktop.")
        AssertEqual(0, DllCall("WaitForSingleObject", "Ptr", child, "UInt", 12000), "The hook test timed out.")
        local code := 1
        AssertTrue(DllCall("GetExitCodeProcess", "Ptr", child, "UInt*", &code), "Failed to read child exit status.")
        if code || !FileExist(log) || !InStr(FileRead(log), "PASS: native keyboard messages") {
            throw Error(FileExist(log) ? FileRead(log) : "No result from the hook test child.")
        }
    } finally {
        EnvSet("RABBIT_TEST_LOG_FILE", runner_log)
        if child {
            if DllCall("WaitForSingleObject", "Ptr", child, "UInt", 0) = 0x102 {
                DllCall("TerminateProcess", "Ptr", child, "UInt", 1)
            }
            DllCall("CloseHandle", "Ptr", child)
        }
        if switched && InputDesktopName() = name {
            DllCall("SwitchDesktop", "Ptr", original)
        }
        if desktop {
            DllCall("CloseDesktop", "Ptr", desktop)
        }
        if original {
            DllCall("CloseDesktop", "Ptr", original)
        }
        if FileExist(log) {
            FileDelete(log)
        }
    }
}

DesktopName(handle) {
    local text := Buffer(512), bytes := 0
    return handle && DllCall("GetUserObjectInformationW", "Ptr", handle, "Int", 2, "Ptr", text,
        "UInt", text.Size, "UInt*", &bytes) ? StrGet(text) : ""
}

InputDesktopName() {
    local handle := DllCall("OpenInputDesktop", "UInt", 0, "Int", 0, "UInt", 1, "Ptr")
    try {
        return DesktopName(handle)
    } finally {
        if handle {
            DllCall("CloseDesktop", "Ptr", handle)
        }
    }
}

TestHookOnDesktop(name, recording) {
    local desktop := DllCall("GetThreadDesktop", "UInt", DllCall("GetCurrentThreadId"), "Ptr")
    AssertTrue(RegExMatch(name, "^RabbitPasswordHooks\d+_\d+$") && DesktopName(desktop) == name,
        "Refusing to install test hooks outside the private desktop.")
    local test_gui := Gui("+AlwaysOnTop +ToolWindow", "Rabbit keyboard hook test")
    local plain := test_gui.AddEdit("w200"), password := test_gui.AddEdit("Password w200")
    local hotkeys := RabbitInputHotkeys()
    hotkeys.AddBinding("Shift_L", "key_binder")
    hotkeys.AddBinding("Release+Shift_L", "key_binder")
    hotkeys.Finalize()
    local config := RabbitConfigSnapshot(Map("input_hotkeys", hotkeys, "suspend_hotkey", "Control+Space",
        "show_tips", false))
    local rime := RabbitHookRimeProbe(), tray := RabbitHookTrayProbe(rime, 1, 0, config, {}, 0, 0)
    local detector := RabbitPasswordFieldDetector(), enter_on_classification := false
    local input := CreateInput()
    local messages := [], observer := RecordMessage, held := Map(), still_pressed
    local recorder := 0, rime_recorder := 0
    try {
        if recording {
            recorder := RabbitHotkeyRecorder(test_gui, 12, 90, (*) => 0, tray.input_suspension)
            recorder.SetVisible(true)
            test_gui.input_suspension := tray.input_suspension
            rime_recorder := RabbitRimeKeyRecorder(test_gui, test_gui.AddEdit("x12 y168 w200"),
                test_gui.AddButton("x218 y168 w100", "Record"))
        }
        test_gui.Show("AutoSize")
        WinActivate("ahk_id " . test_gui.Hwnd)
        AssertTrue(WinWaitActive("ahk_id " . test_gui.Hwnd, , 2), "Private test window did not activate.")
        password.Focus()
        input.StartFocusMonitor()
        input.RegisterHotKeys()
        AssertTrue(A_IsSuspended && input.password_bypass_active, "Startup in a password field did not bypass input.")
        OnMessage(0x100, observer)
        OnMessage(0x101, observer)

        local h := 0x48, space := 0x20, shift := 0x10, ctrl := 0x11
        if recording {
            Focus(plain, false)
            WaitForResume()
            TestRecorder()
            return
        }
        local lower := GetKeyState("CapsLock", "T") ? "H" : "h"
        Press(h)
        Release(h)
        Press(space)
        Release(space)
        AssertTrue(password.Value == lower . " ", "Password Edit did not receive one letter and one space.")
        AssertPair(h, true)
        AssertPair(space, true)
        messages := []
        Press(shift)
        AssertEqual(0, Count(shift, 0x101), "Shift was released before the test released it.")
        AssertTrue(GetKeyState("LShift"), "Left Shift was not logically held down.")
        Press(h)
        Release(h)
        Release(shift)
        AssertPair(shift, true)
        AssertPair(h, true)
        AssertTrue(password.Value == lower . " " . (lower == "h" ? "H" : "h"), "Shift did not modify the letter.")
        AssertEqual(0, rime.calls, "Rime saw a password key.")

        ; A press delivered natively in a password field still needs its release when interception resumes.
        local key
        for key in [space, shift] {
            messages := []
            Press(key)
            Focus(plain, false)
            AssertEqual(0, Count(key, 0x101), "Leaving the password field prematurely released a held key.")
            Release(key)
            AssertPair(key)
            AssertTrue(!GetKeyState(key = space ? "Space" : "LShift"), "The key stayed down across the focus change.")
            AssertEqual(0, rime.calls, "The release of a native password key reached Rime after focus left.")
            WaitForResume()
            Focus(password, true)
        }
        ; Conversely a plain Space replayed by Rabbit is Down-only until the physical release.
        Focus(plain, false)
        messages := []
        Press(space)
        local normal_calls := rime.calls
        AssertEqual(1, normal_calls, "The normal Space down did not reach Rime exactly once.")
        Focus(password, true)
        AssertEqual(0, Count(space, 0x101), "Entering the password field prematurely released Space.")
        Press(space)
        AssertEqual(2, Count(space, 0x100), "An autorepeated Space down was lost after entering a password field.")
        AssertEqual(0, Count(space, 0x101), "An autorepeat released Space before the physical release.")
        Release(space)
        AssertEqual(2, Count(space, 0x100), "Space release produced an extra key-down.")
        AssertEqual(1, Count(space, 0x101), "The autorepeated Space did not receive its single final release.")
        AssertEqual(normal_calls, rime.calls, "The Space release in the password field reached Rime.")
        AssertTrue(A_IsSuspended, "The input group did not suspend after the held Space was released.")

        ToggleShortcut()
        AssertTrue(tray.input_suspension.user_suspended && A_IsSuspended, "Exempt shortcut did not pause in password Edit.")
        Focus(plain, false)
        messages := []
        Press(h)
        Release(h)
        AssertPair(h, true)
        AssertEqual(normal_calls, rime.calls, "Leaving the password field canceled manual pause.")
        Focus(password, true)
        ToggleShortcut()
        AssertTrue(!tray.input_suspension.user_suspended && A_IsSuspended,
            "Resuming in a password field re-enabled input interception.")
        messages := []
        Press(h)
        Release(h)
        AssertPair(h, true)
        AssertEqual(normal_calls, rime.calls, "Resuming in a password field let a key reach Rime.")
        Focus(plain, false)
        WaitForResume()
        messages := []
        Press(h)
        Release(h)
        AssertEqual(normal_calls + 2, rime.calls, "Normal h down/up were not restored.")
        AssertEqual(0, Count(h, 0x100), "A key handled by Rime was also delivered to the Edit.")
        messages := []
        Press(shift)
        Release(shift)
        AssertEqual(0, Count(shift, 0x100), "A Shift consumed by the key binder reached the Edit.")
        AssertEqual(0xffe1, rime.events[-1].code, "The original left Shift binding did not reach Rime.")
        ToggleShortcut()
        AssertTrue(tray.input_suspension.user_suspended && A_IsSuspended,
            "The shortcut did not pause input in the ordinary Edit.")
        ; Change the same modifier from a consumed key-binder action to a pass-through
        ; ASCII switch. A simulated Shift consumed by the hook cannot modify the next key.
        input.Dispose()
        hotkeys := RabbitInputHotkeys()
        hotkeys.AddBinding("Shift_L", "ascii")
        hotkeys.Finalize()
        config := RabbitConfigSnapshot(Map("input_hotkeys", hotkeys, "suspend_hotkey", "Control+Space",
            "show_tips", false))
        input := CreateInput()
        input.StartFocusMonitor()
        input.RegisterHotKeys()
        AssertTrue(tray.input_suspension.user_suspended && A_IsSuspended, "Input replacement lost manual pause.")
        ToggleShortcut()
        WaitForResume()
        AssertTrue(!tray.input_suspension.user_suspended, "The shortcut could not resume a manual pause.")

        ; Use the unbound right Shift to exercise a genuinely native held modifier.
        local right_shift := 0xA1
        normal_calls := rime.calls
        messages := []
        password.Value := ""
        Press(right_shift)
        AssertTrue(GetKeyState("RShift") && Count(shift, 0x100) = 1, "The Edit did not receive native Shift down.")
        Focus(password, true)
        AssertTrue(GetKeyState("RShift") && !Count(shift, 0x101), "Focus change released a native held Shift.")
        Press(h)
        Release(h)
        Release(right_shift)
        AssertEqual(normal_calls, rime.calls, "The password chord reached Rime.")
        AssertTrue(password.Value == (lower == "h" ? "H" : "h"), "Shift held across focus did not modify the letter.")
        AssertPair(shift, true)
        AssertPair(h, true)

        ; Here the native down was suppressed before target classification moved focus.
        local queued_tap
        for queued_tap in [false, true] {
            Focus(plain, false)
            WaitForResume()
            messages := []
            password.Value := ""
            enter_on_classification := true
            if queued_tap {
                ; Let both transitions reach the hook before either callback can change focus.
                local previous_critical := Critical()
                try {
                    Inject(h, false, true)
                } finally {
                    Critical(previous_critical)
                }
                Sleep(75)
            } else {
                Press(h)
                AssertEqual(0, Count(h, 0x101), "The interrupted letter was released before its physical key-up.")
                Release(h)
            }
            AssertTrue(!enter_on_classification && input.password_bypass_active, "The h callback did not change focus.")
            AssertEqual(normal_calls, rime.calls, "The interrupted letter reached Rime.")
            AssertTrue(password.Value == lower, "The interrupted letter was not forwarded once to the password field.")
            AssertPair(h)
            AssertTrue(A_IsSuspended, "The input group did not suspend after the interrupted key was released.")
        }

        ; These shifted hotkeys were missing from the original nightly incident.
        Focus(plain, false)
        WaitForResume()
        local vk, code, event, masks, shift_mask := KeyDef.mask["Shift"] | (lower == "H" ? KeyDef.mask["Lock"] : 0)
        for vk, code in Map(0x46, Ord("F"), 0x0d, 0xff0d) {
            rime.events := []
            messages := []
            Press(shift)
            AssertEqual(1, Count(shift, 0x100), "The replacement ASCII switch did not pass Shift through.")
            Press(vk)
            Release(vk)
            Release(shift)
            masks := []
            for event in rime.events {
                if event.code = code {
                    masks.Push(event.mask)
                }
            }
            AssertEqual(2, masks.Length, Format("Left Shift + vk {:02X} did not reach Rime twice.", vk))
            AssertEqual(shift_mask, masks[1], "The restored shifted key-down had the wrong mask.")
            AssertEqual(shift_mask | KeyDef.mask["Up"], masks[2], "The restored shifted key-up had the wrong mask.")
            AssertEqual(0, Count(vk, 0x100), "A restored shifted key handled by Rime also reached the Edit.")
        }
    } finally {
        if recorder {
            recorder.Dispose()
        }
        if rime_recorder {
            rime_recorder.Cancel()
        }
        OnMessage(0x100, observer, 0)
        OnMessage(0x101, observer, 0)
        input.Dispose()
        if InputDesktopName() == name && WinActive("ahk_id " . test_gui.Hwnd) {
            for key, still_pressed in held.Clone() {
                ; A lost native release can leave Rabbit's replay down even after the injected tap completed.
                if still_pressed || DllCall("GetAsyncKeyState", "Int", key, "Short") < 0 {
                    Release(key)
                }
            }
        }
        test_gui.Destroy()
    }

    CreateInput() {
        return RabbitInputController(
            rime, 1, {}, config, {}, tray, { Classify: Classify },
            { IsFocusedPasswordField: (*) => detector.IsNativePasswordField(DllCall("GetFocus", "Ptr")) },
            tray.input_suspension
        )
    }

    TestRecorder() {
        local before := rime.calls, alt := 0x12, a := 0x41, escape := 0x1B, f12 := 0x7B
        recorder.Toggle()
        Press(ctrl)
        Press(space)
        AssertTrue(recorder.edit.Value == "Control+space", "Preview did not use the Rime space name.")
        Release(ctrl)
        AssertTrue(recorder.hook, "Recording finished before the main key was released.")
        Release(space)
        WaitForResume()
        AssertTrue(recorder.Value == "Control+space" && recorder.tag.button.Text == recorder.Value,
            "The recorded toggle differs from the preview.")
        AssertTrue(!tray.input_suspension.user_suspended, "Recording triggered a manual pause.")
        recorder.Toggle()
        Press(ctrl)
        Press(alt)
        Release(ctrl)
        Release(alt)
        AssertTrue(recorder.hook && recorder.Value == "Control+space", "Modifiers alone changed the draft.")
        Press(ctrl)
        Press(shift)
        Press(f12)
        Release(f12)
        Release(shift)
        Release(ctrl)
        WaitForResume()
        AssertEqual("Control+Shift+F12", recorder.Value, "A chord containing Shift was misidentified.")
        recorder.Toggle()
        Press(alt)
        Press(a)
        Press(a)
        Release(a)
        Release(alt)
        WaitForResume()
        AssertEqual("Alt+a", recorder.Value, "Alt plus a letter was not captured.")
        recorder.Toggle()
        Press(escape)
        Release(escape)
        WaitForResume()
        AssertTrue(!recorder.hook && recorder.Value = "Alt+a", "Escape did not restore the old shortcut.")
        rime_recorder.Toggle()
        Press(escape)
        Release(escape)
        WaitForResume()
        AssertEqual("Escape", rime_recorder.edit.Value, "Escape could not be bound in Rime.")
        rime_recorder.Toggle()
        Press(shift)
        Release(shift)
        WaitForResume()
        AssertEqual("Shift_L", rime_recorder.edit.Value, "A single Shift lost its side.")
        rime_recorder.Toggle()
        Press(ctrl)
        Press(0xDB)
        AssertTrue(rime_recorder.edit.Value == "Control+bracketleft", "The preview replaced the Rime key name.")
        Release(0xDB)
        Release(ctrl)
        WaitForResume()
        AssertEqual("Control+bracketleft", rime_recorder.edit.Value, "Rime punctuation was not encoded.")
        AssertEqual(before, rime.calls, "A recorded key reached Rime.")
        input.Dispose()
        local replacement := RabbitConfigSnapshot(Map("suspend_hotkey", recorder.Value, "show_tips", false))
        input := RabbitInputController(rime, 1, {}, replacement, {}, tray, { Classify: Classify },
            0, tray.input_suspension)
        input.RegisterHotKeys()
        Press(alt)
        Press(a)
        Release(a)
        Release(alt)
        AssertTrue(tray.input_suspension.user_suspended, "Recorded Alt shortcut did not disable Rabbit.")
        recorder.Toggle()
        plain.Focus()
        Sleep(60)
        AssertTrue(!recorder.hook && A_IsSuspended, "Losing focus cleared the user's pause or left capture active.")
        Press(alt)
        Press(a)
        Release(a)
        Release(alt)
        WaitForResume()
    }

    Classify(*) {
        if enter_on_classification {
            enter_on_classification := false
            Focus(password, true)
        }
        return RabbitInputTarget.YES
    }
    Focus(field, expected_bypass) {
        field.Focus()
        input.UpdatePasswordBypass()
        AssertEqual(expected_bypass, input.password_bypass_active, "Native Edit focus did not update bypass state.")
    }
    WaitForResume() {
        local started := A_TickCount
        while A_IsSuspended && A_TickCount - started < 500 {
            Sleep(10)
        }
        AssertTrue(!A_IsSuspended, "The input group did not resume after the held key was released.")
    }
    Press(key) => Inject(key, false)
    Release(key) => Inject(key, true)
    ToggleShortcut() {
        local field := DllCall("GetFocus", "Ptr") = password.Hwnd ? password : plain
        local previous_text := field.Value
        Press(ctrl)
        Press(space)
        Release(space)
        Release(ctrl)
        AssertTrue(!GetKeyState("Space") && !GetKeyState("Ctrl"), "A suspend shortcut key stayed pressed.")
        AssertTrue(field.Value == previous_text, "The exempt suspend shortcut inserted a character.")
    }
    Inject(key, up, queued_tap := false) {
        local focus := DllCall("GetFocus", "Ptr")
        AssertTrue(InputDesktopName() == name && WinActive("ahk_id " . test_gui.Hwnd)
            && (focus = plain.Hwnd || focus = password.Hwnd || (recorder && focus = recorder.record.Hwnd)
                || (rime_recorder && focus = rime_recorder.record.Hwnd)),
            "Private test field lost focus before SendInput.")
        local stride := A_PtrSize = 8 ? 40 : 28
        local sequence := queued_tap ? [false, true] : [up]
        local events := Buffer(stride * sequence.Length, 0)
        local vk := key = shift ? 0xA0 : key = ctrl ? 0xA2 : key
        local scan := DllCall("MapVirtualKeyW", "UInt", vk, "UInt", 0, "UInt")
        local index, release, offset
        for index, release in sequence {
            offset := (index - 1) * stride
            NumPut("UInt", 1, events, offset)
            offset += A_PtrSize
            NumPut("UShort", scan, events, offset + 2)
            NumPut("UInt", release ? 0xA : 0x8, events, offset + 4)
            NumPut("UPtr", 0x524254, events, offset + (A_PtrSize = 8 ? 16 : 12))
        }
        local sent := DllCall("SendInput", "UInt", sequence.Length, "Ptr", events, "Int", stride, "UInt")
        if sent {
            held[key] := !sequence[sent]
        }
        AssertEqual(sequence.Length, sent, "SendInput failed.")
        Sleep(45)
    }
    RecordMessage(vk, lp, msg, hwnd) {
        if hwnd = plain.Hwnd || hwnd = password.Hwnd {
            messages.Push({ vk: vk, msg: msg, tagged: DllCall("GetMessageExtraInfo", "Ptr") = 0x524254 })
        }
    }
    Count(vk, msg) {
        local count := 0, event
        for event in messages {
            if event.vk = vk && event.msg = msg {
                count++
            }
        }
        return count
    }
    AssertPair(vk, native := false) {
        local sequence := "", event
        for event in messages {
            if event.vk = vk {
                sequence .= event.msg = 0x100 ? "D" : "U"
                if native {
                    AssertTrue(event.tagged, Format("An OS event for vk {:02X} was replaced with a replay.", vk))
                }
            }
        }
        AssertEqual("DU", sequence, Format("Expected a complete down/up pair for vk {:02X}.", vk))
    }
}

class RabbitHookRimeProbe {
    events := []
    calls => this.events.Length
    get_status(*) => {schema_id: "probe", schema_name: "probe", is_ascii_mode: false, is_full_shape: false,
        is_ascii_punct: false}
    free_status(*) => 0
    clear_composition(*) => 0
    get_commit(*) => 0
    get_context(*) => 0
    process_key(session_id, keycode, mask) {
        this.events.Push({ code: keycode, mask: mask })
        return keycode != 0x20
    }
}

class RabbitHookTrayProbe extends RabbitTrayController {
    UpdateTip(*) => 0
    UpdateIcon(*) => 0
    SetupMenu(*) => 0
}
