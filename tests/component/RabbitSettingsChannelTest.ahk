/*
 * Copyright (c) 2023 - 2026 Xuesong Peng <pengxuesong.cn@gmail.com>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#Requires AutoHotkey v2.0
#NoTrayIcon
#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitDeploymentPlan.ahk
#Include ..\..\Lib\RabbitMaintenanceIpc.ahk
#Include ..\..\Lib\RabbitSettingsChannel.ahk
#Include ..\..\Lib\RabbitSettingsHost.ahk

try {
    RunTest("settings messages require the expected peer and token", TestSettingsChannelPair)
    RunTest("settings and maintenance windows share WM_COPYDATA", TestSettingsChannelCoexistence)
    RunTest("settings host forwards maintenance and restores recording on disconnect", TestSettingsHostMessages)
    ExitApp(test_failure_count ? 1 : 0)
} catch Any as startup_error {
    TestReportFailure("settings channel startup", startup_error)
    ExitApp(1)
}

TestSettingsChannelPair() {
    local token := RabbitCreateIpcToken(), received := [], replies := []
    local host := RabbitSettingsChannel(token, (fields*) => (received.Push(fields), true))
    local peer, other
    try {
        AssertThrows(() => RabbitSettingsChannel("bad", (*) => true), "Malformed channel token accepted.")
        peer := RabbitSettingsChannel(token, (fields*) => (replies.Push(fields), true), host.window.Hwnd)
        other := RabbitSettingsChannel(RabbitCreateIpcToken(), (*) => true, host.window.Hwnd)
        AssertTrue(!peer.Send("hello"), "Host accepted a peer before publishing its PID.")
        host.peer_pid := ProcessExist()
        AssertTrue(!other.Send("hello"), "Wrong token acquired the settings channel.")
        AssertTrue(!peer.Send("sync"), "A command bypassed the handshake.")
        AssertTrue(!peer.Send("hello", "unexpected"), "Handshake accepted extra fields.")
        AssertTrue(peer.Send("hello") && host.Connected(), "Settings handshake failed.")
        other.token := token
        AssertTrue(!other.Send("sync"), "A different window in the same process replaced the peer.")
        AssertTrue(!peer.Send("sync", "a" . Chr(10) . "b"), "A field contained a message delimiter.")
        AssertTrue(!peer.Send("sync", Format("{:32768}", "x")), "Oversize message accepted.")
        AssertEqual(0, received.Length, "An invalid message reached the host.")
        AssertTrue(peer.Send("dictionary", "backup", "拼音", ""), "Sending to the host failed.")
        AssertEqual("拼音", received[1][3], "UTF-16 payload changed.")
        AssertEqual(4, received[1].Length, "The empty final dictionary path was lost.")
        AssertTrue(host.Send("show", "appearance"), "Sending to the settings window failed.")
        AssertEqual("appearance", replies[1][2], "The wrong settings page arrived.")
        peer.Dispose()
        AssertTrue(!host.Connected() && !host.Send("show"), "Disconnected peer remained reachable.")
    } finally {
        if IsSet(other) {
            other.Dispose()
        }
        if IsSet(peer) {
            peer.Dispose()
        }
        host.Dispose()
    }
}

TestSettingsChannelCoexistence() {
    local original := RabbitMaintenanceIpcServer.TITLE_PREFIX, first, maintenance, host, peer, result
    local requests := [], settings := [], endpoint
    local submit := (command) => (requests.Push(command), true)
    ; Never publish the production discovery prefix or search for another running frontend.
    RabbitMaintenanceIpcServer.TITLE_PREFIX := "RabbitSettingsTest-" . RabbitCreateIpcToken() . "-"
    try {
        for first in [true, false] {
            maintenance := host := peer := 0
            try {
                if first {
                    maintenance := RabbitMaintenanceIpcServer(submit)
                }
                host := RabbitSettingsChannel(RabbitCreateIpcToken(), (command) => (settings.Push(command), true))
                host.peer_pid := ProcessExist()
                peer := RabbitSettingsChannel(host.token, (*) => true, host.window.Hwnd)
                if !first {
                    maintenance := RabbitMaintenanceIpcServer(submit)
                }
                RabbitTestMaintenanceClient.endpoint := {hwnd: maintenance.window.Hwnd, token: maintenance.token}
                AssertTrue(peer.Send("hello") && peer.Send("language"), "Maintenance intercepted a settings message.")
                result := RabbitTestMaintenanceClient.Submit("sync")
                AssertEqual(RabbitMaintenanceIpcServer.ACCEPTED, result.result, "Settings intercepted maintenance.")
                AssertEqual(A_Index, requests.Length, "Wrong number of maintenance requests.")
                AssertEqual(A_Index, settings.Length, "Wrong number of settings messages.")
                AssertEqual("sync", requests[A_Index], "Incorrect maintenance request.")
                AssertEqual("language", settings[A_Index], "Incorrect settings message.")
            } finally {
                RabbitTestMaintenanceClient.endpoint := 0
                for endpoint in [peer, host, maintenance] {
                    if endpoint {
                        endpoint.Dispose()
                    }
                }
            }
        }
    } finally {
        RabbitMaintenanceIpcServer.TITLE_PREFIX := original
    }
}

class RabbitTestMaintenanceClient extends RabbitMaintenanceIpcClient {
    static endpoint := 0
    static FindEndpoint() => this.endpoint
}

TestSettingsHostMessages() {
    local requests := [], notices := [], process := RabbitSettingsProcessProbe(), languages := []
    local host := RabbitSettingsHost((fields*) => (requests.Push(fields), true), () => languages.Push(true))
    local child, plan := RabbitDeploymentPlan.RabbitConfig().RequireSchemaConfig("luna_pinyin")
    local install_plan := RabbitDeploymentPlan.FullRedeploy().Serialize()
    local path := A_Temp . "\用户词典 文件.txt"
    host.process := process
    host.input_suspension := RabbitSettingsRecordingProbe()
    try {
        host.channel := RabbitSettingsChannel(RabbitCreateIpcToken(), host.Receive.Bind(host))
        host.channel.peer_pid := process.pid
        child := RabbitSettingsChannel(host.channel.token, (fields*) => (notices.Push(fields), true),
            host.channel.window.Hwnd)
        AssertTrue(child.Send("hello") && child.Send("ready", child.window.Hwnd), "Settings never became ready.")
        AssertTrue(!child.Send("closed", "extra") && !host.closing, "Malformed close discarded the window.")
        AssertTrue(!child.Send("language", "extra") && !languages.Length, "Malformed language notification ran.")
        AssertTrue(!child.Send("recording", "2"), "Invalid recording state was accepted.")
        AssertTrue(!child.Send("sync", "extra"), "Sync accepted an argument.")
        AssertTrue(!child.Send("deploy", "v1"), "An empty deployment plan was accepted.")
        AssertTrue(!child.Send("deploy", "v1|schema:../bad"), "An invalid schema ID was accepted.")
        AssertTrue(!child.Send("install", install_plan), "An ordinary settings window requested installation.")
        AssertTrue(!child.Send("dictionary", "unknown", "拼音", path), "Invalid dictionary action accepted.")
        AssertTrue(!child.Send("dictionary", "export", "拼音", ""), "Export accepted an empty path.")
        AssertEqual(0, requests.Length, "Invalid requests reached the maintenance callback.")
        AssertTrue(child.Send("language") && languages.Length = 1, "Language notification did not run.")
        AssertTrue(child.Send("deploy", plan.Serialize()), "Deployment was rejected.")
        AssertEqual(plan.Serialize(), requests[1][2].Serialize(), "Deployment scope changed.")
        AssertTrue(child.Send("dictionary", "export", "拼音", path), "Dictionary operation was rejected.")
        AssertEqual(path, requests[2][4], "Dictionary path changed.")
        AssertTrue(child.Send("sync"), "Sync was rejected.")
        AssertEqual("sync", requests[3][1], "Wrong maintenance command.")
        host.installing := true
        host.BeginMaintenance("deploy")
        AssertTrue(!child.Send("recording", 1), "Recording began during maintenance.")
        AssertTrue(host.PrepareForMaintenance(), "Could not prepare the settings process.")
        host.ResumeAfterMaintenance(0)
        AssertTrue(host.installing, "A successful ordinary deployment ended installation.")
        AssertEqual("prepare", notices[1][1], "Missing preparation message.")
        AssertEqual("resume", notices[2][1], "Missing resume message.")
        host.BeginMaintenance("sync")
        AssertTrue(host.PrepareForMaintenance(), "Could not prepare a second operation.")
        child.receiver := (*) => false
        host.ResumeAfterMaintenance(1)
        AssertTrue(host.pending_resume, "A busy settings window lost the maintenance result.")
        child.receiver := (fields*) => (notices.Push(fields), true)
        host.Poll()
        AssertTrue(!host.pending_resume, "Delivery did not clear the pending result.")
        AssertEqual("resume", notices[4][1], "The host did not retry the resume message.")
        AssertEqual("1", notices[4][2], "The retry lost the error code.")
        AssertTrue(!child.Send("install", "v1|rabbit"), "A partial deployment requested installation.")
        AssertTrue(!child.Send("install", "v1|workspace"), "An install skipped the Rabbit config.")
        AssertTrue(child.Send("install", install_plan), "The installation request was rejected.")
        AssertEqual("install", requests[4][1], "The host lost the installation command.")
        AssertEqual(install_plan, requests[4][2].Serialize(), "The host changed the installation plan.")
        host.BeginMaintenance("install")
        host.ResumeAfterMaintenance(1)
        AssertTrue(host.installing, "A failed installation released the wizard.")
        AssertTrue(child.Send("install", install_plan), "The failed installation could not be retried.")
        host.BeginMaintenance("install")
        host.ResumeAfterMaintenance(0)
        AssertTrue(!host.installing, "The host remained in installation mode after success.")
        AssertTrue(child.Send("recording", 1) && host.input_suspension.recording, "Recording did not start.")
        ; Simulate a child exiting before it could notify the host or end key capture.
        child.Dispose()
        process.running := false
        host.Poll()
        AssertTrue(!host.input_suspension.recording, "Input remained suspended after the child exited.")
        AssertTrue(process.closed && !host.channel && !host.window_hwnd, "Host retained a stale endpoint.")
    } finally {
        if IsSet(child) {
            child.Dispose()
        }
        host.Dispose()
    }
}

class RabbitSettingsProcessProbe {
    pid := ProcessExist()
    running := true
    closed := false
    IsRunning() => this.running
    ExitCode() => 0

    Close() {
        this.closed := true
    }
}

class RabbitSettingsRecordingProbe {
    recording := false

    SetRecording(enabled) {
        this.recording := enabled
    }
}
