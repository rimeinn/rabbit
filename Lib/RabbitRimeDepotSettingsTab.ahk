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

#Include RabbitConfigToolTip.ahk
#Include RabbitI18n.ahk
#Include RabbitRimeDepotSettings.ahk

; This tab edits a draft. The host coordinates child windows, locks and deployment.
class RabbitRimeDepotSettingsTab {
    __New(owner) {
        this.owner := owner
        this.settings := 0
        this.loading := false
        this.dirty := false
    }

    CreateControls() {
        this.settings_group := this.owner.AddGroupBox(
            "x246 y174 w538 h294 Hidden",
            RabbitI18n.Text("depot.settings")
        )
        this.url_label := this.owner.AddText(
            "x260 y202 w92 h24 Hidden",
            RabbitI18n.Text("depot.rppi_url")
        )
        this.url_edit := this.owner.AddEdit("x358 y198 w412 r1 -Multi Hidden")
        this.proxy_label := this.owner.AddText(
            "x260 y238 w92 h24 Hidden",
            RabbitI18n.Text("depot.proxy")
        )
        this.proxy_edit := this.owner.AddEdit("x358 y234 w412 r1 -Multi Hidden")
        this.use_git := this.owner.AddCheckbox(
            "x260 y270 w250 h24 Hidden",
            RabbitI18n.Text("depot.use_git")
        )
        this.git_path_label := this.owner.AddText(
            "x260 y306 w58 h24 Hidden",
            RabbitI18n.Text("depot.git_path")
        )
        this.git_path_edit := this.owner.AddEdit("x324 y302 w354 r1 -Multi Hidden")
        this.git_path_browse := this.owner.AddButton(
            "x688 y302 w82 h26 +0x2000 Hidden",
            RabbitI18n.Text("depot.browse")
        )
        this.git_path_hint := this.owner.AddText(
            "x260 y336 w510 h22 cGray Hidden",
            RabbitI18n.Text("depot.git_path_hint")
        )
        this.open_button := this.owner.AddButton(
            "x260 y374 w200 h30 +0x2000 Hidden",
            RabbitI18n.Text("depot.open_downloader")
        )
        this.status := this.owner.AddText("x260 y416 w510 h22 cGray Hidden", "")
        this.controls := [
            this.settings_group,
            this.url_label,
            this.url_edit,
            this.proxy_label,
            this.proxy_edit,
            this.use_git,
            this.git_path_label,
            this.git_path_edit,
            this.git_path_browse,
            this.git_path_hint,
            this.open_button,
            this.status,
        ]
        this.url_edit.OnEvent("Change", (*) => this.OnSettingsChanged())
        this.proxy_edit.OnEvent("Change", (*) => this.OnSettingsChanged())
        this.use_git.OnEvent("Click", (*) => this.OnSettingsChanged())
        this.git_path_edit.OnEvent("Change", (*) => this.OnSettingsChanged())
        this.git_path_browse.OnEvent("Click", (*) => this.BrowseGitPath())
        this.open_button.OnEvent("Click", (*) => this.owner.OpenRimeDepot())
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.RPPI_URL_KEY,
            this.url_label, this.url_edit)
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.PROXY_KEY,
            this.proxy_label, this.proxy_edit)
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.USE_GIT_KEY, this.use_git)
        RabbitConfigToolTip.Apply("rabbit", RabbitRimeDepotSettings.GIT_PATH_KEY,
            this.git_path_label, this.git_path_edit, this.git_path_browse)
    }

    RegisterTheme(theme) {
        theme.RegisterMuted(this.git_path_hint, this.status)
    }

    SetVisible(visible) {
        local ctrl
        for ctrl in this.controls {
            ctrl.Visible := visible
        }
        if visible {
            this.UpdateGitPathState()
        }
    }

    EnsureSettings() {
        if this.settings {
            return true
        }
        this.owner.EnsurePageControls(2)
        if !this.owner.workflow || !HasMethod(this.owner.workflow, "CreateRimeDepotSettings") {
            this.owner.SetRimeDepotStatus(RabbitI18n.Text("depot.unavailable"), true)
            return false
        }
        try {
            local values := this.owner.workflow.CreateRimeDepotSettings()
            this.settings := RabbitRimeDepotSettings(values is RabbitRimeDepotSettings ? values.ToMap() : values)
            this.PopulateSettings()
            return true
        } catch as err {
            this.settings := 0
            this.owner.SetRimeDepotStatus(err.Message, true)
            return false
        }
    }

    PopulateSettings() {
        if !this.settings || !HasProp(this, "url_edit") {
            return false
        }
        this.loading := true
        try {
            this.url_edit.Value := this.settings.rppi_url
            this.proxy_edit.Value := this.settings.proxy
            this.use_git.Value := this.settings.use_git ? 1 : 0
            this.git_path_edit.Value := this.settings.git_path
            this.dirty := false
            this.UpdateGitPathState()
            this.UpdateOpenButton()
        } finally {
            this.loading := false
        }
        return true
    }

    GetValues() {
        local values, rppi_url
        if !this.EnsureSettings() {
            throw Error(RabbitI18n.Text("depot.unavailable"))
        }
        rppi_url := Trim(this.url_edit.Value)
        if rppi_url = "" {
            throw ValueError(RabbitI18n.Text("depot.rppi_url_required"))
        }
        if !RegExMatch(rppi_url, "i)^https?://[^\s]+$") {
            throw ValueError(RabbitI18n.Text("depot.rppi_url_invalid"))
        }
        values := RabbitRimeDepotSettings(Map(
            "rppi_url", rppi_url,
            "proxy", Trim(this.proxy_edit.Value),
            "use_git", !!this.use_git.Value,
            "git_path", Trim(this.git_path_edit.Value)
        ))
        return values
    }

    OnSettingsChanged(*) {
        if this.owner.disposed || this.loading {
            return
        }
        this.dirty := this.SettingsDiffer()
        this.owner.SetRimeDepotStatus(RabbitI18n.Text(
            this.dirty ? "depot.settings_dirty" : "depot.settings_saved"
        ))
        this.UpdateGitPathState()
        this.UpdateOpenButton()
        this.owner.UpdateApplyButton()
    }

    SettingsDiffer() {
        if !this.settings {
            return true
        }
        return Trim(this.url_edit.Value) !== this.settings.rppi_url
            || Trim(this.proxy_edit.Value) !== this.settings.proxy
            || !!this.use_git.Value != !!this.settings.use_git
            || Trim(this.git_path_edit.Value) !== this.settings.git_path
    }

    UpdateOpenButton() {
        if !HasProp(this, "open_button") {
            return false
        }
        this.open_button.Text := RabbitI18n.Text(
            this.dirty ? "depot.save_and_open_downloader" : "depot.open_downloader"
        )
        return true
    }

    UpdateGitPathState() {
        local enabled
        if !HasProp(this, "git_path_edit") {
            return false
        }
        enabled := !this.owner.disposed && !this.owner.IsParentOperationBusy() && !this.owner.IsRimeDepotBusy()
            && !!this.use_git.Value
        this.git_path_edit.Enabled := enabled
        this.git_path_browse.Enabled := enabled
        return true
    }

    BrowseGitPath(*) {
        local selected
        if this.owner.disposed || this.owner.IsParentOperationBusy() || this.owner.IsRimeDepotBusy() {
            return false
        }
        try {
            selected := FileSelect(3, A_WinDir, RabbitI18n.Text("depot.select_git"), "Executable (*.exe)")
            if selected {
                this.git_path_edit.Value := selected
                this.OnSettingsChanged()
            }
            return true
        } catch as err {
            this.owner.SetRimeDepotStatus(
                RabbitI18n.Text("depot.browse_error", Map("reason", err.Message)),
                true
            )
            return false
        }
    }

    Save(values) {
        if !this.owner.workflow || !HasMethod(this.owner.workflow, "SaveRimeDepotSettings") {
            return false
        }
        return !!this.owner.workflow.SaveRimeDepotSettings(values.ToMap())
    }

    Snapshot() {
        return this.EnsureSettings() ? RabbitRimeDepotSettings(this.settings.ToMap()) : 0
    }

    AcceptSave(values) {
        this.settings := RabbitRimeDepotSettings(values.ToMap())
        return this.PopulateSettings()
    }
}
