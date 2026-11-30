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
#Include RabbitI18n.ahk
#Include RabbitCommandLine.ahk
#Include RabbitConfigSnapshot.ahk
#Include RabbitInputSuspension.ahk
#Include RabbitAbout.ahk

RabbitSetupMaintenanceTray() {
    A_IconTip := RabbitI18n.Text("tray.maintenance")
    A_TrayMenu.Delete()
    A_TrayMenu.Add(RabbitI18n.Text("tray.exit"), (*) => ExitApp())
    RabbitUpdateMaintenanceTrayIcon()
}

RabbitUpdateMaintenanceTrayIcon() {
    if A_IsCompiled {
        TraySetIcon(A_ScriptFullPath, 3)
    } else if FileExist("Lib\rabbit-alt.ico") {
        TraySetIcon("Lib\rabbit-alt.ico", , true)
    }
}

RabbitLaunchDeployer(command, args*) {
    local argument
    local command_line := []
    if A_IsCompiled {
        command_line.Push(A_ScriptFullPath)
    } else {
        command_line.Push(A_AhkPath, A_ScriptFullPath)
    }
    command_line.Push("--deployer")
    if command {
        command_line.Push(command)
    }
    for argument in args {
        command_line.Push(argument)
    }
    Run(RabbitBuildCommandLine(command_line))
}

class RabbitTrayController {
    __New(
        rime_api,
        session_id,
        candidate_box,
        config,
        runtime_state,
        settings_callback,
        maintenance_callback,
        status_tip := 0
    ) {
        this.settings_callback := settings_callback
        this.maintenance_callback := maintenance_callback
        ; The tray survives frontend rebuilds and owns the user's pause choice.
        this.input_suspension := RabbitInputSuspension()
        this.schema_name := ""
        this.ascii_mode := false
        this.full_shape := false
        this.ascii_punct := false
        this.current_schema_icon := ""
        this.about_dialog := 0
        ; TraySetIcon loads the icon from disk or the executable resource on
        ; every call. Remember the last resolved icon so repeated calls with an
        ; unchanged key do not reload it.
        this.last_icon_key := ""
        this.BindRuntime(
            rime_api,
            session_id,
            candidate_box,
            config,
            runtime_state,
            status_tip
        )
    }

    BindRuntime(rime_api, session_id, candidate_box, config, runtime_state, status_tip := 0) {
        this.rime := rime_api
        this.session_id := session_id
        this.candidate_box := candidate_box
        this.config := config
        this.runtime_state := runtime_state
        this.status_tip := status_tip
        this.last_icon_key := ""
        this.tip_cache := 0
    }

    UnbindRuntime() {
        this.rime := 0
        this.session_id := 0
        this.candidate_box := 0
        this.config := 0
        this.runtime_state := 0
        this.status_tip := 0
        this.tip_cache := 0
    }

    SetupMenu() {
        static rabbit_script := Format("`"{}\Rabbit.ahk`"", A_ScriptDir)
        static rabbit_ico := Format("{}\Lib\rabbit.ico", A_ScriptDir)
        A_TrayMenu.Delete()
        A_TrayMenu.Add(
            RabbitI18n.Text("tray.settings"),
            (*) => this.StartSettings()
        )
        A_TrayMenu.Add(
            RabbitI18n.Text("tray.dictionary"),
            (*) => this.StartSettings("dictionary")
        )
        A_TrayMenu.Add(
            RabbitI18n.Text("tray.sync"),
            (*) => this.StartSettings("maintenance")
        )
        A_TrayMenu.Add()
        A_TrayMenu.Add(RabbitI18n.Text("tray.user_folder"), (*) => Run(RabbitUserDataPath()))
        A_TrayMenu.Add(
            RabbitI18n.Text(A_IsCompiled ? "tray.program_folder" : "tray.script_folder"),
            (*) => Run(A_ScriptDir)
        )
        A_TrayMenu.Add(RabbitI18n.Text("tray.log_folder"), (*) => Run(RabbitLogPath()))
        A_TrayMenu.Add()

        if FileExist(A_Startup . "\Rabbit.lnk") {
            A_TrayMenu.Add(
                RabbitI18n.Text("tray.remove_startup"),
                (*) => (FileDelete(A_Startup . "\Rabbit.lnk"), this.SetupMenu())
            )
        } else {
            A_TrayMenu.Add(
                RabbitI18n.Text("tray.add_startup"),
                (*) => (
                    FileCreateShortcut(
                        A_AhkPath,
                        A_Startup . "\Rabbit.lnk",
                        A_ScriptDir,
                        rabbit_script,
                        RabbitI18n.Text("tray.product"),
                        rabbit_ico
                    ),
                    this.SetupMenu()
                )
            )
        }
        A_TrayMenu.Add(
            RabbitI18n.Text("tray.desktop_shortcut"),
            (*) => FileCreateShortcut(
                A_AhkPath,
                A_Desktop . "\Rabbit.lnk",
                A_ScriptDir,
                rabbit_script,
                RabbitI18n.Text("tray.product"),
                rabbit_ico
            )
        )
        A_TrayMenu.Add()
        A_TrayMenu.Add(RabbitI18n.Text("tray.homepage"), (*) => Run("https://github.com/rimeinn/rabbit"))
        A_TrayMenu.Add(RabbitI18n.Text("tray.discussions"), (*) => Run("https://github.com/rimeinn/rabbit/discussions"))
        A_TrayMenu.Add(RabbitI18n.Text("tray.about"), (*) => this.StartAbout())
        A_TrayMenu.Add()
        A_TrayMenu.Add(RabbitI18n.Text("tray.updates"), (*) => this.CheckNewVersion())
        A_TrayMenu.Add(
            RabbitI18n.Text("tray.deploy"),
            (*) => this.StartDeployer("deploy")
        )
        A_TrayMenu.Add()
        A_TrayMenu.Add(
            this.input_suspension.user_suspended ? RabbitI18n.Text("tray.enable") : RabbitI18n.Text("tray.disable"),
            (*) => this.ToggleSuspend()
        )
        A_TrayMenu.Add(RabbitI18n.Text("tray.exit"), (*) => ExitApp())
    }

    UseLegacySettings() {
        return RabbitIsOldWindows()
    }

    StartAbout() {
        if this.about_dialog && !this.about_dialog.disposed {
            WinActivate("ahk_id " . this.about_dialog.Hwnd)
            return true
        }
        this.about_dialog := this.CreateAboutDialog()
        this.about_dialog.Show("Center")
        return true
    }

    CreateAboutDialog() {
        return RabbitAboutDialog()
    }

    Dispose() {
        if this.about_dialog && !this.about_dialog.disposed {
            this.about_dialog.Dispose()
        }
        this.about_dialog := 0
    }

    StartSettings(page_id := "") {
        if this.UseLegacySettings() {
            if page_id = "dictionary" {
                return this.StartDeployer("legacy-settings", "dictionary")
            }
            if page_id = "maintenance" {
                return this.StartDeployer("sync")
            }
            return this.StartDeployer("legacy-settings")
        }
        if page_id {
            return this.settings_callback.Call(page_id)
        }
        return this.settings_callback.Call()
    }

    StartDeployer(command, args*) {
        if command != "deploy" && command != "sync" {
            args.Push("--return-to-rabbit")
        }
        return this.maintenance_callback.Call(command, args*)
    }

    ToggleSuspend() {
        if !this.rime || !this.session_id {
            return false
        }
        if this.candidate_box && HasMethod(this.candidate_box, "Hide") {
            this.candidate_box.Hide()
        }
        this.rime.clear_composition(this.session_id)
        this.input_suspension.SetUserSuspended(!this.input_suspension.user_suspended)
        this.UpdateTip()
        this.UpdateIcon()
        if this.config.show_tips {
            this.ShowStatusTip(RabbitI18n.Text(
                this.input_suspension.user_suspended ? "frontend.status_disabled" : "frontend.status_enabled"))
        }
        this.SetupMenu()
    }

    OnClick(wParam, lParam, msg, hWnd) {
        local status_text
        if !this.rime || !this.session_id || this.input_suspension.user_suspended {
            return
        }
        if lParam == WM_LBUTTONDOWN {
            this.runtime_state.BeginTrayIconClick()
        } else if lParam == WM_LBUTTONUP {
            if !this.runtime_state.on_tray_icon_click {
                this.runtime_state.BeginTrayIconClick()
            }
            try {
                if this.candidate_box && HasMethod(this.candidate_box, "Hide") {
                    this.candidate_box.Hide()
                }
                this.rime.clear_composition(this.session_id)
                local old_ascii_mode := this.rime.get_option(this.session_id, "ascii_mode")
                this.rime.set_option(this.session_id, "ascii_mode", !old_ascii_mode)
                local new_ascii_mode := this.rime.get_option(this.session_id, "ascii_mode")
                this.runtime_state.ApplyTrayAscii(new_ascii_mode)
                status_text := new_ascii_mode
                    ? this.runtime_state.ascii_mode_true_label_abbr
                    : this.runtime_state.ascii_mode_false_label_abbr
                if this.config.show_tips {
                    this.ShowStatusTip(status_text, true)
                }
                this.runtime_state.RestoreTrayClickWindow()
            } finally {
                this.runtime_state.EndTrayIconClick()
            }
        }
    }

    UpdateTip(
        schema_name := this.schema_name,
        ascii_mode := this.ascii_mode,
        full_shape := this.full_shape,
        ascii_punct := this.ascii_punct
    ) {
        this.schema_name := schema_name ? schema_name : this.schema_name
        this.ascii_mode := !!ascii_mode
        this.full_shape := !!full_shape
        this.ascii_punct := !!ascii_punct
        schema_name := this.schema_name
        local suspended := this.input_suspension.user_suspended
        local runtime_state := this.runtime_state
        local ascii_label := this.ascii_mode
            ? runtime_state.ascii_mode_true_label : runtime_state.ascii_mode_false_label
        local shape_label := this.full_shape
            ? runtime_state.full_shape_true_label : runtime_state.full_shape_false_label
        local punct_label := this.ascii_punct
            ? runtime_state.ascii_punct_true_label : runtime_state.ascii_punct_false_label
        local catalog_revision := RabbitI18n.catalog_revision
        local cache := this.tip_cache
        if !cache || cache.schema_name !== schema_name || cache.suspended != suspended
            || cache.ascii_label !== ascii_label || cache.shape_label !== shape_label
            || cache.punct_label !== punct_label || cache.catalog_revision != catalog_revision {
            this.tip_cache := cache := {
                schema_name: schema_name,
                suspended: suspended,
                ascii_label: ascii_label,
                shape_label: shape_label,
                punct_label: punct_label,
                catalog_revision: catalog_revision,
                text: this.FormatTip(schema_name, ascii_label, shape_label, punct_label, suspended)
            }
        }
        if cache.text !== A_IconTip {
            A_IconTip := cache.text
            return true
        }
        return false
    }

    FormatTip(schema_name, ascii_label, shape_label, punct_label, suspended) {
        local tip := RabbitI18n.Text("frontend.icon_tip", Map(
            "suspended", suspended ? RabbitI18n.Text("frontend.suspended") : "",
            "schema", schema_name,
            "ascii", ascii_label,
            "shape", shape_label,
            "punct", punct_label
        ))
        ; AutoHotkey stores at most 127 UTF-16 code units in A_IconTip.
        return StrLen(tip) > 127 ? SubStr(tip, 1, 127) : tip
    }

    UpdateSchemaIcon(schema_id) {
        local icon_path
        if !this.config.TryGetSchemaIcon(schema_id, &icon_path) {
            icon_path := ""
        }
        this.current_schema_icon := icon_path
        ; The schema icon file may have been replaced by a deployment.
        this.last_icon_key := ""
        this.UpdateIcon()
    }

    ShowStatusTip(text, show_icon := false) {
        if this.status_tip {
            this.status_tip.Show(text, show_icon ? this.GetStatusIconPath() : "")
        } else {
            ToolTip(text, , , STATUS_TOOLTIP)
            SetTimer(() => ToolTip(, , , STATUS_TOOLTIP), -this.config.show_tips_time)
        }
    }

    GetStatusIconPath() {
        if this.input_suspension.user_suspended {
            return "Lib\rabbit-alt.ico"
        }
        if this.ascii_mode {
            return "Lib\rabbit-ascii.ico"
        }
        return this.current_schema_icon ? this.current_schema_icon : "Lib\rabbit.ico"
    }

    UpdateIcon() {
        local icon_path := this.current_schema_icon
        local icon_num
        local icon_key
        if !icon_path {
            icon_path := "Lib\rabbit.ico"
        }
        if A_IsCompiled {
            icon_num := this.input_suspension.user_suspended ? -206
                : (this.ascii_mode ? 2 : (this.current_schema_icon ? 0 : 1))
            icon_key := icon_num ? Format("compiled:{}", icon_num) : Format("file:{}", this.current_schema_icon)
            if icon_key == this.last_icon_key {
                return
            }
            if icon_num {
                TraySetIcon(A_ScriptFullPath, icon_num, true)
                this.last_icon_key := icon_key
            } else if FileExist(this.current_schema_icon) {
                TraySetIcon(this.current_schema_icon, , true)
                this.last_icon_key := icon_key
            }
        } else {
            icon_path := this.input_suspension.user_suspended
                ? "Lib\rabbit-alt.ico"
                : (this.ascii_mode ? "Lib\rabbit-ascii.ico" : icon_path)
            if FileExist(icon_path) {
                icon_key := "file:" . icon_path
                if icon_key == this.last_icon_key {
                    return
                }
                this.last_icon_key := icon_key
                TraySetIcon(icon_path, , true)
            }
        }
    }

    CheckNewVersion() {
        local http, url, status, response_text, match, down, arch
        if !IsDigit(SubStr(RABBIT_VERSION, 1, 1)) {
            MsgBox(RabbitI18n.Text("frontend.update_unofficial"), RabbitI18n.Text("tray.product"))
            return
        }
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        url := "https://api.github.com/repos/rimeinn/rabbit/releases/latest"
        local version := ""
        try {
            http.Open("GET", url, true)
            http.SetRequestHeader("Accept", "application/vnd.github+json")
            http.SetRequestHeader("X-GitHub-Api-Version", "2022-11-28")
            http.SetRequestHeader("User-Agent", "AutoHotkey")
            http.Send()
            http.WaitForResponse()
            status := http.Status
            if status != 200 {
                MsgBox(RabbitI18n.Text("frontend.update_network"), RabbitI18n.Text("tray.product"))
                return
            }
            response_text := http.ResponseText
            if RegExMatch(response_text, '"name"\s*:\s*"(.*?)"', &match) {
                version := SubStr(match[1], 1, 1) == "v" ? SubStr(match[1], 2) : match[1]
            } else {
                MsgBox(RabbitI18n.Text("frontend.update_parse"), RabbitI18n.Text("tray.product"))
                return
            }
        }
        if version == "" {
            MsgBox(RabbitI18n.Text("frontend.update_missing"), RabbitI18n.Text("tray.product"))
            return
        }
        if VerCompare(version, RABBIT_VERSION) > 0 {
            down := MsgBox(
                RabbitI18n.Text("frontend.update_new", Map("version", version)),
                RabbitI18n.Text("tray.product"),
                "YesNo"
            )
            if down == "Yes" {
                arch := A_Is64BitOS ? "x64" : "x86"
                Run(Format(
                    "https://github.com/rimeinn/rabbit/releases/download/v{1}/rabbit-v{1}-{2}.zip",
                    version,
                    arch
                ))
            }
        } else {
            MsgBox(RabbitI18n.Text("frontend.update_current"), RabbitI18n.Text("tray.product"))
        }
    }
}
