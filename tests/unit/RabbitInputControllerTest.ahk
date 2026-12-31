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

#Include ..\support\RabbitTestCommon.ahk
#Include ..\support\RabbitPerformance.ahk
#Include ..\..\Lib\RabbitConfigSnapshot.ahk
#Include ..\..\Lib\RabbitInput.ahk
#Include ..\..\Lib\RabbitInputHotkeys.ahk
#Include ..\..\Lib\RabbitInputSuspension.ahk
#Include ..\..\Lib\RabbitInputTarget.ahk
#Include ..\..\Lib\RabbitKeyTable.ahk
#Include ..\..\Lib\RabbitPopupPlacement.ahk
#Include ..\..\Lib\RabbitRuntimeState.ahk
#Include ..\..\Lib\RabbitRimeHotkey.ahk
#Include ..\..\Lib\RabbitSuspendHotkey.ahk
#Include ..\..\Lib\RabbitUIStyleSnapshot.ahk

if A_Args.Length && A_Args[1] = "floating-preedit-placement" {
    RunTest("candidate placement uses the floating preedit bottom", TestFloatingPreeditCandidatePlacement.Bind())
    ExitApp()
}

RunTest("input hotkey ownership", TestInputHotkeyOwnership.Bind())
RunTest("hotkey batches release partial registrations", TestHotkeyBatchCleanup)
RunTest("hotkey batches preserve current suspension reasons", TestHotkeyBatchSuspension)
RunTest("hotkey batches respect paired transitions", TestHotkeyBatchReleases)
RunTest("removed shortcuts release the old input configuration", TestRemovedHotkeyReleasesConfig.Bind())
RunTest("recordable suspend shortcuts match registration", TestRecordableSuspendHotkeys)
RunTest("replacement input owner re-enables hotkeys", TestReplacementInputOwnerEnablesHotkeys.Bind())
RunTest("configured input hotkey selection", TestConfiguredInputHotkeySelection.Bind())
RunTest("shifted hotkey callbacks preserve order and masks", TestShiftedHotkeyCallbacks.Bind())
RunTest("noop ASCII switch key is ignored", TestNoopAsciiSwitchKeyIsIgnored.Bind())
RunTest("Caps Lock ASCII switch registration", TestCapsLockAsciiSwitchRegistration.Bind())
RunTest("Caps Lock forwards its lock state", TestCapsLockRimeMask.Bind())
RunTest("input forwards exact key codes", TestInputKeyCodes.Bind())
RunTest("release fallback replays key-up", TestReleaseFallbackReplaysKeyUp.Bind())
RunTest("ASCII character replay closes the system IME", TestAsciiCharacterReplayClosesSystemIme.Bind())
RunTest("up replay pairs with a replayed down", TestUpReplayPairsWithReplayedDown.Bind())
RunTest("up is not replayed when down was handled", TestUpNotReplayedWhenDownHandled.Bind())
RunTest("pass-through keys do not set replay marks", TestPassThroughKeyNotMarked.Bind())
RunTest("non-text target tracks replay pairing", TestNonTextTargetTracksReplayPairing.Bind())
RunTest("non-text key-up without a replay mark is safe", TestNoTargetUpWithoutReplayMarkIsSafe.Bind())
RunTest("latest candidate update ordering", TestLatestCandidateUpdateOrdering.Bind())
RunTest("candidate placement uses the floating preedit bottom", TestFloatingPreeditCandidatePlacement.Bind())
RunTest("Start placement forwards upward flow anchoring", TestStartPlacementForwardsUpwardFlow.Bind())
RunTest("editor bounds keep floating preedit outside the field", TestEditorFallbackPlacement.Bind())
RunTest("focus change clears composition", TestFocusChangeClearsComposition.Bind())
RunTest("empty Rime context is checked once before hiding", TestEmptyContextReadsCompositionStateOnce.Bind())
RunTest("password field bypass controls input hotkeys", TestPasswordFieldBypassControlsInputHotkeys.Bind())
RunTest("queued password hotkeys bypass Rime", TestQueuedPasswordHotkeysBypassRime.Bind())
RunTest("Space replay pairs across password focus changes", TestSpaceReplayAcrossPasswordFocus.Bind())
RunTest("manual suspension and password focus change independently", TestManualSuspensionAndPasswordFocus.Bind())
RunTest("non-text target bypasses Rime input", TestNonTextTargetBypassesRimeInput.Bind())
RunTest("type-ahead target uses Rime input", TestTypeAheadTargetUsesRimeInput.Bind())
RunTest("type-ahead commit always uses SendText", TestTypeAheadCommitAlwaysUsesSendText.Bind())
RunTest("long MyGo editor commit uses SendText", TestLongMyGoCommitUsesSendText.Bind())
RunTest("long editable commit uses clipboard", TestLongEditableCommitUsesClipboard.Bind())
RunTest("commit uses the process classified for this key", TestCommitUsesCurrentProcess)
RunTest("per-process clipboard thresholds respect direct-only targets", TestProcessClipboardThresholds)
RunTest("switcher temporary schema preserves mode baseline", TestSwitcherTemporarySchemaPreservesModeBaseline.Bind())
RunTest("switcher ASCII selection shows mode status", TestSwitcherAsciiSelectionShowsModeStatus.Bind())
RunTest("missing input status preserves key handling and commits", TestMissingInputStatus.Bind())
RunTest("missing pre-key status preserves the per-process mode", TestMissingStatusProcessMode.Bind())
RunTest("failed status copy still releases the native status", TestFailedStatusCopy.Bind())
RunTest("runtime replacement during a commit skips the old context", TestDisposeDuringCommit.Bind())
RunTest("steady and reentrant input retain the latest refresh", TestInputRefreshWork.Bind())

TestRecordableSuspendHotkeys() {
    local alt := KeyDef.mask["Alt"], ctrl := KeyDef.mask["Ctrl"], shift := KeyDef.mask["Shift"]
    local combo, input, key
    for combo in [[alt, "a", "$!a"], [alt, "0", "$!0"], [ctrl, "Space", "$<^Space"],
        [alt | shift, "k", "$+!k"], [ctrl | shift, "F12", "$+^F12"]] {
        AssertEqual("", RabbitSuspendHotkey.Validate(combo[1], combo[2]), "A supported chord was rejected.")
        key := RabbitRimeHotkey.Format(combo[1], combo[2])
        input := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map("suspend_hotkey", key)))
        input.RegisterHotKeys()
        AssertEqual("S On", input.options_by_name[combo[3]], "Shortcut could not resume Rabbit: " . key)
        AssertTrue(input.IsSuspendHotKey(combo[2], combo[1]), "Shortcut did not match: " . key)
        input.Dispose()
    }
    for combo in [[0, "a"], [shift, "a"], [ctrl, "CapsLock"], [alt, "Tab"], [alt, "F4"],
        [alt | shift, "Tab"], [alt | ctrl, "Delete"], [ctrl | KeyDef.mask["Win"], "k"], [alt, "RCtrl"]] {
        AssertTrue(RabbitSuspendHotkey.Validate(combo[1], combo[2]) != "", "Recorder accepted " . combo[2])
    }
    for key in ["Alt+Tab", "Alt+F4", "Alt+RCtrl", "Control+Alt", "Shift+a"] {
        input := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map("suspend_hotkey", key)))
        input.RegisterHotKeys()
        AssertEqual("", input.suspend_hotkey, "Unexpected toggle registration: " . key)
        input.Dispose()
    }
}

TestInputHotkeyOwnership() {
    local input := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map("suspend_hotkey", "Control+Alt+Space")))
    input.RegisterHotKeys()
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$^!Space"),
        "The suspend hotkey was not registered before its options were updated."
    )
    AssertTrue(
        !ArrayContains(input.registered_hotkeys, "$<+Enter"),
        "A left Shift combination was registered without a standalone Shift binding."
    )
    AssertTrue(
        !ArrayContains(input.registered_hotkeys, "$>+Enter"),
        "A right Shift combination was registered without a standalone Shift binding."
    )
    AssertTrue(
        !ArrayContains(input.registered_hotkeys, "$<+^N"),
        "A left Ctrl+Shift character combination was registered without a standalone Shift binding."
    )
    AssertTrue(
        !ArrayContains(input.registered_hotkeys, "$>+^N"),
        "A right Ctrl+Shift character combination was registered without a standalone Shift binding."
    )
    AssertTrue(input.registered_hotkeys.Length > 0, "The input owner did not record its hotkeys.")
    AssertEqual("S On", input.options_by_name["$^!Space"], "The suspend shortcut was not exempt from suspension.")
    local name
    for name in input.registered_hotkeys {
        if name != "$^!Space" {
            AssertEqual("S0 On", input.options_by_name[name], "An input hotkey was exempt from suspension: " . name)
        }
    }
    AssertTrue(input.options_by_name.Has("$a") && input.options_by_name.Has("$*w Up")
        && input.options_by_name.Has("$*Space Up"), "An ordinary key or a wildcard release was missing.")
    input.Dispose()
    input.Dispose()
    Persistent(false)
    AssertEqual(0, input.registered_hotkeys.Length, "The input owner did not release its hotkeys.")
}

TestRemovedHotkeyReleasesConfig() {
    local released := []
    local first := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map("suspend_hotkey", "Control+Alt+Space")))
    first.config.test_lifetime := RabbitInputConfigLifetime(released)
    first.RegisterHotKeys()
    ; AutoHotkey retains the last action per variant, including disabled ones.
    local actions := first.actions
    AssertTrue(actions.Has("$^!Space"), "The old suspend shortcut was not registered.")
    first.Dispose()
    first := 0
    AssertEqual(1, released.Length, "Disabled actions retained the old configuration.")

    local replacement := RabbitHotKeyRegistrationProbe()
    replacement.actions := actions
    replacement.RegisterHotKeys()
    try {
        AssertTrue(!replacement.registered_hotkey_names.Has("$^!Space"), "The removed shortcut was re-enabled.")
        AssertTrue(actions["$a"] != actions["$^!Space"], "Ordinary keys did not get a new action.")
    } finally {
        replacement.Dispose()
    }
}

class RabbitInputConfigLifetime {
    __New(released) {
        this.released := released
    }

    __Delete() {
        this.released.Push(true)
    }
}

TestReplacementInputOwnerEnablesHotkeys() {
    local first := RabbitHotKeyRegistrationProbe()
    local replacement := RabbitHotKeyRegistrationProbe()
    local callback := (*) => 0

    first.RegisterHotKey("$A", callback, "S0")
    first.Dispose()
    replacement.RegisterHotKey("$A", callback, "S0")

    AssertEqual(2, first.hotkey_options.Length, "The initial input owner did not register and release its hotkey.")
    AssertTrue(
        RegExMatch(first.hotkey_options[1], "i)(^|\s)On($|\s)"),
        "The initial input owner did not explicitly enable its hotkey."
    )
    AssertEqual("Off", first.hotkey_options[2], "The initial input owner did not disable its hotkey.")
    AssertEqual(1, replacement.hotkey_options.Length, "The replacement input owner did not register its hotkey.")
    AssertTrue(
        RegExMatch(replacement.hotkey_options[1], "i)(^|\s)On($|\s)"),
        "The replacement input owner left the previous owner's hotkey disabled."
    )
}

class RabbitHotKeyRegistrationProbe extends RabbitInputController {
    __New(config := 0) {
        super.__New({}, 1, {}, config ? config : RabbitConfigSnapshot(), {}, {}, 0,
            RabbitPasswordFieldDetectorProbe(false), RabbitHotkeySuspensionProbe())
        this.hotkey_options := []
        this.options_by_name := Map()
        this.actions := Map()
    }

    ApplyHotKey(name, callback?, options := "") {
        this.hotkey_options.Push(options)
        this.options_by_name[name] := options
        if IsSet(callback) {
            this.actions[name] := callback
        }
    }
}

class RabbitHotkeySuspensionProbe extends RabbitInputSuspension {
    held := false

    HasHeldKey() => this.held
}

class RabbitHotkeyBatchProbe extends RabbitHotKeyRegistrationProbe {
    interrupt := ""
    all_batched := true

    ApplyHotKey(name, callback, options := "") {
        this.all_batched := this.all_batched && A_IsSuspended && A_IsCritical
        super.ApplyHotKey(name, callback, options)
        if this.hotkey_options.Length = 3 {
            if this.interrupt = "failure" {
                throw Error("Simulated registration failure")
            } else if this.interrupt = "dispose" {
                this.Dispose()
            }
        }
    }
}

TestHotkeyBatchCleanup() {
    local previous_critical := Critical(37)
    local interrupt, input, name, action
    try {
        for interrupt in ["", "failure", "dispose"] {
            input := RabbitHotkeyBatchProbe(RabbitConfigSnapshot(Map("suspend_hotkey", "Control+Space")))
            input.interrupt := interrupt
            try {
                if interrupt = "failure" {
                    AssertThrows(input.RegisterHotKeys.Bind(input), "Registration failure was swallowed.")
                } else {
                    input.RegisterHotKeys()
                }
                AssertTrue(!A_IsSuspended && A_IsCritical = 37, "Registration leaked its batch or critical state.")
                if interrupt = "" {
                    AssertTrue(input.registered_hotkeys.Length > 3, "The complete set was not registered.")
                    input.Dispose()
                } else {
                    AssertEqual(3, input.actions.Count, "Registration continued after interruption.")
                }
                AssertTrue(input.all_batched && !A_IsSuspended, "A binding was changed outside a suspended batch.")
                AssertTrue(!input.registered_hotkeys.Length && !input.registered_hotkey_names.Count,
                    "The controller retained a partial registration.")
                for name, action in input.actions {
                    AssertEqual("Off", input.options_by_name[name], "A binding was left enabled: " . name)
                    AssertTrue(action == RabbitInputController.IGNORE_HOTKEY, "A binding retained its owner: " . name)
                }
            } finally {
                input.Dispose()
            }
        }
    } finally {
        Critical(previous_critical)
    }
}

TestHotkeyBatchSuspension() {
    local suspension := RabbitHotkeySuspensionProbe(), method
    try {
        for method in ["SetUserSuspended", "SetPasswordBypass", "SetRecording"] {
            suspension.WithHotkeyBatch(ObjBindMethod(suspension, method, true))
            AssertTrue(A_IsSuspended, "Batch discarded a new suspension reason: " . method)
            suspension.WithHotkeyBatch(ClearReason.Bind(ObjBindMethod(suspension, method, false)))
            AssertTrue(!A_IsSuspended, "Batch restored a stale suspension reason: " . method)
        }
    } finally {
        suspension.SetUserSuspended(false)
        suspension.SetPasswordBypass(false)
        suspension.SetRecording(false)
    }

    ClearReason(clear) {
        suspension.WithHotkeyBatch(clear)
        AssertTrue(A_IsSuspended, "A nested batch resumed its outer batch.")
    }
}

TestHotkeyBatchReleases() {
    local suspension := RabbitHotkeySuspensionProbe()
    try {
        suspension.classifying_down := "h"
        suspension.WithHotkeyBatch(CheckActive)
        suspension.classifying_down := ""
        suspension.space_down_replayed := true
        suspension.WithHotkeyBatch(CheckActive)
        AssertEqual(0, suspension.pending_releases.Count, "A temporary batch manufactured pending releases.")
        suspension.space_down_replayed := false
        suspension.pending_releases["h"] := true
        suspension.WithHotkeyBatch(CheckActive)
        AssertTrue(suspension.pending_releases.Has("h"), "A batch discarded the pending key-up.")
        suspension.pending_releases.Clear()
        suspension.held := true
        suspension.WithHotkeyBatch(() => 0)
        AssertTrue(A_IsSuspended && suspension.resume_timer, "A held native key lost its native release.")
    } finally {
        suspension.held := false
        suspension.Apply()
    }
    AssertTrue(!A_IsSuspended && !suspension.resume_timer, "Input did not resume after release.")

    CheckActive() {
        AssertTrue(!A_IsSuspended, "A batch suspended an outstanding key-up.")
    }
}

TestConfiguredInputHotkeySelection() {
    local hotkeys := RabbitInputHotkeys()
    hotkeys.AddBinding("Control+space", "key_binder")
    hotkeys.AddBinding("Control+0", "switcher")
    hotkeys.AddBinding("Control+Shift+percent", "key_binder")
    hotkeys.AddBinding("Release+Shift+Tab", "switcher")
    hotkeys.AddBinding("Alt+v", "key_binder")
    hotkeys.AddBinding("Shift_L", "ascii")
    hotkeys.AddBinding("Shift_L", "key_binder")
    hotkeys.AddBinding("Control_L", "key_binder")
    hotkeys.AddBinding("Super+space", "key_binder")
    hotkeys.AddBinding("Control+UnknownKey", "key_binder")
    hotkeys.Finalize()

    local registrations := hotkeys.GetRegistrations()
    local control_space := FindInputRegistration(registrations, "^Space")
    local percent := FindInputRegistration(registrations, "^+%")
    local release_tab := FindInputRegistration(registrations, "+Tab Up")
    local alt_v := FindInputRegistration(registrations, "!v")
    local shift := FindInputRegistration(registrations, "LShift")
    local control := FindInputRegistration(registrations, "LCtrl")

    AssertTrue(control_space, "The configured Control+space binding was not collected.")
    AssertTrue(FindInputRegistration(registrations, "^0"), "The digit zero was treated as an empty key.")
    AssertTrue(percent, "The configured Control+Shift+percent binding was not collected.")
    AssertEqual(
        KeyDef.mask["Ctrl"],
        control_space.mask,
        "The configured Control+space mask was not preserved."
    )
    AssertTrue(release_tab, "The configured Release+Shift+Tab binding was not collected.")
    AssertTrue(
        release_tab.mask & KeyDef.mask["Up"],
        "A Release binding was not marked as a key-up event."
    )
    AssertTrue(alt_v, "A configured Alt combination was not collected.")
    AssertTrue(shift && !shift.pass_through, "A key_binder standalone modifier was not protected from unconditional pass-through.")
    AssertTrue(
        FindInputRegistration(registrations, "LShift Up"),
        "An ASCII standalone modifier did not retain its key-up event."
    )
    AssertTrue(control && !control.pass_through, "A key_binder Control modifier was not protected from unconditional pass-through.")
    AssertTrue(
        !FindInputRegistration(registrations, "#Space"),
        "An unsupported Win combination was collected."
    )
    AssertTrue(
        !FindInputRegistration(registrations, "^UnknownKey"),
        "An unsupported key was collected."
    )

    local ascii_only := RabbitInputHotkeys()
    ascii_only.AddBinding("Shift_L", "ascii")
    ascii_only.Finalize()
    local ascii_shift := FindInputRegistration(ascii_only.GetRegistrations(), "LShift")
    AssertTrue(ascii_shift && ascii_shift.pass_through, "An ASCII-only standalone modifier was not marked for immediate pass-through.")

    local input := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map("input_hotkeys", ascii_only)))
    input.RegisterHotKeys()
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$~LShift"),
        "An ASCII-only standalone modifier was not registered for immediate pass-through."
    )
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$~LShift Up"),
        "An ASCII-only standalone modifier key-up was not registered for immediate pass-through."
    )
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$<+Enter"),
        "An ASCII-only left Shift combination was not registered."
    )
    AssertTrue(
        !ArrayContains(input.registered_hotkeys, "$>+Enter"),
        "A right Shift combination was registered without a right standalone Shift binding."
    )
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$<+^N"),
        "An ASCII-only left Ctrl+Shift character combination was not registered."
    )
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$<+^Tab"),
        "An ASCII-only left Ctrl+Shift other-key combination was not registered."
    )
    AssertTrue(
        !ArrayContains(input.registered_hotkeys, "$>+^N"),
        "A right Ctrl+Shift character combination was registered without a right standalone Shift binding."
    )
    AssertTrue(
        !ArrayContains(input.registered_hotkeys, "$>+^Tab"),
        "A right Ctrl+Shift other-key combination was registered without a right standalone Shift binding."
    )
    input.Dispose()

    local right_ascii_only := RabbitInputHotkeys()
    right_ascii_only.AddBinding("Shift_R", "ascii")
    right_ascii_only.Finalize()
    local right_input := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map("input_hotkeys", right_ascii_only)))
    right_input.RegisterHotKeys()
    AssertTrue(
        ArrayContains(right_input.registered_hotkeys, "$>+Enter"),
        "An ASCII-only right Shift combination was not registered."
    )
    AssertTrue(
        !ArrayContains(right_input.registered_hotkeys, "$<+Enter"),
        "A left Shift combination was registered without a left standalone Shift binding."
    )
    AssertTrue(
        ArrayContains(right_input.registered_hotkeys, "$>+^N"),
        "An ASCII-only right Ctrl+Shift character combination was not registered."
    )
    AssertTrue(
        ArrayContains(right_input.registered_hotkeys, "$>+^Tab"),
        "An ASCII-only right Ctrl+Shift other-key combination was not registered."
    )
    AssertTrue(
        !ArrayContains(right_input.registered_hotkeys, "$<+^N"),
        "A left Ctrl+Shift character combination was registered without a left standalone Shift binding."
    )
    AssertTrue(
        !ArrayContains(right_input.registered_hotkeys, "$<+^Tab"),
        "A left Ctrl+Shift other-key combination was registered without a left standalone Shift binding."
    )
    right_input.Dispose()
}

TestShiftedHotkeyCallbacks() {
    local hotkeys := RabbitInputHotkeys()
    hotkeys.AddBinding("Shift_L", "ascii")
    hotkeys.AddBinding("Shift_R", "ascii")
    hotkeys.Finalize()
    local input := RabbitShiftedHotkeyProbe(RabbitConfigSnapshot(Map("input_hotkeys", hotkeys)))
    input.RegisterHotKeys()
    local shift := KeyDef.mask["Shift"], ctrl_shift := shift | KeyDef.mask["Ctrl"], up := KeyDef.mask["Up"]
    local expected := [
        ["$Space Up", "Space", up],
        ["$<+N", "N", shift], ["$>+N", "N", shift], ["$<+N Up", "N", shift | up], ["$>+N Up", "N", shift | up],
        ["$<+^N", "N", ctrl_shift], ["$<+^N Up", "N", ctrl_shift | up],
        ["$>+^N", "N", ctrl_shift], ["$>+^N Up", "N", ctrl_shift | up],
        ["$<+Tab", "Tab", shift], ["$<+^Tab", "Tab", ctrl_shift],
        ["$<+Tab Up", "Tab", shift | up], ["$<+^Tab Up", "Tab", ctrl_shift | up],
        ["$>+Tab", "Tab", shift], ["$>+^Tab", "Tab", ctrl_shift],
        ["$>+Tab Up", "Tab", shift | up], ["$>+^Tab Up", "Tab", ctrl_shift | up]
    ]
    local index, binding, actual
    AssertEqual(expected.Length, input.events.Length, "The number of matching text bindings changed.")
    for index, binding in expected {
        actual := input.events[index]
        AssertEqual(binding[1], actual.name, "A text binding was registered out of order.")
        AssertTrue(binding[2] == actual.key, "Incorrect key for " . actual.name)
        AssertEqual(binding[3], actual.mask, "Incorrect mask for " . actual.name)
    }
    input.Dispose()
}

class RabbitShiftedHotkeyProbe extends RabbitHotKeyRegistrationProbe {
    events := []

    ApplyHotKey(name, callback?, options := "") {
        if IsSet(callback) && RegExMatch(name, "^\$(Space Up|[<>]\+\^?(N|Tab)( Up)?)$") {
            callback.Call(name)
        }
    }

    ProcessTextKey(key, mask, this_hotkey := "") {
        this.events.Push({name: this_hotkey, key: key, mask: mask})
    }
}

TestNoopAsciiSwitchKeyIsIgnored() {
    local hotkeys := RabbitInputHotkeys()
    local rime := RabbitInputHotkeysConfigProbe(Map(
        "Caps_Lock", "noop",
        "Control_L", "noop",
        "Shift_L", "inline_ascii"
    ))
    hotkeys.AddAsciiComposerSwitchKeys(rime, {})
    hotkeys.Finalize()

    AssertTrue(
        !FindInputRegistration(hotkeys.GetRegistrations(), "LCtrl"),
        "An ascii_composer switch key configured as noop was registered."
    )
    AssertTrue(
        FindInputRegistration(hotkeys.GetRegistrations(), "LShift"),
        "A non-noop ascii_composer switch key was not registered."
    )
    AssertTrue(
        !FindInputRegistration(hotkeys.GetRegistrations(), "CapsLock"),
        "Caps Lock was registered when its ascii_composer switch action was noop."
    )
}

TestCapsLockAsciiSwitchRegistration() {
    local hotkeys := RabbitInputHotkeys()
    local rime := RabbitInputHotkeysConfigProbe(Map("Caps_Lock", "noop"))
    hotkeys.AddAsciiComposerSwitchKeys(rime, {})
    hotkeys.Finalize()
    local noop_input := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map("input_hotkeys", hotkeys)))
    noop_input.RegisterHotKeys()
    AssertTrue(
        !ArrayContains(noop_input.registered_hotkeys, "$CapsLock")
            && !ArrayContains(noop_input.registered_hotkeys, "$CapsLock Up"),
        "Caps Lock was installed when its ascii_composer switch action was noop."
    )
    noop_input.Dispose()

    local caps_hotkeys := RabbitInputHotkeys()
    local caps_rime := RabbitInputHotkeysConfigProbe(Map(
        "Caps_Lock", "clear",
        "Shift_L", "inline_ascii"
    ))
    caps_hotkeys.AddAsciiComposerSwitchKeys(caps_rime, {})
    caps_hotkeys.AddBinding("Control+Caps_Lock", "key_binder")
    caps_hotkeys.Finalize()

    local caps_registrations := caps_hotkeys.GetRegistrations()
    AssertTrue(
        FindInputRegistration(caps_registrations, "CapsLock"),
        "Caps Lock was not registered when its ascii_composer switch action was enabled."
    )
    AssertTrue(
        FindInputRegistration(caps_registrations, "CapsLock Up"),
        "The enabled Caps Lock switch did not register its key-up event."
    )
    AssertTrue(
        !FindInputRegistration(caps_registrations, "^CapsLock"),
        "A configured Caps Lock combination was registered."
    )

    local input := RabbitHotKeyRegistrationProbe(RabbitConfigSnapshot(Map(
        "input_hotkeys", caps_hotkeys,
        "suspend_hotkey", "Control+Caps_Lock"
    )))
    input.RegisterHotKeys()
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$CapsLock"),
        "The enabled Caps Lock switch was not installed as an input hotkey."
    )
    AssertTrue(
        ArrayContains(input.registered_hotkeys, "$CapsLock Up"),
        "The enabled Caps Lock key-up event was not installed as an input hotkey."
    )
    local registered_name
    for registered_name in input.registered_hotkeys {
        AssertTrue(
            !InStr(registered_name, "CapsLock")
                || registered_name = "$CapsLock"
                || registered_name = "$CapsLock Up",
            "A Caps Lock combination was installed: " . registered_name
        )
    }
    input.Dispose()

    local behavior_hotkeys := RabbitInputHotkeys()
    behavior_hotkeys.AddConfig(
        RabbitInputHotkeysConfigProbe(Map("Caps_Lock", "commit_code"), true),
        {}
    )
    behavior_hotkeys.AddConfig(
        RabbitInputHotkeysConfigProbe(Map("Caps_Lock", "commit_code"), false),
        {},
        "modern"
    )
    AssertTrue(
        behavior_hotkeys.UsesGoodOldCapsLock("legacy"),
        "A schema without an override did not inherit good-old Caps Lock."
    )
    AssertTrue(
        !behavior_hotkeys.UsesGoodOldCapsLock("modern"),
        "A schema did not override the default good-old Caps Lock setting."
    )
}

TestCapsLockRimeMask() {
    local hotkeys := RabbitInputHotkeys()
    hotkeys.AddConfig(RabbitInputHotkeysConfigProbe(Map("Caps_Lock", "commit_code"), true), {}, "legacy")
    local input := RabbitInputController({}, 1, {}, RabbitConfigSnapshot(Map("input_hotkeys", hotkeys)), {}, {})
    local lock := KeyDef.mask["Lock"]
    local up := KeyDef.mask["Up"]
    local previous := {schema_id: "modern", ascii_mode: false}

    AssertEqual(
        0,
        input.BuildRimeMask("CapsLock", 0, false, previous),
        "The Chinese-to-ASCII Caps Lock press did not forward an unlocked state."
    )
    previous.ascii_mode := true
    AssertEqual(
        lock,
        input.BuildRimeMask("CapsLock", 0, false, previous),
        "The ASCII-to-Chinese Caps Lock press did not forward a locked state."
    )
    AssertEqual(
        up,
        input.BuildRimeMask("CapsLock", up, false, previous),
        "The Caps Lock key-up event did not preserve the physical lock state."
    )
    previous.schema_id := "legacy"
    AssertEqual(
        0,
        input.BuildRimeMask("CapsLock", 0, false, previous),
        "Good-old Caps Lock did not forward the physical pre-press state."
    )
    AssertEqual(lock, input.BuildRimeMask("CapsLock", 0, true, 0), "A missing status lost the physical lock state.")
    AssertEqual(lock, input.BuildRimeMask("a", 0, true, previous), "An ordinary key lost the current Caps Lock state.")
}

TestInputKeyCodes() {
    local rime := RabbitKeyReplayRimeProbe([])
    local input := RabbitKeyReplayControllerProbe(
        rime, RabbitInputCandidateProbe(), RabbitSwitcherStatusRuntimeProbe(), RabbitSwitcherStatusTrayProbe()
    )
    local cases := [
        {key: "a", code: GetKeyState("CapsLock", "T") ? 0x41 : 0x61},
        {key: "A", code: 0x41},
        {key: "LShift", code: 0xffe1},
        {key: "CapsLock", code: 0xffe5},
        {key: "F4", code: 0xffc1},
        {key: "1", code: 0x31},
        {key: 1, code: 0x31},
        {key: 1.0, code: 0x31},
        {key: "1.0", code: 0},
        {key: "lshift", code: 0},
        {key: "capslock", code: 0},
        {key: "f4", code: 0},
        {key: "UnknownKey", code: 0},
        {key: "", code: 0}
    ]
    local entry, expected_calls, label

    for entry in cases {
        label := Format('{} key "{}"', Type(entry.key), entry.key)
        expected_calls := rime.process_index + !!entry.code
        rime.process_results.Push(true)
        rime.last_keycode := 0
        input.ProcessConfiguredKey(entry.key, 0)
        AssertEqual(expected_calls, rime.process_index, "Unexpected Rime call count for " . label . ".")
        AssertEqual(entry.code, rime.last_keycode, "Wrong Rime key code for " . label . ".")
    }
}

FindInputRegistration(registrations, hotkey) {
    local registration
    for registration in registrations {
        if registration.hotkey = hotkey {
            return registration
        }
    }
    return 0
}

TestReleaseFallbackReplaysKeyUp() {
    local input := RabbitInputController(
        {},
        1,
        {},
        RabbitConfigSnapshot(),
        {},
        {}
    )
    AssertEqual(
        "{Blind}{Tab Up}",
        input.BuildFallbackInput("Tab", KeyDef.mask["Up"]),
        "An unprocessed Release binding was replayed as a key press."
    )
    AssertEqual(
        "{Blind}{Space Up}",
        input.BuildFallbackInput("Space", KeyDef.mask["Up"]),
        "An unprocessed Space release was not replayed as a key-up event."
    )
    AssertEqual(
        "{Blind}+{A}",
        input.BuildFallbackInput("A", KeyDef.mask["Shift"]),
        "A normal shifted key fallback changed unexpectedly."
    )
    AssertEqual(
        "{Blind}{a}",
        input.BuildFallbackInput("a", 0),
        "An unmodified letter fallback did not preserve the Caps Lock state."
    )
}

ArrayContains(array, value) {
    local item
    for item in array {
        if item = value {
            return true
        }
    }
    return false
}

TestLatestCandidateUpdateOrdering() {
    local input := RabbitInputController(
        {},
        1,
        {},
        RabbitConfigSnapshot(),
        {},
        {}
    )
    local previous_critical := A_IsCritical
    local stale_ran := false
    local latest_ran := false
    local latest_was_critical := false
    local failure_caught := false

    stale_update(*) {
        stale_ran := true
    }
    latest_update(*) {
        latest_ran := true
        latest_was_critical := !!A_IsCritical
    }
    failing_update(*) {
        throw Error("Injected candidate update failure.")
    }

    input.candidate_revision := 2
    AssertTrue(
        !input.RunCandidateUpdate(1, stale_update),
        "An outdated candidate update was accepted."
    )
    AssertTrue(!stale_ran, "An outdated candidate update reached the renderer.")

    AssertTrue(
        input.RunCandidateUpdate(2, latest_update),
        "The latest candidate update was rejected."
    )
    AssertTrue(latest_ran, "The latest candidate update did not reach the renderer.")
    AssertTrue(latest_was_critical, "The renderer was interruptible during a candidate update.")
    AssertEqual(
        previous_critical,
        A_IsCritical,
        "The candidate update did not restore the previous critical state."
    )

    try {
        input.RunCandidateUpdate(2, failing_update)
    } catch {
        failure_caught := true
    }
    AssertTrue(failure_caught, "The injected candidate update failure was not observed.")
    AssertEqual(
        previous_critical,
        A_IsCritical,
        "A failed candidate update did not restore the previous critical state."
    )
}

TestFloatingPreeditCandidatePlacement() {
    local candidate_box := RabbitInputPlacementCandidateProbe(220)
    local input := RabbitInputController(
        {},
        1,
        candidate_box,
        RabbitConfigSnapshot(),
        {},
        {}
    )
    local placement := {
        mode: "caret",
        caret_x: 120,
        caret_y: 200,
        caret_w: 3,
        caret_h: 13,
        monitor_info: { work: { left: 0, top: 0, right: 1000, bottom: 600 } }
    }

    input.ApplyCandidateUpdate(CreatePlacementContext(), placement, false)

    AssertEqual(213, candidate_box.received_caret_bottom, "The candidate box received the wrong caret bottom.")
    AssertEqual(123, candidate_box.show_x, "The candidate box did not align with the caret edge.")
    AssertEqual(224, candidate_box.show_y, "The candidate box overlapped the floating preedit.")
}

TestFocusChangeClearsComposition() {
    local rime := RabbitInputRimeProbe()
    local candidate_box := RabbitInputCandidateProbe()
    local input := RabbitInputController(
        rime,
        42,
        candidate_box,
        RabbitConfigSnapshot(),
        {},
        {}
    )
    local composing_context := {
        composition: { length: 1 },
        menu: { num_candidates: 0 }
    }
    local empty_context := {
        composition: { length: 0 },
        menu: { num_candidates: 0 }
    }

    input.UpdateCompositionOwner(composing_context, 100)
    input.prev_show := true
    input.candidate_revision := 7

    AssertTrue(
        !input.CancelCompositionIfFocusChanged(100),
        "The composition was cleared while its window still had focus."
    )
    AssertEqual(0, rime.clear_calls, "The unchanged focus reached Rime cleanup.")
    AssertEqual(0, candidate_box.hide_calls, "The unchanged focus hid the candidate box.")

    AssertTrue(
        input.CancelCompositionIfFocusChanged(200),
        "The composition survived a foreground-window change."
    )
    AssertEqual(1, rime.clear_calls, "The focus change did not clear the Rime composition.")
    AssertEqual(42, rime.cleared_session_id, "The focus change cleared the wrong Rime session.")
    AssertEqual(1, candidate_box.hide_calls, "The focus change did not hide the candidate box.")
    AssertEqual(0, input.composition_owner_hwnd, "The old composition retained its window owner.")
    AssertEqual(8, input.candidate_revision, "The focus change did not invalidate old rendering.")
    AssertTrue(!input.prev_show, "The focus change retained the previous candidate position state.")

    input.UpdateCompositionOwner(composing_context, 300)
    input.UpdateCompositionOwner(empty_context, 300)
    AssertEqual(0, input.composition_owner_hwnd, "An empty context retained a composition owner.")
}

TestEmptyContextReadsCompositionStateOnce() {
    local context := {}
    local composition_reads := 0, menu_reads := 0, foreground_reads := 0
    context.DefineProp("composition", { Get: ReadComposition })
    context.DefineProp("menu", { Get: ReadMenu })

    local rime := RabbitKeyReplayRimeProbe([true], context)
    local candidate_box := RabbitInputCandidateProbe()
    local input := RabbitKeyReplayControllerProbe(
        rime,
        candidate_box,
        RabbitSwitcherStatusRuntimeProbe(),
        RabbitSwitcherStatusTrayProbe()
    )
    input.composition_owner_hwnd := 100
    input.prev_show := true
    input.DefineProp("GetForegroundWindow", {Call: ReadForeground})

    input.ProcessTextKey("h", 0)

    AssertEqual(1, foreground_reads, "An empty context queried the foreground again for placement.")
    AssertEqual(1, composition_reads, "The context composition must be read once.")
    AssertEqual(1, menu_reads, "The context menu must be read once.")
    AssertEqual(0, input.composition_owner_hwnd, "An empty context retained its composition owner.")
    AssertEqual(1, candidate_box.hide_calls, "An empty context did not hide the candidate box.")
    AssertTrue(!input.prev_show, "An empty context retained the previous candidate position.")
    AssertEqual(1, rime.freed_contexts.Length, "The Rime context must be freed once.")
    AssertTrue(context == rime.freed_contexts[1], "The wrong Rime context was freed.")

    ReadForeground(*) {
        foreground_reads++
        return 100
    }

    ReadComposition(*) {
        composition_reads++
        return { length: 0 }
    }

    ReadMenu(*) {
        menu_reads++
        return { num_candidates: 0 }
    }
}

TestPasswordFieldBypassControlsInputHotkeys() {
    local rime := RabbitInputRimeProbe()
    local candidate_box := RabbitInputCandidateProbe()
    local detector := RabbitPasswordFieldDetectorProbe(true)
    local input := RabbitPasswordBypassControllerProbe(
        rime,
        candidate_box,
        RabbitConfigSnapshot(),
        detector
    )
    input.composition_owner_hwnd := 100
    input.prev_show := true

    try {
        input.OnFocusEvent()
        AssertTrue(input.password_bypass_active && A_IsSuspended, "Password focus did not suspend input hotkeys.")
        AssertEqual(1, rime.clear_calls, "Entering a password field did not clear the Rime composition.")
        AssertEqual(1, candidate_box.hide_calls, "Entering a password field did not hide the candidate box.")
        AssertTrue(!input.UpdatePasswordBypass(), "An unchanged password field repeated the focus transition.")
        AssertTrue(A_IsSuspended, "An unchanged password field resumed input hotkeys.")

        detector.is_password := false
        Loop Ceil(RabbitInputController.PASSWORD_POLL_INTERVAL / RabbitInputController.FOCUS_POLL_INTERVAL) {
            input.CheckCompositionFocus()
        }
        AssertTrue(!input.password_bypass_active && !A_IsSuspended, "The focus poll did not resume the group.")
    } finally {
        input.Dispose()
    }
}

TestQueuedPasswordHotkeysBypassRime() {
    local hotkeys := RabbitInputHotkeys()
    hotkeys.AddBinding("Shift_L", "ascii")
    hotkeys.AddBinding("Control+j", "key_binder")
    hotkeys.Finalize()
    local config := RabbitConfigSnapshot(Map("input_hotkeys", hotkeys, "suspend_hotkey", "Control+Alt+Space"))
    local rime := RabbitKeyReplayRimeProbe([true])
    local detector := RabbitPasswordFieldDetectorProbe(false)
    local input := RabbitPasswordBypassControllerProbe(rime, 0, config, detector)
    local suspend_calls := 0
    input.tray := { UpdateTip: (*) => 0, ToggleSuspend: (*) => suspend_calls++ }
    local cases := [
        { name: "$h", key: "h", mask: 0 },
        { name: "$h Up", key: "h", mask: KeyDef.mask["Up"] },
        { name: "$^j", key: "j", mask: KeyDef.mask["Ctrl"] },
        { name: "$~LShift", key: "", mask: 0 }
    ]
    local entry, replay
    try {
        input.RegisterHotKeys()
        detector.is_password := true
        input.UpdatePasswordBypass()
        AssertTrue(A_IsSuspended, "Input hotkeys were still enabled in the password field.")
        ; Invoke the callbacks that AHK may already have queued before suspension.
        for entry in cases {
            input.replayed_keys := []
            input.hotkey_callbacks[entry.name].Call(entry.name)
            AssertEqual(0, rime.process_index, "A password hotkey reached Rime: " . entry.name)
            AssertEqual(0, input.replayed_down.Count, "A password hotkey left a replay mark: " . entry.name)
            if entry.key {
                AssertEqual(1, input.replayed_keys.Length, "A suppressed hotkey was not replayed once: " . entry.name)
                replay := input.replayed_keys[1]
                AssertTrue(replay.key == entry.key && replay.mask = entry.mask, "Wrong replay for " . entry.name)
            } else {
                AssertEqual(0, input.replayed_keys.Length, "A native pass-through hotkey was replayed.")
            }
        }
        input.hotkey_callbacks["$^!Space"].Call("$^!Space")
        AssertEqual(1, suspend_calls, "The suspend shortcut stopped working in a password field.")
        AssertEqual(0, rime.process_index, "The password-field suspend shortcut reached Rime.")
        AssertEqual(0, input.replayed_keys.Length, "The suspend shortcut was replayed to the password field.")

        input.SetPasswordBypass(false)
        input.input_target := { Classify: EnterPasswordFieldDuringClassification }
        input.hotkey_callbacks["$h"].Call("$h")
        AssertEqual(0, rime.process_index, "A focus change during target classification let a key reach Rime.")
        AssertEqual(1, input.replayed_keys.Length, "The key was not forwarded after focus moved to a password field.")
    } finally {
        input.Dispose()
        input.hotkey_callbacks.Clear()
        input.input_target := 0
    }

    EnterPasswordFieldDuringClassification(*) {
        input.UpdatePasswordBypass()
        return RabbitInputTarget.YES
    }
}

TestSpaceReplayAcrossPasswordFocus() {
    local rime := RabbitKeyReplayRimeProbe([false, false])
    local input := RabbitKeyReplayControllerProbe(
        rime, RabbitInputCandidateProbe(), RabbitSwitcherStatusRuntimeProbe(), RabbitSwitcherStatusTrayProbe()
    )
    local index, password_on_down, down, up
    try {
        for index, password_on_down in [true, false] {
            input.replayed_keys := []
            input.SetPasswordBypass(password_on_down)
            input.ProcessTextKey("Space", 0)
            input.SetPasswordBypass(!password_on_down)
            input.ProcessTextKey("Space", KeyDef.mask["Up"])

            AssertEqual(2, input.replayed_keys.Length, "A password focus change interrupted the Space down/up pair.")
            down := input.replayed_keys[1]
            up := input.replayed_keys[2]
            AssertTrue(down.key == "Space" && down.mask = 0, "The Space key-down was not forwarded.")
            AssertTrue(up.key == "Space" && up.mask = KeyDef.mask["Up"], "The Space key-up was not forwarded.")
            AssertTrue(!input.replayed_down.Has("Space"), "The Space key-up left a stale replay mark.")
            AssertEqual(index, rime.process_index, "Only the event outside the password field should reach Rime.")
        }
    } finally {
        input.Dispose()
    }
}

TestManualSuspensionAndPasswordFocus() {
    local suspension := RabbitInputSuspension()
    local input := RabbitInputController({}, 42, {}, RabbitConfigSnapshot(), {}, {}, 0,
        RabbitPasswordFieldDetectorProbe(false), suspension)
    try {
        suspension.SetUserSuspended(true)
        input.SetPasswordBypass(true)
        input.SetPasswordBypass(false)
        AssertTrue(suspension.user_suspended && A_IsSuspended, "Leaving a password field undid manual suspension.")

        input.SetPasswordBypass(true)
        suspension.SetUserSuspended(false)
        AssertTrue(!suspension.user_suspended && A_IsSuspended,
            "Manual resume enabled input while the password field still had focus.")
        input.SetPasswordBypass(false)
        AssertTrue(!A_IsSuspended, "Releasing both reasons did not resume input.")

        input.SetPasswordBypass(true)
        input.Dispose()
        AssertTrue(!A_IsSuspended, "Disposing the input owner left its password bypass active.")

        local disposed_input := input
        input := RabbitInputController({}, 42, {}, RabbitConfigSnapshot(), {}, {}, 0,
            RabbitPasswordFieldDetectorProbe(false), suspension)
        input.SetPasswordBypass(true)
        disposed_input.Dispose()
        disposed_input.OnFocusEvent()
        AssertTrue(input.password_bypass_active && A_IsSuspended,
            "The previous input owner cleared its replacement's password bypass.")
        suspension.SetUserSuspended(true)
        input.Dispose()
        AssertTrue(suspension.user_suspended && A_IsSuspended, "Disposing the input owner lost manual suspension.")
    } finally {
        input.Dispose()
        suspension.SetUserSuspended(false)
    }
}

TestNonTextTargetBypassesRimeInput() {
    local rime := RabbitInputRimeProbe()
    local candidate_box := RabbitInputCandidateProbe()
    local input := RabbitInputTargetControllerProbe(
        rime,
        candidate_box,
        RabbitInputTargetProbe(RabbitInputTarget.NO)
    )
    input.composition_owner_hwnd := 100
    input.prev_show := true

    input.ProcessTextKey("A", 0)

    AssertEqual(1, rime.clear_calls, "A non-text target did not clear the active Rime composition.")
    AssertEqual(1, candidate_box.hide_calls, "A non-text target did not hide the candidate box.")
    AssertEqual(1, input.replayed_keys.Length, "The ordinary text key was not replayed to the target.")
    AssertEqual("A", input.replayed_keys[1].key, "The wrong key was replayed to the target.")
}

TestStartPlacementForwardsUpwardFlow() {
    local candidate_box := RabbitInputPlacementCandidateProbe(0)
    local input := RabbitInputController(
        {},
        1,
        candidate_box,
        RabbitConfigSnapshot(),
        {},
        {}
    )
    local placement := {
        mode: "start_menu",
        anchor_rect: { left: 100, top: 200, right: 900, bottom: 590 },
        caret: { x: 430, y: 260, w: 2, h: 20 },
        monitor_info: { work: { left: 0, top: 0, right: 1000, bottom: 600 } }
    }

    input.ApplyCandidateUpdate(CreatePlacementContext(), placement, false)

    AssertEqual(430, candidate_box.show_x, "The above-Start popup did not align with the caret.")
    AssertEqual(146, candidate_box.show_y, "The above-Start popup used the wrong vertical position.")
    AssertTrue(candidate_box.flow_anchor_bottom, "The above-Start popup did not flip flow expansion.")
}

TestEditorFallbackPlacement() {
    local style := {
        floating_preedit_min_height: 24,
        font_point: 12,
        preedit_margin_y: 8,
        preedit_border_width: 1
    }
    local input := RabbitInputController({}, 1, { style: style }, RabbitConfigSnapshot(), {}, {})
    local gap := RabbitPopupPlacement.GAP
    local bounds := { left: 100, top: 200, right: 500, bottom: 220 }
    local height := Max(24, Ceil(12 * A_ScreenDPI / 72) + 18)
    local placement := input.GetEditorFallbackPlacement(bounds, { work: { top: 0, bottom: 400 } })
    AssertEqual(100, placement.caret_x, "Fallback must align to the field edge.")
    AssertEqual(220 + gap, placement.caret_y, "Fallback must clear the field below.")
    AssertEqual(height, placement.caret_h, "Fallback must reserve room for the font and margins.")
    placement := input.GetEditorFallbackPlacement(bounds, { work: { top: 0, bottom: 230 } })
    AssertEqual(200 - gap - height, placement.caret_y, "Fallback must clear the field above when space is limited.")
}

TestTypeAheadTargetUsesRimeInput() {
    local rime := RabbitKeyReplayRimeProbe([true])
    local candidate_box := RabbitInputCandidateProbe()
    local runtime_state := RabbitSwitcherStatusRuntimeProbe()
    local tray := RabbitSwitcherStatusTrayProbe()
    local input := RabbitKeyReplayControllerProbe(
        rime,
        candidate_box,
        runtime_state,
        tray,
        RabbitInputTargetProbe(RabbitInputTarget.TYPE_AHEAD)
    )

    input.ProcessTextKey("h", 0)

    AssertEqual(1, rime.process_index, "A type-ahead key bypassed Rime input.")
    AssertEqual(0, input.replayed_keys.Length, "A Rime-handled type-ahead key was replayed.")
}

TestTypeAheadCommitAlwaysUsesSendText() {
    local input := RabbitCommitSenderProbe()
    local text := "123456789"

    input.SendCommittedText(text, RabbitInputTarget.TYPE_AHEAD)

    AssertEqual(1, input.direct_texts.Length, "A long type-ahead commit did not use SendText.")
    AssertEqual(text, input.direct_texts[1], "SendText received the wrong type-ahead commit.")
    AssertEqual(0, input.clipboard_texts.Length, "A type-ahead commit used the clipboard.")
}

TestLongMyGoCommitUsesSendText() {
    local input := RabbitCommitSenderProbe()
    local text := "123456789"

    input.SendCommittedText(text, RabbitInputTarget.YES, true)

    AssertEqual(1, input.direct_texts.Length, "A long MyGo commit did not use SendText.")
    AssertEqual(text, input.direct_texts[1], "SendText received the wrong MyGo commit.")
    AssertEqual(0, input.clipboard_texts.Length, "A MyGo commit used the clipboard.")
}

TestLongEditableCommitUsesClipboard() {
    local input := RabbitCommitSenderProbe()
    local text := "123456789"

    input.SendCommittedText(text, RabbitInputTarget.YES)

    AssertEqual(0, input.direct_texts.Length, "A long editable commit unexpectedly used SendText.")
    AssertEqual(1, input.clipboard_texts.Length, "A long editable commit did not use the clipboard.")
    AssertEqual(text, input.clipboard_texts[1], "The clipboard received the wrong editable commit.")
}

TestCommitUsesCurrentProcess() {
    local input := RabbitCommitSenderProbe(RabbitConfigSnapshot(Map(
        "global_ascii", true,
        "send_by_clipboard_length", -1,
        "app_options", Map("chat.exe", Map("send_by_clipboard_length", 0))
    )))
    input.input_target.process_name := "chat.exe"
    input.rime.pending_commit := true
    input.ProcessTextKey("Space", 0)
    AssertEqual(1, input.clipboard_texts.Length, "Global ASCII mode suppressed the process clipboard rule.")
    input.input_target.process_name := "other.exe"
    input.rime.pending_commit := true
    input.ProcessTextKey("Space", 0)
    AssertEqual(1, input.direct_texts.Length, "The next window inherited the previous process's clipboard rule.")
}

TestProcessClipboardThresholds() {
    local input := RabbitCommitSenderProbe(RabbitConfigSnapshot(Map(
        "send_by_clipboard_length", 0,
        "app_options", Map(
            "chat.exe", Map("send_by_clipboard_length", 2),
            "editor.exe", Map("send_by_clipboard_length", -1),
            "list.exe", Map("send_by_clipboard_length", 0)
        )
    )))
    input.SendCommittedText("，", RabbitInputTarget.UNKNOWN, false, "chat.exe")
    input.SendCommittedText("今天", RabbitInputTarget.UNKNOWN, false, "chat.exe")
    input.SendCommittedText("123456789", RabbitInputTarget.YES, false, "editor.exe")
    input.SendCommittedText("a", RabbitInputTarget.TYPE_AHEAD, false, "list.exe")
    input.SendCommittedText("b", RabbitInputTarget.YES, true, "list.exe")
    AssertEqual(1, input.clipboard_texts.Length, "A disabled or direct-only target used the clipboard.")
    AssertEqual("今天", input.clipboard_texts[1], "The clipboard threshold was not inclusive.")
    AssertEqual(4, input.direct_texts.Length, "The direct sender lost a commit.")
    AssertEqual("，", input.direct_texts[1], "A short commit ignored the process threshold.")
}

TestSwitcherTemporarySchemaPreservesModeBaseline() {
    local real := RabbitSwitcherStatus("xmjd6", "星猫键道", true)
    local menu := RabbitSwitcherStatus(".default", ".default", false)
    local rime := RabbitSwitcherStatusRimeProbe([real, menu, menu, menu, menu, real])
    local tray := RabbitSwitcherStatusTrayProbe()
    local input := RabbitKeyReplayControllerProbe(
        rime, RabbitInputCandidateProbe(), RabbitSwitcherStatusRuntimeProbe(), tray
    )

    input.ProcessKey("F4", 0)
    AssertEqual("xmjd6", input.switcher_state.schema_id, "The real schema was not cached for switcher selection.")
    input.ProcessKey("2", 0)
    AssertTrue(input.switcher_state.ascii_mode, "The expanded switcher menu replaced the real ASCII mode.")
    input.ProcessKey("2", 0)
    AssertEqual(0, tray.status_tips.Length, "Returning to the original schema and mode showed a spurious tip.")
    AssertEqual(0, input.switcher_state, "The completed switcher selection retained stale state.")
}

TestSwitcherAsciiSelectionShowsModeStatus() {
    local rime := RabbitSwitcherStatusRimeProbe([
        RabbitSwitcherStatus("xmjd6", "星猫键道", false),
        RabbitSwitcherStatus(".default", ".default", false),
        RabbitSwitcherStatus(".default", ".default", false),
        RabbitSwitcherStatus(".default", ".default", false),
        RabbitSwitcherStatus(".default", ".default", false),
        RabbitSwitcherStatus("xmjd6", "星猫键道", true)
    ])
    local runtime_state := RabbitSwitcherStatusRuntimeProbe()
    local tray := RabbitSwitcherStatusTrayProbe()
    local input := RabbitInputController(
        rime,
        42,
        {},
        RabbitConfigSnapshot(),
        runtime_state,
        tray,
        RabbitInputTargetProbe(RabbitInputTarget.UNKNOWN)
    )

    input.ProcessKey("F4", 0)
    input.ProcessKey("2", 0)
    input.ProcessKey("2", 0)

    AssertEqual(1, tray.status_tips.Length, "The switcher ASCII selection displayed an unexpected number of status tips.")
    AssertEqual("西", tray.status_tips[1].text, "The switcher ASCII selection displayed the schema name instead of the mode label.")
    AssertTrue(tray.status_tips[1].show_icon, "The switcher ASCII selection did not show the mode icon.")
    AssertEqual(0, runtime_state.state_label_updates, "The switcher temporary schema refreshed real schema labels.")
}

TestMissingInputStatus() {
    local status := RabbitSwitcherStatus("probe", "Probe", true)
    local rime := RabbitCommitRimeProbe([0, status, status, 0, 0, 0])
    rime.commit_on_key := 3
    local tray := RabbitSwitcherStatusTrayProbe()
    local input := RabbitKeyReplayControllerProbe(
        rime, RabbitInputCandidateProbe(), RabbitSwitcherStatusRuntimeProbe(), tray
    )
    local critical_before := A_IsCritical

    input.ProcessTextKey("a", 0)
    AssertEqual(1, input.replayed_keys.Length, "The missing pre-key status swallowed an unhandled press.")
    input.ProcessTextKey("a", KeyDef.mask["Up"])
    AssertEqual(2, input.replayed_keys.Length, "The missing post-key status dropped the matching release.")
    input.ProcessTextKey("b", 0)
    AssertEqual(3, rime.process_count, "A missing status skipped process_key.")
    AssertEqual(2, input.replayed_keys.Length, "A handled key was replayed after a failed status read.")
    AssertEqual("committed", input.sent_text, "A missing status lost the commit.")
    AssertEqual(1, rime.freed_commits, "The commit was not freed exactly once.")
    AssertEqual(2, rime.freed_statuses, "Only acquired statuses should be freed.")
    AssertEqual(3, rime.context_reads, "The context was skipped after a failed status read.")
    AssertEqual(0, tray.status_tips.Length, "An unknown mode change produced a status tip.")
    AssertEqual(critical_before, A_IsCritical, "Input handling changed the caller's critical state.")
}

TestMissingStatusProcessMode() {
    local target, current, rime, runtime, tray, input
    for target in [true, false] {
        current := RabbitSwitcherStatus("probe", "Probe", target)
        rime := RabbitModeChangeRimeProbe([0, current])
        runtime := RabbitModeChangeRuntimeProbe(rime, 42, RabbitConfigSnapshot())
        tray := RabbitSwitcherStatusTrayProbe()
        input := RabbitKeyReplayControllerProbe(rime, RabbitInputCandidateProbe(), runtime, tray)
        try {
            runtime.UpdateWinAscii(!target, true)
            input.ProcessKey("CapsLock", 0)
            runtime.UpdateWinAscii()
            AssertEqual(target, current.is_ascii_mode, "The next focus poll undid a successful mode switch.")
            AssertEqual(0, tray.status_tips.Length, "Missing pre-key status produced a speculative tip.")
        } finally {
            runtime.Dispose()
        }
    }
}

class RabbitModeChangeRuntimeProbe extends RabbitRuntimeState {
    UpdateStateLabels() {
    }

    UpdateWinAscii(target := false, use_target := false) {
        super.UpdateWinAscii(target, use_target, "editor.exe")
    }
}

class RabbitModeChangeRimeProbe extends RabbitSwitcherStatusRimeProbe {
    get_option(*) {
        return this.statuses[2].is_ascii_mode
    }

    set_option(session_id, option, value) {
        this.statuses[2].is_ascii_mode := value
    }
}

TestFailedStatusCopy() {
    local rime := RabbitCommitRimeProbe([{schema_id: "bad"}])
    local input := RabbitKeyReplayControllerProbe(
        rime, RabbitInputCandidateProbe(), RabbitSwitcherStatusRuntimeProbe(), RabbitSwitcherStatusTrayProbe()
    )
    local critical_before := A_IsCritical
    AssertThrows(input.ProcessTextKey.Bind(input, "a", 0), "A broken status was accepted.")
    AssertEqual(1, rime.freed_statuses, "A failed status getter leaked the native status.")
    AssertEqual(critical_before, A_IsCritical, "A failed status copy left input in a critical section.")
}

TestDisposeDuringCommit() {
    local status := RabbitSwitcherStatus("probe", "Probe", false)
    local rime := RabbitCommitRimeProbe([status, status])
    local input := RabbitKeyReplayControllerProbe(
        rime, RabbitInputCandidateProbe(), RabbitSwitcherStatusRuntimeProbe(), RabbitSwitcherStatusTrayProbe()
    )
    local critical_before := A_IsCritical
    input.DefineProp("SendCommittedText", {Call: DisposeDuringSend})
    input.ProcessTextKey("b", 0)
    AssertTrue(input.disposed, "The commit did not exercise runtime replacement.")
    AssertEqual(0, rime.context_reads, "Input queried the retired session after a blocking send.")
    AssertEqual(critical_before, A_IsCritical, "Runtime replacement changed the caller's critical state.")

    DisposeDuringSend(controller, text, *) {
        AssertEqual(critical_before, A_IsCritical, "The blocking send ran inside the Rime critical section.")
        AssertEqual(1, rime.freed_commits, "The commit was still live when sending started.")
        controller.Dispose()
    }
}

TestInputRefreshWork() {
    local context := {composition: {length: 0}, menu: {num_candidates: 0}}
    local rime := RabbitRefreshRimeProbe([], context), candidate := RabbitInputCandidateProbe()
    local input := RabbitKeyReplayControllerProbe(
        rime, candidate, RabbitSwitcherStatusRuntimeProbe(), RabbitSwitcherStatusTrayProbe()
    )
    local critical_before := A_IsCritical
    ; Simulate another hotkey interrupting a blocking text send without sending OS input.
    input.DefineProp("SendCommittedText", {Call: (sender, *) => sender.ProcessTextKey("b", 0)})
    input.ProcessTextKey("a", 0)
    AssertEqual(1, rime.context_reads, "A steady key did not query the current context exactly once.")
    AssertEqual(1, candidate.hide_calls, "The steady key did not hide the empty candidate window.")
    CommitWithInterruption()
    AssertEqual(3, rime.process_index, "The interrupting hotkey did not reach Rime.")
    AssertEqual(1, rime.freed_commits, "The interrupted commit was not released exactly once.")
    AssertEqual(3, candidate.hide_calls, "A stale refresh replaced the interrupting key's candidate update.")
    AssertEqual(2, rime.context_reads, "The interrupted key read the newer key's context after sending.")
    AssertEqual(rime.context_reads, rime.freed_contexts_count, "A context leaked during reentrant input.")
    AssertEqual(critical_before, A_IsCritical, "Reentrant input changed the outer critical state.")
    if EnvGet("RABBIT_PERF") = "1" {
        FileAppend("METRIC: input_reentrant_context_reads=" . (rime.context_reads - 1) . Chr(10), "*")
        RabbitPerformance.Measure("input_steady_empty", input.ProcessTextKey.Bind(input, "a", 0), 1000)
        RabbitPerformance.Measure("input_reentrant_pair", CommitWithInterruption, 1000)
    }

    CommitWithInterruption() {
        rime.pending_commit := true
        input.ProcessTextKey("a", 0)
    }
}

class RabbitInputRimeProbe {
    __New() {
        this.clear_calls := 0
        this.cleared_session_id := 0
    }

    clear_composition(session_id) {
        this.clear_calls++
        this.cleared_session_id := session_id
    }
}

RabbitSwitcherStatus(schema_id, schema_name, ascii_mode) {
    return {
        schema_id: schema_id,
        schema_name: schema_name,
        is_ascii_mode: ascii_mode,
        is_full_shape: false,
        is_ascii_punct: false
    }
}

class RabbitSwitcherStatusRimeProbe {
    __New(statuses) {
        this.statuses := statuses
        this.status_index := 0
    }

    get_status(session_id) {
        this.status_index++
        return this.statuses[this.status_index]
    }

    free_status(status) {
    }

    process_key(session_id, keycode, mask) {
        return true
    }

    get_commit(session_id) {
        return 0
    }

    get_context(session_id) {
        return 0
    }
}

class RabbitCommitRimeProbe extends RabbitSwitcherStatusRimeProbe {
    commit_on_key := 1
    process_count := 0
    freed_statuses := 0
    freed_commits := 0
    context_reads := 0

    process_key(*) {
        this.process_count++
        return this.process_count = this.commit_on_key
    }

    free_status(status) {
        AssertTrue(status, "The input controller freed a null status.")
        this.freed_statuses++
    }

    get_commit(*) {
        return this.process_count = this.commit_on_key ? {text: "committed"} : 0
    }

    free_commit(*) {
        this.freed_commits++
    }

    get_context(*) {
        this.context_reads++
        return 0
    }
}

class RabbitSwitcherStatusRuntimeProbe {
    __New() {
        this.ascii_mode_false_label_abbr := "中"
        this.ascii_mode_true_label_abbr := "西"
        this.full_shape_false_label_abbr := "半"
        this.full_shape_true_label_abbr := "全"
        this.ascii_punct_false_label_abbr := "。"
        this.ascii_punct_true_label_abbr := "."
        this.state_label_updates := 0
    }

    UpdateStateLabels() {
        this.state_label_updates++
    }

    UpdateWinAscii(target, use_target) {
    }
}

class RabbitSwitcherStatusTrayProbe {
    __New() {
        this.status_tips := []
    }

    UpdateTip(schema_name, ascii_mode, full_shape, ascii_punct) {
    }

    UpdateSchemaIcon(schema_id) {
    }

    ShowStatusTip(text, show_icon := false) {
        this.status_tips.Push({ text: text, show_icon: show_icon })
    }
}

class RabbitInputCandidateProbe {
    __New() {
        this.hide_calls := 0
    }

    Hide() {
        this.hide_calls++
    }
}

CreatePlacementContext() {
    return {
        composition: { preedit: "x", sel_start: 0, sel_end: 0, cursor_pos: 1 },
        menu: { candidates: [], highlighted_candidate_index: 0, num_candidates: 0, page_no: 0, page_size: 5 }
    }
}

class RabbitInputPlacementCandidateProbe {
    __New(anchor_bottom) {
        this.style := RabbitUIStyleSnapshot()
        this.anchor_bottom := anchor_bottom
        this.received_caret_bottom := 0
        this.show_x := 0
        this.show_y := 0
        this.flow_anchor_bottom := false
    }

    BuildInputPresentation(presentation, &width, &height, max_width, caret) {
        width := 140
        height := 50
    }

    GetPopupAnchorBottom(caret_bottom) {
        this.received_caret_bottom := caret_bottom
        return this.anchor_bottom
    }

    SetFlowAnimationAnchor(anchor_bottom) {
        this.flow_anchor_bottom := anchor_bottom
    }

    Show(x, y) {
        this.show_x := x
        this.show_y := y
    }
}

class RabbitInputHotkeysConfigProbe {
    __New(values, good_old_caps_lock := -1) {
        this.values := values
        this.good_old_caps_lock := good_old_caps_lock
    }

    config_begin_list(config, path) {
        return 0
    }

    config_begin_map(config, path) {
        return RabbitInputHotkeysMapIterator(this.values)
    }

    config_next(iter) {
        return iter.MoveNext()
    }

    config_get_string(config, path) {
        local parts := StrSplit(path, "/")
        return this.values[parts[parts.Length]]
    }

    config_test_get_bool(config, path, &value) {
        if this.good_old_caps_lock = -1 {
            return false
        }
        value := this.good_old_caps_lock
        return true
    }

    config_end(iter) {
    }
}

class RabbitInputHotkeysMapIterator {
    __New(values) {
        this.keys := []
        local key
        for key, _ in values {
            this.keys.Push(key)
        }
        this.index := 0
        this.key := ""
        this.path := ""
    }

    MoveNext() {
        this.index++
        if this.index > this.keys.Length {
            return false
        }
        this.key := this.keys[this.index]
        this.path := "ascii_composer/switch_key/" . this.key
        return true
    }
}

class RabbitInputTargetProbe {
    __New(result) {
        this.result := result
    }

    Classify(*) {
        return this.result
    }
}

class RabbitInputTargetSwitchProbe {
    process_name := ""

    __New(result) {
        this.result := result
    }

    Classify(foreground_hwnd, &editor, &force_direct, &process_name) {
        process_name := this.process_name
        return this.result
    }
}

class RabbitInputTargetControllerProbe extends RabbitInputController {
    __New(rime, candidate_box, input_target) {
        super.__New(
            rime,
            42,
            candidate_box,
            RabbitConfigSnapshot(),
            {},
            {},
            input_target
        )
        this.replayed_keys := []
    }

    GetForegroundWindow() {
        return 100
    }

    ReplayInput(key, mask, pass_through := false, single_event := false) {
        this.replayed_keys.Push({
            key: key,
            mask: mask,
            pass_through: pass_through
        })
    }
}

class RabbitCommitSenderProbe extends RabbitInputController {
    __New(config := 0) {
        super.__New(
            RabbitRefreshRimeProbe([]), 42, RabbitInputCandidateProbe(), config ? config : RabbitConfigSnapshot(),
            RabbitSwitcherStatusRuntimeProbe(), RabbitSwitcherStatusTrayProbe(),
            RabbitInputTargetSwitchProbe(RabbitInputTarget.UNKNOWN), RabbitPasswordFieldDetectorProbe(false)
        )
        this.direct_texts := []
        this.clipboard_texts := []
    }

    GetForegroundWindow() {
        return 100
    }

    SendTextDirect(text) {
        this.direct_texts.Push(text)
    }

    SendTextByClipboard(text) {
        this.clipboard_texts.Push(text)
    }
}

class RabbitPasswordFieldDetectorProbe {
    __New(is_password) {
        this.is_password := is_password
    }

    IsFocusedPasswordField() {
        return this.is_password
    }
}

class RabbitPasswordBypassControllerProbe extends RabbitInputController {
    hotkey_callbacks := Map()
    replayed_keys := []

    __New(rime, candidate_box, config, detector) {
        super.__New(
            rime,
            42,
            candidate_box,
            config,
            {},
            {},
            RabbitInputTargetProbe(RabbitInputTarget.UNKNOWN),
            detector
        )
    }

    ApplyHotKey(name, callback?, options := "") {
        if IsSet(callback) {
            this.hotkey_callbacks[name] := callback
        }
    }

    ReplayInput(key, mask, pass_through := false, single_event := false) {
        this.replayed_keys.Push({ key: key, mask: mask })
    }
}

TestAsciiCharacterReplayClosesSystemIme() {
    local rime := RabbitKeyReplayRimeProbe([false, false, false, false, false, false, true, false])
    local target := RabbitInputTargetSwitchProbe(RabbitInputTarget.UNKNOWN)
    local input := RabbitKeyReplayControllerProbe(
        rime, RabbitInputCandidateProbe(), RabbitSwitcherStatusRuntimeProbe(), RabbitSwitcherStatusTrayProbe(), target
    )

    input.ProcessTextKey("h", 0)
    AssertEqual(0, input.ime_close_requests.Length, "Chinese mode replay closed the system IME.")

    rime.status.is_ascii_mode := true
    input.ProcessTextKey("H", KeyDef.mask["Shift"])
    AssertEqual(100, input.ime_close_requests[1], "The close request did not target the foreground window.")
    AssertEqual(1, input.replayed_keys[2].ime_close_count, "The character was replayed before closing the IME.")

    input.ProcessTextKey("H", KeyDef.mask["Shift"] | KeyDef.mask["Up"])
    input.ProcessTextKey("Enter", 0)
    input.ProcessConfiguredKey("h", KeyDef.mask["Ctrl"])
    input.ProcessConfiguredKey("h", 0, true)
    input.ProcessTextKey("h", 0)
    target.result := RabbitInputTarget.NO
    input.ProcessTextKey("h", 0)
    AssertEqual(1, input.ime_close_requests.Length, "An unrelated key closed the system IME.")

    target.result := RabbitInputTarget.YES
    input.ProcessTextKey("Space", 0)
    AssertEqual(2, input.ime_close_requests.Length, "An unhandled space did not close the system IME.")
}

TestUpReplayPairsWithReplayedDown() {
    local rime := RabbitKeyReplayRimeProbe([false, false])
    local candidate_box := RabbitInputCandidateProbe()
    local runtime_state := RabbitSwitcherStatusRuntimeProbe()
    local tray := RabbitSwitcherStatusTrayProbe()
    local input := RabbitKeyReplayControllerProbe(rime, candidate_box, runtime_state, tray)

    input.ProcessTextKey("h", 0)
    AssertEqual(1, input.replayed_keys.Length, "The unhandled key-down was not replayed.")
    AssertEqual("h", input.replayed_keys[1].key, "The wrong key-down was replayed.")
    AssertTrue(
        input.replayed_down.Has("h") && input.replayed_down["h"],
        "The replayed key-down was not marked."
    )

    input.ProcessTextKey("h", KeyDef.mask["Up"])
    AssertEqual(2, input.replayed_keys.Length, "The paired key-up was not replayed.")
    AssertEqual("h", input.replayed_keys[2].key, "The wrong key-up was replayed.")
    AssertTrue(
        input.replayed_keys[2].mask & KeyDef.mask["Up"],
        "The replayed key-up lost its release mask."
    )
    AssertTrue(!input.replayed_down.Has("h"), "The replay mark survived the key-up.")
}

TestUpNotReplayedWhenDownHandled() {
    local rime := RabbitKeyReplayRimeProbe([true, false])
    local candidate_box := RabbitInputCandidateProbe()
    local runtime_state := RabbitSwitcherStatusRuntimeProbe()
    local tray := RabbitSwitcherStatusTrayProbe()
    local input := RabbitKeyReplayControllerProbe(rime, candidate_box, runtime_state, tray)

    input.ProcessTextKey("h", 0)
    AssertEqual(0, input.replayed_keys.Length, "The handled key-down was replayed.")
    AssertTrue(!input.replayed_down.Has("h"), "A handled key-down was marked as replayed.")

    input.ProcessTextKey("h", KeyDef.mask["Up"])
    AssertEqual(0, input.replayed_keys.Length, "The orphaned key-up was replayed to the target.")
    AssertTrue(!input.replayed_down.Has("h"), "An unhandled release left a replay mark.")
}

TestPassThroughKeyNotMarked() {
    local rime := RabbitKeyReplayRimeProbe([false, false])
    local candidate_box := RabbitInputCandidateProbe()
    local runtime_state := RabbitSwitcherStatusRuntimeProbe()
    local tray := RabbitSwitcherStatusTrayProbe()
    local input := RabbitKeyReplayControllerProbe(rime, candidate_box, runtime_state, tray)

    input.ProcessConfiguredKey("h", 0, true)
    AssertEqual(0, input.replayed_keys.Length, "A pass-through key was replayed.")
    AssertTrue(!input.replayed_down.Has("h"), "A pass-through key set a replay mark.")
}

TestNonTextTargetTracksReplayPairing() {
    local rime := RabbitInputRimeProbe()
    local candidate_box := RabbitInputCandidateProbe()
    local input := RabbitInputTargetControllerProbe(
        rime,
        candidate_box,
        RabbitInputTargetProbe(RabbitInputTarget.NO)
    )
    input.composition_owner_hwnd := 100
    input.prev_show := true

    input.ProcessTextKey("h", 0)
    AssertTrue(input.replayed_down.Has("h"), "A non-text key-down was not marked.")

    input.ProcessTextKey("h", KeyDef.mask["Up"])
    AssertTrue(!input.replayed_down.Has("h"), "A non-text key-up did not clear the replay mark.")
}

TestNoTargetUpWithoutReplayMarkIsSafe() {
    local rime := RabbitKeyReplayRimeProbe([true])
    local candidate_box := RabbitInputCandidateProbe()
    local runtime_state := RabbitSwitcherStatusRuntimeProbe()
    local tray := RabbitSwitcherStatusTrayProbe()
    local target := RabbitInputTargetSwitchProbe(RabbitInputTarget.UNKNOWN)
    local input := RabbitKeyReplayControllerProbe(
        rime,
        candidate_box,
        runtime_state,
        tray,
        target
    )

    ; The key-down is handled by Rime in a text target: not replayed, not marked.
    input.ProcessTextKey("w", 0)
    AssertEqual(0, input.replayed_keys.Length, "The handled key-down was replayed.")
    AssertTrue(!input.replayed_down.Has("w"), "A handled key-down was marked as replayed.")

    ; The release arrives after focus moved to a non-text target: the missing
    ; mark must not crash the replay-bookkeeping path.
    target.result := RabbitInputTarget.NO
    input.ProcessTextKey("w", KeyDef.mask["Up"])
    AssertEqual(1, input.replayed_keys.Length, "The non-text key-up was not replayed.")
    AssertTrue(!input.replayed_down.Has("w"), "The key-up left a replay mark behind.")
}

class RabbitKeyReplayControllerProbe extends RabbitInputController {
    __New(rime, candidate_box, runtime_state, tray, input_target := 0) {
        super.__New(
            rime,
            42,
            candidate_box,
            RabbitConfigSnapshot(),
            runtime_state,
            tray,
            input_target ? input_target : RabbitInputTargetProbe(RabbitInputTarget.UNKNOWN)
        )
        this.replayed_keys := []
        this.ime_close_requests := []
    }

    GetForegroundWindow() {
        return 100
    }

    CloseSystemImeForReplay(foreground_hwnd) {
        this.ime_close_requests.Push(foreground_hwnd)
    }

    SendCommittedText(text, *) {
        this.sent_text := text
    }

    ReplayInput(key, mask, pass_through := false, single_event := false) {
        this.replayed_keys.Push({
            key: key,
            mask: mask,
            pass_through: pass_through,
            ime_close_count: this.ime_close_requests.Length
        })
    }
}

class RabbitKeyReplayRimeProbe {
    __New(process_results, context := 0) {
        this.process_results := process_results
        this.process_index := 0
        this.context := context
        this.freed_contexts := []
        this.status := {
            schema_id: "probe",
            schema_name: "probe",
            is_ascii_mode: false,
            is_full_shape: false,
            is_ascii_punct: false
        }
    }

    get_status(session_id) {
        return this.status
    }

    free_status(status) {
    }

    process_key(session_id, keycode, mask) {
        this.process_index++
        this.last_keycode := keycode
        return this.process_results[this.process_index]
    }

    get_commit(session_id) {
        return 0
    }

    get_context(session_id) {
        return this.context
    }

    free_context(context) {
        this.freed_contexts.Push(context)
    }
}

class RabbitRefreshRimeProbe extends RabbitKeyReplayRimeProbe {
    pending_commit := false
    freed_commits := 0
    context_reads := 0
    freed_contexts_count := 0

    process_key(*) {
        this.process_index++
        return true
    }

    get_commit(*) {
        if !this.pending_commit {
            return 0
        }
        this.pending_commit := false
        return {text: "committed"}
    }

    free_commit(*) {
        this.freed_commits++
    }

    get_context(*) {
        this.context_reads++
        return this.context
    }

    free_context(*) {
        this.freed_contexts_count++
    }
}
