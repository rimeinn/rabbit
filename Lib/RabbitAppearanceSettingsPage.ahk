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

#Include RabbitAppearancePreview.ahk
#Include RabbitAdvancedFontSettingsDialog.ahk
#Include RabbitColorSchemeDialog.ahk
#Include RabbitCommon.ahk
#Include Direct2D\Direct2D.ahk
#Include RabbitFontSpec.ahk
#Include RabbitUIStyleSnapshot.ahk

#Include RabbitI18n.ahk
#Include RabbitColorScheme.ahk
#Include RabbitConfigToolTip.ahk

class RabbitAppearanceSettingsPage {
    preview_error := ""
    detached_scheme_changes := 0

    static HEIGHT := 580
    static CBN_DROPDOWN := 7
    static CB_INITSTORAGE := 0x0161

    __New(owner, workflow, preview_factory) {
        this.owner := owner
        this.workflow := workflow
        this.preview_factory := preview_factory
        this.settings := 0
        this.presets := []
        this.preview := 0
        this.loading := false
        this.dirty := false
        this.style := RabbitUIStyleSnapshot()
        this.light_scheme := ""
        this.dark_scheme := ""
        this.selection_dirty := false
        this.disposed := false
        this.dialog_factory := RabbitColorSchemeDialog
        this.font_dialog_factory := RabbitAdvancedFontSettingsDialog
        this.loaded_font_controls := Map()
        this.CreateControls(owner.initial_dark_mode)
    }

    static CalculateLayout(dark_mode, height := 0) {
        local color_actions_y, color_list_y
        if !height {
            height := RabbitAppearanceSettingsPage.HEIGHT
        }
        ; Anchor the bottom controls to the page edge so the color list absorbs height changes.
        color_list_y := dark_mode ? 240 : 216
        color_actions_y := height - 182
        return {
            tabs_height: height - 210,
            color_list_y: color_list_y,
            color_list_height: Max(1, color_actions_y - 12 - color_list_y),
            color_actions_y: color_actions_y,
            color_details_y: height - 140,
            typesetting_layout_height: height - 440,
            status_y: height - 72
        }
    }

    CreateControls(initial_dark_mode) {
        local appearance_layout := RabbitAppearanceSettingsPage.CalculateLayout(initial_dark_mode)
        local surface_options := initial_dark_mode ? " cF0F0F0 Background2B2B2B" : ""
        this.tabs := this.owner.AddTab3(
            Format("x230 y136 w570 h{} Hidden", appearance_layout.tabs_height)
                . (initial_dark_mode ? " cF0F0F0 Background202020" : ""),
            [RabbitI18n.Text("controls.colors"), RabbitI18n.Text("controls.fonts"), RabbitI18n.Text("controls.layout"),
                RabbitI18n.Text("controls.preedit_group")]
        )
        this.tabs.OnEvent("Change", (*) => this.OnTabChanged())
        this.tabs.UseTab(1)
        this.target_label := this.owner.AddText("x250 y178 w80 h22 Hidden",
            RabbitI18n.Text("controls.appearance_target"))
        this.target := this.owner.AddDropDownList(
            "x334 y174 w200 Choose1 Hidden",
            [RabbitI18n.Text("controls.light"), RabbitI18n.Text("controls.dark")]
        )
        this.target.OnEvent("Change", (*) => this.OnTargetChange())
        this.follow_light := this.owner.AddCheckbox("x552 y174 w228 h24 Hidden",
            RabbitI18n.Text("controls.follow_light"))
        this.follow_light.OnEvent("Click", (*) => this.OnFollowLightChange())
        this.list := this.owner.AddListView(
            Format(
                "x250 y{} w530 h{}{}",
                appearance_layout.color_list_y,
                appearance_layout.color_list_height,
                initial_dark_mode ? " -Hdr" : ""
            )
                . " -Multi NoSort Hidden",
            [RabbitI18n.Text("controls.current"), RabbitI18n.Text("controls.scheme_name"), RabbitI18n.Text("controls.scheme_id"), RabbitI18n.Text("controls.source")]
        )
        this.current_header := this.owner.AddText(
            "x250 y216 w54 h24 +0x200 Hidden" . surface_options,
            " " . RabbitI18n.Text("controls.current")
        )
        this.name_header := this.owner.AddText(
            "x304 y216 w210 h24 +0x200 Hidden" . surface_options,
            " " . RabbitI18n.Text("controls.scheme_name")
        )
        this.id_header := this.owner.AddText(
            "x514 y216 w156 h24 +0x200 Hidden" . surface_options,
            " " . RabbitI18n.Text("controls.scheme_id")
        )
        this.source_header := this.owner.AddText(
            "x670 y216 w90 h24 +0x200 Hidden" . surface_options,
            " " . RabbitI18n.Text("controls.source")
        )
        this.list.OnEvent("ItemSelect", (ctrl, row, selected) =>
            selected ? this.OnSelectionChange() : 0)
        this.list.OnEvent("DoubleClick", (ctrl, row) => this.EditColorScheme(row))
        this.add := this.owner.AddButton(
            Format("x250 y{} w86 h32 Hidden", appearance_layout.color_actions_y),
            RabbitI18n.Text("controls.new")
        )
        this.add.OnEvent("Click", (*) => this.AddColorScheme())
        this.copy := this.owner.AddButton(
            Format("x344 y{} w86 h32 Hidden", appearance_layout.color_actions_y),
            RabbitI18n.Text("controls.copy")
        )
        this.copy.OnEvent("Click", (*) => this.CopyColorScheme())
        this.edit := this.owner.AddButton(
            Format("x438 y{} w86 h32 Hidden", appearance_layout.color_actions_y),
            RabbitI18n.Text("controls.view_edit")
        )
        this.edit.OnEvent("Click", (*) => this.EditColorScheme())
        this.delete := this.owner.AddButton(
            Format("x532 y{} w86 h32 Hidden", appearance_layout.color_actions_y),
            RabbitI18n.Text("controls.delete")
        )
        this.delete.OnEvent("Click", (*) => this.DeleteColorScheme())
        this.use := this.owner.AddButton(
            Format("x626 y{} w86 h32 Hidden", appearance_layout.color_actions_y),
            RabbitI18n.Text("controls.set_current")
        )
        this.use.OnEvent("Click", (*) => this.UseSelectedColorScheme())
        this.details := this.owner.AddText(
            Format("x250 y{} w530 h48 Hidden", appearance_layout.color_details_y),
            ""
        )

        this.typesetting_controls := []
        this.font_controls := []
        this.preedit_controls := []
        this.typesetting_created := false
        this.tabs.UseTab()

        this.color_controls := [
            this.target_label,
            this.target,
            this.follow_light,
            this.list,
            this.add,
            this.copy,
            this.edit,
            this.delete,
            this.use,
            this.details,
        ]
        if initial_dark_mode {
            this.color_controls.InsertAt(
                1,
                this.current_header,
                this.name_header,
                this.id_header,
                this.source_header
            )
        }
        this.status := this.owner.AddText(
            Format("x230 y{} w570 h20 Hidden", appearance_layout.status_y),
            ""
        )
        RabbitConfigToolTip.Apply("rabbit", "style/color_scheme_dark", this.follow_light)
        this.UpdateColorSchemeToolTips()
    }

    RegisterTheme(theme) {
        theme.RegisterSurface(this.current_header, this.name_header,
            this.id_header, this.source_header)
    }

    UpdateColorSchemeToolTips() {
        local color_scheme_id := "<方案 ID>"
        local row := this.list.GetNext(0)
        local style_path := this.target.Value = 2 ? "style/color_scheme_dark" : "style/color_scheme"
        if row {
            color_scheme_id := this.list.GetText(row, 3)
        }
        RabbitConfigToolTip.Apply("rabbit", style_path,
            this.target_label, this.target, this.use)
        RabbitConfigToolTip.Apply("rabbit", "preset_color_schemes/" . color_scheme_id, this.list,
            this.add, this.copy, this.edit, this.delete)
    }

    EnsureTypesettingControls() {
        local controls_elapsed, controls_started_at := A_TickCount
        local loading, populate_elapsed, populate_started_at, theme_elapsed, theme_started_at
        if this.typesetting_created {
            return false
        }
        this.tabs.UseTab(2)
        this.font_label := this.owner.AddText("x260 y196 w72 h22 Hidden",
            RabbitI18n.Text("controls.candidate_font"))
        this.font := this.owner.AddComboBox("x334 y192 w320 r10 Hidden", [])
        this.font.OnEvent("Change", (*) => this.OnControlsChanged())
        this.font.OnCommand(
            RabbitAppearanceSettingsPage.CBN_DROPDOWN,
            (*) => this.LoadFontChoices(this.font)
        )
        this.font_point_label := this.owner.AddText("x664 y196 w42 h22 Hidden",
            RabbitI18n.Text("controls.font_size"))
        this.font_point := this.owner.AddEdit("x708 y192 w58 r1 Number -Multi Hidden")
        this.font_point.OnEvent("Change", (*) => this.OnControlsChanged())
        this.preedit_font_label := this.owner.AddText("x260 y226 w72 h22 Hidden",
            RabbitI18n.Text("controls.preedit_font"))
        this.preedit_font := this.owner.AddComboBox("x334 y222 w432 r10 Hidden", [])
        this.preedit_font.OnEvent("Change", (*) => this.OnControlsChanged())
        this.preedit_font.OnCommand(
            RabbitAppearanceSettingsPage.CBN_DROPDOWN,
            (*) => this.LoadFontChoices(this.preedit_font)
        )
        this.label_font_label := this.owner.AddText("x260 y256 w72 h22 Hidden", RabbitI18n.Text("controls.labels"))
        this.label_font := this.owner.AddComboBox("x334 y252 w320 r10 Hidden", [])
        this.label_font.OnEvent("Change", (*) => this.OnControlsChanged())
        this.label_font.OnCommand(
            RabbitAppearanceSettingsPage.CBN_DROPDOWN,
            (*) => this.LoadFontChoices(this.label_font)
        )
        this.label_font_point_label := this.owner.AddText("x664 y268 w42 h22 Hidden",
            RabbitI18n.Text("controls.font_size"))
        this.label_font_point := this.owner.AddEdit("x708 y252 w58 r1 Number -Multi Hidden")
        this.label_font_point.OnEvent("Change", (*) => this.OnControlsChanged())
        this.comment_font_label := this.owner.AddText("x260 y286 w72 h22 Hidden",
            RabbitI18n.Text("controls.comment_font"))
        this.comment_font := this.owner.AddComboBox("x334 y282 w320 r10 Hidden", [])
        this.comment_font.OnEvent("Change", (*) => this.OnControlsChanged())
        this.comment_font.OnCommand(
            RabbitAppearanceSettingsPage.CBN_DROPDOWN,
            (*) => this.LoadFontChoices(this.comment_font)
        )
        this.comment_font_point_label := this.owner.AddText("x664 y304 w42 h22 Hidden",
            RabbitI18n.Text("controls.font_size"))
        this.comment_font_point := this.owner.AddEdit("x708 y282 w58 r1 Number -Multi Hidden")
        this.comment_font_point.OnEvent("Change", (*) => this.OnControlsChanged())
        this.label_format_label := this.owner.AddText("x260 y316 w72 h22 Hidden",
            RabbitI18n.Text("controls.label_format"))
        this.label_format := this.owner.AddEdit("x334 y312 w288 r1 -Multi Hidden")
        this.label_format.OnEvent("Change", (*) => this.OnControlsChanged())
        this.advanced_font := this.owner.AddButton(
            "x634 y310 w132 h30 Hidden",
            RabbitI18n.Text("controls.advanced_fonts")
        )
        this.advanced_font.OnEvent("Click", (*) => this.OpenAdvancedFontSettings())

        this.tabs.UseTab(3)
        this.layout_type_label := this.owner.AddText("x260 y382 w72 h22 Hidden",
            RabbitI18n.Text("controls.candidate_layout"))
        this.layout_type := this.owner.AddDropDownList(
            "x334 y378 w160 Choose1 Hidden",
            [RabbitI18n.Text("controls.stacked"), RabbitI18n.Text("controls.flow"), RabbitI18n.Text("controls.vertical")]
        )
        this.layout_type.OnEvent("Change", (*) => this.OnControlsChanged())
        this.align_type_label := this.owner.AddText("x510 y382 w72 h22 Hidden",
            RabbitI18n.Text("controls.alignment"))
        this.align_type := this.owner.AddDropDownList(
            "x584 y378 w182 Choose1 Hidden",
            [RabbitI18n.Text("controls.top"), RabbitI18n.Text("controls.center"), RabbitI18n.Text("controls.bottom")]
        )
        this.align_type.OnEvent("Change", (*) => this.OnControlsChanged())
        this.margin_x_label := this.owner.AddText("x260 y410 w112 h22 Hidden",
            RabbitI18n.Text("controls.margin_x"))
        this.margin_x := this.owner.AddEdit("x374 y406 w80 r1 Number -Multi Hidden")
        this.margin_x.OnEvent("Change", (*) => this.OnControlsChanged())
        this.margin_y_label := this.owner.AddText("x478 y410 w112 h22 Hidden",
            RabbitI18n.Text("controls.margin_y"))
        this.margin_y := this.owner.AddEdit("x592 y406 w80 r1 Number -Multi Hidden")
        this.margin_y.OnEvent("Change", (*) => this.OnControlsChanged())
        this.tabs.UseTab(4)
        this.preedit_margin_x_label := this.owner.AddText("x260 y438 w112 h22 Hidden",
            RabbitI18n.Text("controls.preedit_margin_x"))
        this.preedit_margin_x := this.owner.AddEdit("x374 y434 w80 r1 Number -Multi Hidden")
        this.preedit_margin_x.OnEvent("Change", (*) => this.OnControlsChanged())
        this.preedit_margin_y_label := this.owner.AddText("x478 y438 w112 h22 Hidden",
            RabbitI18n.Text("controls.preedit_margin_y"))
        this.preedit_margin_y := this.owner.AddEdit("x592 y434 w80 r1 Number -Multi Hidden")
        this.preedit_margin_y.OnEvent("Change", (*) => this.OnControlsChanged())
        this.tabs.UseTab(3)
        this.candidate_padding_x_label := this.owner.AddText(
            "x260 y466 w112 h22 Hidden",
            RabbitI18n.Text("controls.padding_x")
        )
        this.candidate_padding_x := this.owner.AddEdit("x374 y462 w80 r1 Number -Multi Hidden")
        this.candidate_padding_x.OnEvent("Change", (*) => this.OnControlsChanged())
        this.candidate_padding_y_label := this.owner.AddText(
            "x478 y466 w112 h22 Hidden",
            RabbitI18n.Text("controls.padding_y")
        )
        this.candidate_padding_y := this.owner.AddEdit("x592 y462 w80 r1 Number -Multi Hidden")
        this.candidate_padding_y.OnEvent("Change", (*) => this.OnControlsChanged())
        this.candidate_spacing_label := this.owner.AddText("x260 y494 w72 h22 Hidden",
            RabbitI18n.Text("controls.spacing"))
        this.candidate_spacing := this.owner.AddEdit("x334 y490 w120 r1 Number -Multi Hidden")
        this.candidate_spacing.OnEvent("Change", (*) => this.OnControlsChanged())
        this.border_width_label := this.owner.AddText("x478 y494 w72 h22 Hidden",
            RabbitI18n.Text("controls.border"))
        this.border_width := this.owner.AddEdit("x552 y490 w120 r1 Number -Multi Hidden")
        this.border_width.OnEvent("Change", (*) => this.OnControlsChanged())
        this.corner_radius_label := this.owner.AddText("x260 y522 w72 h22 Hidden",
            RabbitI18n.Text("controls.corner"))
        this.corner_radius := this.owner.AddEdit("x334 y518 w120 r1 Number -Multi Hidden")
        this.corner_radius.OnEvent("Change", (*) => this.OnControlsChanged())
        this.round_corner_label := this.owner.AddText("x478 y522 w112 h22 Hidden",
            RabbitI18n.Text("controls.round_corner"))
        this.round_corner := this.owner.AddEdit("x592 y518 w80 r1 Number -Multi Hidden")
        this.round_corner.OnEvent("Change", (*) => this.OnControlsChanged())
        this.tabs.UseTab(4)
        this.preedit_border_width_label := this.owner.AddText("x260 y550 w92 h22 Hidden",
            RabbitI18n.Text("controls.preedit_border_width"))
        this.preedit_border_width := this.owner.AddEdit("x356 y546 w58 r1 Number -Multi Hidden")
        this.preedit_border_width.OnEvent("Change", (*) => this.OnControlsChanged())
        this.preedit_corner_radius_label := this.owner.AddText("x428 y550 w92 h22 Hidden",
            RabbitI18n.Text("controls.preedit_corner_radius"))
        this.preedit_corner_radius := this.owner.AddEdit("x524 y546 w58 r1 Number -Multi Hidden")
        this.preedit_corner_radius.OnEvent("Change", (*) => this.OnControlsChanged())
        this.preedit_round_corner_label := this.owner.AddText("x596 y550 w92 h22 Hidden",
            RabbitI18n.Text("controls.preedit_round_corner"))
        this.preedit_round_corner := this.owner.AddEdit("x692 y546 w58 r1 Number -Multi Hidden")
        this.preedit_round_corner.OnEvent("Change", (*) => this.OnControlsChanged())
        this.tabs.UseTab(3)
        this.min_width_label := this.owner.AddText("x260 y578 w112 h22 Hidden",
            RabbitI18n.Text("controls.min_width"))
        this.min_width := this.owner.AddEdit("x374 y574 w80 r1 Number -Multi Hidden")
        this.min_width.OnEvent("Change", (*) => this.OnControlsChanged())
        this.min_height_label := this.owner.AddText("x478 y578 w112 h22 Hidden",
            RabbitI18n.Text("controls.min_height"))
        this.min_height := this.owner.AddEdit("x592 y574 w80 r1 Number -Multi Hidden")
        this.min_height.OnEvent("Change", (*) => this.OnControlsChanged())
        this.flow_rows_label := this.owner.AddText("x260 y606 w72 h22 Hidden",
            RabbitI18n.Text("controls.flow_rows"))
        this.flow_rows := this.owner.AddEdit("x334 y602 w120 r1 Number -Multi Hidden")
        this.flow_rows.OnEvent("Change", (*) => this.OnControlsChanged())
        this.vertical_direction := this.owner.AddCheckbox(
            "x478 y604 w288 h24 Hidden",
            RabbitI18n.Text("controls.vertical_ltr")
        )
        this.vertical_direction.OnEvent("Click", (*) => this.OnControlsChanged())
        this.tabs.UseTab(4)
        this.preedit_type_label := this.owner.AddText("x260 y634 w112 h22 Hidden",
            RabbitI18n.Text("controls.preedit_type"))
        this.preedit_type := this.owner.AddDropDownList(
            "x374 y630 w180 Choose1 Hidden",
            [RabbitI18n.Text("controls.preedit_composition"), RabbitI18n.Text("controls.preedit_preview")]
        )
        this.preedit_type.OnEvent("Change", (*) => this.OnControlsChanged())
        this.floating_preedit := this.owner.AddCheckbox(
            "x260 y634 w190 h24 Hidden",
            RabbitI18n.Text("controls.floating_preedit")
        )
        this.floating_preedit.OnEvent("Click", (*) => this.OnControlsChanged())
        this.floating_opacity_label := this.owner.AddText("x478 y636 w72 h22 Hidden",
            RabbitI18n.Text("controls.opacity"))
        this.floating_opacity := this.owner.AddEdit("x552 y632 w60 r1 Number -Multi Hidden")
        this.floating_opacity.OnEvent("Change", (*) => this.OnControlsChanged())
        this.floating_height_label := this.owner.AddText("x628 y636 w72 h22 Hidden",
            RabbitI18n.Text("controls.floating_height"))
        this.floating_height := this.owner.AddEdit("x702 y632 w64 r1 Number -Multi Hidden")
        this.floating_height.OnEvent("Change", (*) => this.OnControlsChanged())
        this.tabs.UseTab(3)
        this.shadow_radius_label := this.owner.AddText("x260 y662 w72 h22 Hidden",
            RabbitI18n.Text("controls.shadow_radius"))
        this.shadow_radius := this.owner.AddEdit("x334 y658 w80 r1 -Multi Hidden")
        this.shadow_radius.OnEvent("Change", (*) => this.OnControlsChanged())
        this.shadow_offset_x_label := this.owner.AddText("x424 y662 w72 h22 Hidden",
            RabbitI18n.Text("controls.shadow_x"))
        this.shadow_offset_x := this.owner.AddEdit("x498 y658 w80 r1 -Multi Hidden")
        this.shadow_offset_x.OnEvent("Change", (*) => this.OnControlsChanged())
        this.shadow_offset_y_label := this.owner.AddText("x588 y662 w72 h22 Hidden",
            RabbitI18n.Text("controls.shadow_y"))
        this.shadow_offset_y := this.owner.AddEdit("x662 y658 w80 r1 -Multi Hidden")
        this.shadow_offset_y.OnEvent("Change", (*) => this.OnControlsChanged())
        this.tabs.UseTab()
        this.typesetting_controls := [
            this.font_label,
            this.font,
            this.font_point_label,
            this.font_point,
            this.preedit_font_label,
            this.preedit_font,
            this.label_font_label,
            this.label_font,
            this.label_font_point_label,
            this.label_font_point,
            this.comment_font_label,
            this.comment_font,
            this.comment_font_point_label,
            this.comment_font_point,
            this.label_format_label,
            this.label_format,
            this.advanced_font,
            this.layout_type_label,
            this.layout_type,
            this.align_type_label,
            this.align_type,
            this.margin_x_label,
            this.margin_x,
            this.margin_y_label,
            this.margin_y,
            this.preedit_margin_x_label,
            this.preedit_margin_x,
            this.preedit_margin_y_label,
            this.preedit_margin_y,
            this.candidate_padding_x_label,
            this.candidate_padding_x,
            this.candidate_padding_y_label,
            this.candidate_padding_y,
            this.candidate_spacing_label,
            this.candidate_spacing,
            this.shadow_radius_label,
            this.shadow_radius,
            this.shadow_offset_x_label,
            this.shadow_offset_x,
            this.shadow_offset_y_label,
            this.shadow_offset_y,
            this.border_width_label,
            this.border_width,
            this.corner_radius_label,
            this.corner_radius,
            this.round_corner_label,
            this.round_corner,
            this.preedit_border_width_label,
            this.preedit_border_width,
            this.preedit_corner_radius_label,
            this.preedit_corner_radius,
            this.preedit_round_corner_label,
            this.preedit_round_corner,
            this.min_width_label,
            this.min_width,
            this.min_height_label,
            this.min_height,
            this.flow_rows_label,
            this.flow_rows,
            this.vertical_direction,
            this.preedit_type_label,
            this.preedit_type,
            this.floating_preedit,
            this.floating_opacity_label,
            this.floating_opacity,
            this.floating_height_label,
            this.floating_height,
        ]
        this.ApplyTypesettingConfigToolTips()
        this.LayoutPreeditControls()
        controls_elapsed := A_TickCount - controls_started_at
        this.typesetting_created := true
        populate_started_at := A_TickCount
        if this.settings {
            loading := this.loading
            this.loading := true
            try {
                this.PopulateStyle(this.style)
            } finally {
                this.loading := loading
            }
            this.UpdateConditionalControls()
        }
        populate_elapsed := A_TickCount - populate_started_at
        theme_started_at := A_TickCount
        if HasProp(this.owner, "window_theme") && this.owner.window_theme {
            this.owner.window_theme.Apply()
        }
        theme_elapsed := A_TickCount - theme_started_at
        RabbitDebug(
            Format(
                "typesetting controls initialized: total_ms={} create_ms={} populate_ms={} theme_ms={}",
                A_TickCount - controls_started_at,
                controls_elapsed,
                populate_elapsed,
                theme_elapsed
            ),
            Format("RabbitAppearanceSettingsPage.ahk:{}", A_LineNumber),
            1
        )
        return true
    }

    ApplyTypesettingConfigToolTips() {
        local controls, label_name, name, path
        for name, path in Map(
            "font", "style/font_face",
            "font_point", "style/font_point",
            "preedit_font", "style/preedit_font_face",
            "label_font", "style/label_font_face",
            "label_font_point", "style/label_font_point",
            "comment_font", "style/comment_font_face",
            "comment_font_point", "style/comment_font_point",
            "label_format", "style/label_format",
            "layout_type", "style/layout/type",
            "align_type", "style/layout/align_type",
            "margin_x", "style/layout/margin_x",
            "margin_y", "style/layout/margin_y",
            "preedit_margin_x", "style/layout/preedit_margin_x",
            "preedit_margin_y", "style/layout/preedit_margin_y",
            "candidate_padding_x", "style/layout/candidate_padding_x",
            "candidate_padding_y", "style/layout/candidate_padding_y",
            "candidate_spacing", "style/layout/candidate_spacing",
            "border_width", "style/layout/border_width",
            "corner_radius", "style/layout/corner_radius",
            "round_corner", "style/layout/round_corner",
            "preedit_border_width", "style/layout/preedit_border_width",
            "preedit_corner_radius", "style/layout/preedit_corner_radius",
            "preedit_round_corner", "style/layout/preedit_round_corner",
            "min_width", "style/layout/min_width",
            "min_height", "style/layout/min_height",
            "flow_rows", "style/layout/flow_rows",
            "vertical_direction", "style/vertical_text_left_to_right",
            "preedit_type", "style/preedit_type",
            "floating_preedit", "style/floating_preedit",
            "floating_opacity", "style/floating_preedit_opacity",
            "floating_height", "style/floating_preedit_min_height",
            "shadow_radius", "style/layout/shadow_radius",
            "shadow_offset_x", "style/layout/shadow_offset_x",
            "shadow_offset_y", "style/layout/shadow_offset_y"
        ) {
            controls := [this.%name%]
            label_name := name . "_label"
            if HasProp(this, label_name) {
                controls.InsertAt(1, this.%label_name%)
            }
            RabbitConfigToolTip.Apply("rabbit", path, controls*)
        }
    }

    LayoutPreeditControls() {
        local name, pair, row, col, label, edit, width, measured, label_width := 112
        local ctrl, y, preedit_handles := Map(), common_controls := []
        for ctrl in this.typesetting_controls {
            if ctrl.Type = "Edit" {
                ctrl.Move(, , , 24)
            }
        }
        local common_rows := [
            ["margin_x", "margin_y"],
            ["candidate_padding_x", "candidate_padding_y"],
            ["candidate_spacing", "border_width"],
            ["corner_radius", "round_corner"],
            ["min_width", "min_height"]
        ]
        for name, y in Map("preedit_font", 232, "label_font", 268, "comment_font", 304, "label_format", 340) {
            this.%name . "_label"%.Move(, y)
            this.%name%.Move(, y - 4)
        }
        this.label_font_point.Move(, 264)
        this.comment_font_point.Move(, 300)
        this.advanced_font.Move(, 334)
        this.LayoutFontControls()
        this.layout_type_label.Move(, 196)
        this.layout_type.Move(, 192)
        this.align_type_label.Move(, 196)
        this.align_type.Move(, 192)
        for row, pair in common_rows {
            for col, name in pair {
                label := this.%name . "_label"%
                edit := this.%name%
                label.Move(, 232 + (row - 1) * 32)
                edit.Move(, 228 + (row - 1) * 32)
            }
        }
        for pair in common_rows {
            for name in pair {
                label := this.%name . "_label"%
                measured := this.owner.AddText("Hidden", label.Text)
                measured.GetPos(, , &width)
                label_width := Max(label_width, width + 8)
            }
        }
        for row, pair in common_rows {
            for col, name in pair {
                this.%name . "_label"%.Move(260 + (col - 1) * 254, , label_width)
                this.%name%.Move(260 + (col - 1) * 254 + label_width, ,
                    Max(48, 244 - label_width))
            }
        }
        label_width := 112
        this.flow_rows_label.Move(, 392)
        this.flow_rows.Move(, 388)
        this.vertical_direction.Move(, 390)
        for name in ["shadow_radius", "shadow_offset_x", "shadow_offset_y"] {
            this.%name . "_label"%.Move(, 428)
            this.%name%.Move(, 424)
        }
        this.preedit_controls := [
            this.preedit_type_label,
            this.preedit_type,
            this.floating_preedit,
        ]
        measured := this.owner.AddText("Hidden", this.preedit_type_label.Text)
        measured.GetPos(, , &width)
        label_width := Max(112, width + 8)
        this.preedit_type_label.Move(260, 196, label_width)
        this.preedit_type.Move(260 + label_width, 192, Min(220, 506 - label_width))
        this.floating_preedit.Move(260, 226, 506)
        label_width := 112
        local pairs := [
            ["floating_opacity", "floating_height"],
            ["preedit_margin_x", "preedit_margin_y"],
            ["preedit_border_width", "preedit_corner_radius"],
            ["preedit_round_corner"]
        ]
        for pair in pairs {
            for name in pair {
                label := this.%name . "_label"%
                measured := this.owner.AddText("Hidden", label.Text)
                measured.GetPos(, , &width)
                label_width := Max(label_width, width + 8)
            }
        }
        for row, pair in pairs {
            for col, name in pair {
                label := this.%name . "_label"%
                edit := this.%name%
                label.Move(260 + (col - 1) * 254, 260 + (row - 1) * 28, label_width, 22)
                edit.Move(260 + (col - 1) * 254 + label_width, 256 + (row - 1) * 28,
                    Max(48, 244 - label_width))
                this.preedit_controls.Push(label, edit)
            }
        }
        this.tabs.UseTab(4)
        this.preedit_hint := this.owner.AddText("x260 y380 w510 h32 Hidden",
            RabbitI18n.Text("controls.preedit_hint"))
        this.tabs.UseTab()
        this.preedit_controls.Push(this.preedit_hint)
        for ctrl in this.preedit_controls {
            preedit_handles[ctrl.Hwnd] := true
        }
        for ctrl in this.typesetting_controls {
            if !preedit_handles.Has(ctrl.Hwnd) {
                common_controls.Push(ctrl)
            }
        }
        ; Font controls precede the first layout label in creation order.
        local collecting_fonts := true
        this.typesetting_controls := []
        for ctrl in common_controls {
            if ctrl = this.layout_type_label {
                collecting_fonts := false
            }
            if collecting_fonts {
                this.font_controls.Push(ctrl)
            } else {
                this.typesetting_controls.Push(ctrl)
            }
        }
    }

    LayoutFontControls() {
        local name, label, measured, width, label_width := 72, size_width, button_width, input_x
        ; Measure localized text with the dialog font rather than assuming Chinese label lengths.
        for name in ["font", "preedit_font", "label_font", "comment_font", "label_format"] {
            label := this.%name . "_label"%
            measured := this.owner.AddText("Hidden", label.Text)
            measured.GetPos(, , &width)
            label_width := Max(label_width, width + 8)
        }
        input_x := 260 + label_width
        measured := this.owner.AddText("Hidden", this.font_point_label.Text)
        measured.GetPos(, , &width)
        size_width := Max(42, width + 8)
        for name in ["font_point", "label_font_point", "comment_font_point"] {
            this.%name . "_label"%.Move(708 - size_width, , size_width)
        }
        for name in ["font", "preedit_font", "label_font", "comment_font", "label_format"] {
            this.%name . "_label"%.Move(260, , label_width)
            this.%name%.Move(input_x, ,
                (name = "preedit_font" ? 766 : 698 - size_width) - input_x)
        }
        measured := this.owner.AddText("Hidden", this.advanced_font.Text)
        measured.GetPos(, , &width)
        button_width := Max(180, width + 32)
        this.advanced_font.Move(766 - button_width, , button_width)
        this.label_format.Move(input_x, , 754 - button_width - input_x)
    }

    SetVisible(visible) {
        this.tabs.Visible := visible
        this.SetTabControlsVisible(visible)
        this.status.Visible := visible
        if !visible && this.preview && HasMethod(this.preview, "Hide") {
            this.preview.Hide()
        }
    }

    SetTabControlsVisible(visible) {
        local color_visible := visible && this.tabs.Value = 1
        local typesetting_visible := visible && this.tabs.Value = 3
        for ctrl in this.font_controls {
            ctrl.Visible := visible && this.tabs.Value = 2
        }
        for ctrl in this.color_controls {
            ctrl.Visible := color_visible
        }
        for ctrl in this.typesetting_controls {
            ctrl.Visible := typesetting_visible
        }
        for ctrl in this.preedit_controls {
            ctrl.Visible := visible && this.tabs.Value = 4
        }
        this.follow_light.Visible := color_visible && this.target.Value = 2
        this.UpdateConditionalControls()
    }

    SelectedTab() {
        return this.tabs.Value
    }

    SelectTab(index) {
        this.tabs.Choose(index)
        this.OnTabChanged()
    }

    OnTabChanged() {
        if this.tabs.Value >= 2 {
            this.EnsureTypesettingControls()
        }
        this.SetTabControlsVisible(this.tabs.Visible)
    }

    EnsureSettings() {
        if this.settings {
            return true
        }
        if !this.workflow || !HasMethod(this.workflow, "CreateUIStyleSettings") {
            this.status.Value := RabbitI18n.Text("appearance.appearance_unavailable")
            return false
        }
        try {
            this.settings := this.workflow.CreateUIStyleSettings()
            if this.dirty {
                this.RestoreDraft()
            } else {
                this.PopulateSettings()
            }
            try {
                this.CreatePreview()
            } catch as err {
                this.preview_error := RabbitI18n.Text("messages.preview_error", Map("reason", err.Message))
                this.status.Value := this.preview_error
            }
            return true
        } catch as err {
            this.DetachModel()
            this.status.Value := err.Message
            return false
        }
    }

    CreatePreview() {
        local factory
        if this.preview {
            return
        }
        factory := this.preview_factory
        this.preview := factory(this.owner)
        if this.preview is RabbitAppearancePreview {
            this.preview.error_status := this.status
        }
    }

    ReadActiveSchemes() {
        this.light_scheme := this.settings.GetActiveColorScheme()
        this.dark_scheme := HasMethod(this.settings, "GetActiveColorSchemeDark")
            ? this.settings.GetActiveColorSchemeDark()
            : ""
    }

    PopulateSettings() {
        local style
        this.loading := true
        try {
            this.ReadActiveSchemes()
            style := HasMethod(this.settings, "GetCurrentStyle")
                ? this.settings.GetCurrentStyle()
                : RabbitUIStyleSnapshot()
            this.style := style
            this.presets := this.settings.GetPresetColorSchemes()
            this.PopulateColorList()
            if this.typesetting_created {
                this.PopulateStyle(style)
            }
            this.dirty := false
            this.selection_dirty := false
            this.status.Value := this.presets.Length
                ? ""
                : RabbitI18n.Text("appearance.no_colors")
        } finally {
            this.loading := false
        }
        if this.typesetting_created {
            this.UpdateConditionalControls()
        }
    }

    PopulateColorList(selected_id := "") {
        local active_index := 0
        local selected_index := 0
        local active_id := this.target.Value = 2
            ? this.dark_scheme
            : this.light_scheme
        if !selected_id {
            selected_id := active_id
        }
        for i, info in this.presets {
            if info.color_scheme_id = active_id {
                active_index := i
            }
            if info.color_scheme_id = selected_id {
                selected_index := i
            }
        }
        this.list.Delete()
        for i, info in this.presets {
            this.list.Add(
                "",
                i = active_index ? "●" : "",
                info.name,
                info.color_scheme_id,
                this.IsCustomScheme(info) ? RabbitI18n.Text("controls.custom") : RabbitI18n.Text("appearance.builtin")
            )
        }
        this.list.ModifyCol(1, 54)
        this.list.ModifyCol(2, 210)
        this.list.ModifyCol(3, 156)
        this.list.ModifyCol(4, 90)
        if !selected_index && this.presets.Length {
            selected_index := active_index ? active_index : 1
        }
        if selected_index {
            this.list.Modify(selected_index, "Select Focus Vis")
            this.ShowDetails(selected_index)
        } else if this.target.Value = 2 && !this.dark_scheme {
            this.details.Value := RabbitI18n.Text("appearance.following_light")
        }
        this.follow_light.Value := this.target.Value = 2 && !this.dark_scheme
        this.UpdateColorButtons()
    }

    PopulateStyle(style) {
        local font_controls_elapsed, font_controls_started_at := A_TickCount
        local other_controls_started_at
        this.SetFontValue(this.font, style.font_face)
        this.SetFontValue(this.preedit_font, style.preedit_font_face)
        this.SetFontValue(this.label_font, style.label_font_face)
        this.SetFontValue(this.comment_font, style.comment_font_face)
        font_controls_elapsed := A_TickCount - font_controls_started_at
        other_controls_started_at := A_TickCount
        this.font_point.Value := style.font_point
        this.label_font_point.Value := style.label_font_point
        this.comment_font_point.Value := style.comment_font_point
        this.label_format.Value := style.label_format
        this.preedit_type.Choose(style.preedit_type = "preview" ? 2 : 1)
        this.layout_type.Choose(
            style.layout_type = "flow" ? 2 : style.layout_type = "vertical_text" ? 3 : 1)
        this.align_type.Choose(
            style.align_type = "center" ? 2 : style.align_type = "bottom" ? 3 : 1)
        this.margin_x.Value := style.margin_x
        this.margin_y.Value := style.margin_y
        this.preedit_margin_x.Value := style.preedit_margin_x_explicit ? style.preedit_margin_x : ""
        this.preedit_margin_y.Value := style.preedit_margin_y_explicit ? style.preedit_margin_y : ""
        this.candidate_padding_x.Value := style.candidate_padding_x
        this.candidate_padding_y.Value := style.candidate_padding_y
        this.candidate_spacing.Value := style.candidate_spacing
        this.shadow_radius.Value := style.shadow_radius
        this.shadow_offset_x.Value := style.shadow_offset_x
        this.shadow_offset_y.Value := style.shadow_offset_y
        this.border_width.Value := style.border_width
        this.corner_radius.Value := style.corner_radius
        this.round_corner.Value := style.round_corner
        this.preedit_border_width.Value := style.preedit_border_width_explicit
            ? style.preedit_border_width
            : ""
        this.preedit_corner_radius.Value := style.preedit_corner_radius_explicit
            ? style.preedit_corner_radius
            : ""
        this.preedit_round_corner.Value := style.preedit_round_corner_explicit
            ? style.preedit_round_corner
            : ""
        this.min_width.Value := style.min_width
        this.min_height.Value := style.min_height
        this.flow_rows.Value := style.flow_rows
        this.vertical_direction.Value := style.vertical_text_left_to_right
        this.floating_preedit.Value := style.floating_preedit
        this.floating_opacity.Value := Round(style.floating_preedit_opacity * 100)
        this.floating_height.Value := style.floating_preedit_min_height
        RabbitDebug(
            Format(
                "typesetting style populated: total_ms={} font_controls_ms={} other_controls_ms={}",
                A_TickCount - font_controls_started_at,
                font_controls_elapsed,
                A_TickCount - other_controls_started_at
            ),
            Format("RabbitAppearanceSettingsPage.ahk:{}", A_LineNumber),
            1
        )
    }

    SetFontValue(ctrl, value) {
        if !this.loaded_font_controls.Has(ctrl.Hwnd) {
            ctrl.Text := value
            return
        }
        this.PopulateFontChoices(ctrl, value)
    }

    LoadFontChoices(ctrl) {
        if this.loaded_font_controls.Has(ctrl.Hwnd) {
            return false
        }
        this.PopulateFontChoices(ctrl, ctrl.Text)
        return true
    }

    PopulateFontChoices(ctrl, value) {
        local add_elapsed, add_started_at, catalog_elapsed, catalog_started_at
        local fonts, item, loading := this.loading
        local prepare_elapsed, prepare_started_at, reserve_bytes := 0
        local reserve_elapsed, reserve_result, reserve_started_at, selected := 0
        local total_started_at := A_TickCount
        catalog_started_at := A_TickCount
        fonts := RabbitAppearanceSettingsPage.GetInstalledFontFaces()
        catalog_elapsed := A_TickCount - catalog_started_at
        prepare_started_at := A_TickCount
        for index, font_face in fonts {
            if font_face = value {
                selected := index
                break
            }
        }
        if !selected {
            fonts.InsertAt(1, value)
            selected := 1
        }
        for item in fonts {
            reserve_bytes += (StrLen(item) + 1) * 2
        }
        prepare_elapsed := A_TickCount - prepare_started_at
        this.loading := true
        try {
            ctrl.Delete()
            reserve_started_at := A_TickCount
            ; Reserve the UTF-16 item storage before sending the bulk of CB_ADDSTRING messages.
            reserve_result := SendMessage(
                RabbitAppearanceSettingsPage.CB_INITSTORAGE,
                fonts.Length,
                reserve_bytes,
                ctrl.Hwnd
            )
            reserve_elapsed := A_TickCount - reserve_started_at
            add_started_at := A_TickCount
            ctrl.Add(fonts)
            ctrl.Choose(selected)
            add_elapsed := A_TickCount - add_started_at
            this.loaded_font_controls[ctrl.Hwnd] := true
        } finally {
            this.loading := loading
        }
        RabbitDebug(
            Format(
                "typesetting font combo populated: total_ms={} catalog_ms={} prepare_ms={} "
                    . "reserve_ms={} add_ms={} items={} reserve_bytes={} reserve_result={}",
                A_TickCount - total_started_at,
                catalog_elapsed,
                prepare_elapsed,
                reserve_elapsed,
                add_elapsed,
                fonts.Length,
                reserve_bytes,
                reserve_result
            ),
            Format("RabbitAppearanceSettingsPage.ahk:{}", A_LineNumber),
            1
        )
    }

    OpenAdvancedFontSettings() {
        local dialog, factory, result
        local values := Map(
            "font_face", Trim(this.font.Text),
            "preedit_font_face", Trim(this.preedit_font.Text),
            "label_font_face", Trim(this.label_font.Text),
            "comment_font_face", Trim(this.comment_font.Text)
        )
        factory := this.font_dialog_factory
        try {
            dialog := factory(
                this.owner,
                values,
                RabbitAppearanceSettingsPage.GetInstalledFontFaces(),
                this.owner.window_theme.dark_mode_reader
            )
        } catch as err {
            this.status.Value := err.Message
            return false
        }
        try {
            result := dialog.ShowModal()
        } finally {
            dialog.Dispose()
        }
        if !result {
            return false
        }
        this.loading := true
        try {
            this.SetFontValue(this.font, result["font_face"])
            this.SetFontValue(this.preedit_font, result["preedit_font_face"])
            this.SetFontValue(this.label_font, result["label_font_face"])
            this.SetFontValue(this.comment_font, result["comment_font_face"])
        } finally {
            this.loading := false
        }
        this.OnControlsChanged()
        return true
    }

    static GetInstalledFontFaces() {
        static cached := 0
        local enumerate_elapsed, enumerate_started_at, sort_started_at
        local face, factory := 0
        local names := Map()
        local result := []
        local text := ""
        if cached {
            return cached.Clone()
        }
        enumerate_started_at := A_TickCount
        try {
            factory := Direct2D.IDWriteFactory()
            for face in factory.GetSystemFontFaces() {
                face := Trim(face)
                if face {
                    names[face] := true
                }
            }
        }
        enumerate_elapsed := A_TickCount - enumerate_started_at
        sort_started_at := A_TickCount
        for name in names {
            text .= name . "`n"
        }
        text := Sort(text, "D`n")
        for name in StrSplit(RTrim(text, "`n"), "`n") {
            if name {
                result.Push(name)
            }
        }
        if !result.Length {
            result.Push("Microsoft YaHei UI")
        }
        RabbitDebug(
            Format(
                "typesetting font catalog initialized: total_ms={} enumerate_ms={} sort_ms={} families={}",
                A_TickCount - enumerate_started_at,
                enumerate_elapsed,
                A_TickCount - sort_started_at,
                result.Length
            ),
            Format("RabbitAppearanceSettingsPage.ahk:{}", A_LineNumber),
            1
        )
        cached := result
        return cached.Clone()
    }

    OnTargetChange() {
        if this.loading {
            return
        }
        this.loading := true
        try {
            this.PopulateColorList()
        } finally {
            this.loading := false
        }
        this.SetTabControlsVisible(this.tabs.Visible)
        this.UpdateColorSchemeToolTips()
        this.RenderPreview()
    }

    OnSelectionChange() {
        this.UpdateColorSchemeToolTips()
        local index := this.SelectedSchemeIndex()
        if this.loading || index < 1 || index > this.presets.Length {
            return
        }
        this.ShowDetails(index)
        this.UpdateColorButtons()
        this.RenderPreview()
    }

    ShowDetails(index) {
        if index < 1 || index > this.presets.Length {
            return
        }
        local info := this.presets[index]
        this.details.Value := RabbitI18n.Text("messages.color_id", Map("id", info.color_scheme_id))
            . (info.author ? RabbitI18n.Text("messages.color_author", Map("author", info.author)) : "")
            . (this.IsCustomScheme(info) ? "" : RabbitI18n.Text("messages.color_readonly"))
    }

    SelectedSchemeIndex() {
        local row := this.list.GetNext(0)
        return row >= 1 && row <= this.presets.Length ? row : 0
    }

    SelectedScheme() {
        local index := this.SelectedSchemeIndex()
        return index ? this.presets[index] : 0
    }

    IsCustomScheme(color_scheme) {
        return HasMethod(color_scheme, "IsCustom") && color_scheme.IsCustom()
    }

    IsManageableCustomScheme(color_scheme) {
        if !this.IsCustomScheme(color_scheme) {
            return false
        }
        try {
            RabbitColorScheme.ValidateId(color_scheme.color_scheme_id)
            return true
        } catch {
            return false
        }
    }

    UpdateColorButtons() {
        local color_scheme := this.SelectedScheme()
        this.copy.Enabled := !!color_scheme
        this.edit.Enabled := !!color_scheme
        this.delete.Enabled := color_scheme && this.IsManageableCustomScheme(color_scheme)
        this.use.Enabled := color_scheme
            && !(
                this.target.Value = 1 && color_scheme.color_scheme_id = this.light_scheme
                || this.target.Value = 2 && color_scheme.color_scheme_id = this.dark_scheme
            )
    }

    UseSelectedColorScheme() {
        local color_scheme := this.SelectedScheme()
        if !color_scheme {
            return false
        }
        if this.target.Value = 2 {
            this.dark_scheme := color_scheme.color_scheme_id
            this.follow_light.Value := false
        } else {
            this.light_scheme := color_scheme.color_scheme_id
        }
        this.selection_dirty := true
        this.PopulateColorList(color_scheme.color_scheme_id)
        this.MarkDirty()
        this.RenderPreview()
        return true
    }

    OnFollowLightChange() {
        if this.loading || this.target.Value != 2 {
            return
        }
        if this.follow_light.Value {
            this.dark_scheme := ""
            this.selection_dirty := true
            this.PopulateColorList()
            this.MarkDirty()
            this.RenderPreview()
        } else if !this.UseSelectedColorScheme() {
            this.follow_light.Value := true
        }
    }

    AddColorScheme() {
        local color_scheme_id := this.SuggestColorSchemeId("custom")
        local style_values := this.GetPreviewStyleValues()
        local base_style := style_values ? this.style.With(style_values) : this.style
        local draft := RabbitColorScheme.CreateDefault(color_scheme_id, RabbitI18n.Text("appearance.new_color"), "", base_style)
        return this.ShowColorSchemeDialog(draft, "new")
    }

    CopyColorScheme() {
        local source := this.SelectedScheme()
        if !source {
            return false
        }
        local color_scheme_id := this.SuggestColorSchemeId(source.color_scheme_id . "_copy")
        local draft := source.CopyAs(color_scheme_id, RabbitI18n.Text("messages.color_copy", Map("name", source.name)), source.author)
        return this.ShowColorSchemeDialog(draft, "copy")
    }

    EditColorScheme(row := 0) {
        local color_scheme, index
        if row {
            this.list.Modify(row, "Select Focus Vis")
        }
        index := this.SelectedSchemeIndex()
        if !index {
            return false
        }
        color_scheme := this.presets[index]
        return this.ShowColorSchemeDialog(
            color_scheme,
            this.IsManageableCustomScheme(color_scheme) ? "edit" : "view",
            index
        )
    }

    DeleteColorScheme() {
        local color_scheme := this.SelectedScheme()
        local index := this.SelectedSchemeIndex()
        if !color_scheme || !this.IsManageableCustomScheme(color_scheme) {
            return false
        }
        if color_scheme.color_scheme_id = this.light_scheme || color_scheme.color_scheme_id = this.dark_scheme {
            this.status.Value := RabbitI18n.Text("appearance.color_in_use")
            return false
        }
        if this.owner.ShowMessage(
            RabbitI18n.Text("messages.color_delete", Map("name", color_scheme.name)),
            RabbitI18n.Text("about.message_title"),
            "YesNo Icon!"
        ) != "Yes" {
            return false
        }
        this.settings.DeleteColorScheme(color_scheme.color_scheme_id)
        this.presets.RemoveAt(index)
        this.PopulateColorList()
        this.MarkDirty()
        this.RenderPreview()
        return true
    }

    ShowColorSchemeDialog(color_scheme, mode, replace_index := 0) {
        local dialog, factory, preview_style_overrides, result
        factory := this.dialog_factory
        preview_style_overrides := this.GetPreviewStyleValues()
        dialog := factory(
            this.owner,
            color_scheme,
            mode,
            this.preview,
            this.owner.GetAppearancePreviewLabels(),
            preview_style_overrides,
            mode = "new" || mode = "copy" ? this.IsColorSchemeIdAvailable.Bind(this) : 0,
            this.owner.window_theme.dark_mode_reader
        )
        try {
            result := dialog.ShowModal()
        } finally {
            dialog.Dispose()
        }
        if !result {
            this.RenderPreview()
            return false
        }
        if replace_index {
            this.presets[replace_index] := result
        } else {
            this.presets.Push(result)
        }
        this.settings.UpsertColorScheme(result)
        this.PopulateColorList(result.color_scheme_id)
        this.MarkDirty()
        this.RenderPreview()
        return true
    }

    IsColorSchemeIdAvailable(color_scheme_id) {
        for color_scheme in this.presets {
            if StrLower(color_scheme.color_scheme_id) = StrLower(color_scheme_id) {
                return false
            }
        }
        return true
    }

    SuggestColorSchemeId(prefix) {
        local candidate := StrLower(RegExReplace(prefix, "[^a-z0-9_-]", "_"))
        local index := 2
        if !candidate || !RegExMatch(candidate, "^[a-z0-9]") {
            candidate := "custom"
        }
        local result := candidate
        while !this.IsColorSchemeIdAvailable(result) {
            result := candidate . "_" . index
            index += 1
        }
        return result
    }

    OnControlsChanged() {
        if this.loading {
            return
        }
        this.UpdateConditionalControls()
        try {
            local values := this.GetValues()
            if this.settings && HasMethod(this.settings, "SetStyleValues") {
                this.settings.SetStyleValues(values)
            }
            this.status.Value := ""
            this.MarkDirty()
            this.RenderPreview(values)
        } catch as err {
            this.status.Value := err.Message
        }
    }

    UpdateConditionalControls() {
        if !this.typesetting_created {
            return
        }
        local flow := this.layout_type.Value = 2
        local vertical := this.layout_type.Value = 3
        local stacked := !flow && !vertical
        local floating := !!this.floating_preedit.Value
        this.align_type.Enabled := !vertical
        this.flow_rows.Enabled := flow
        this.vertical_direction.Enabled := vertical
        this.min_width_label.Enabled := stacked
        this.min_width.Enabled := stacked
        this.min_height_label.Enabled := vertical
        this.min_height.Enabled := vertical
        local name
        for name in ["floating_opacity", "floating_height", "preedit_margin_x", "preedit_margin_y",
            "preedit_border_width", "preedit_corner_radius", "preedit_round_corner"] {
            this.%name%.Enabled := floating
            this.%name . "_label"%.Enabled := floating
        }
        this.preedit_hint.Enabled := floating
    }

    MarkDirty() {
        this.dirty := true
        this.owner.footer_status.Value := RabbitI18n.Text("appearance.appearance_dirty")
        this.owner.UpdateApplyButton()
    }

    GetValues() {
        if !this.typesetting_created {
            return this.style
        }
        local font_face := Trim(this.font.Text)
        local preedit_font_face := Trim(this.preedit_font.Text)
        local label_font_face := Trim(this.label_font.Text)
        local comment_font_face := Trim(this.comment_font.Text)
        local label_format := this.label_format.Value
        if !font_face || !preedit_font_face || !label_font_face || !comment_font_face {
            throw Error(RabbitI18n.Text("appearance.font_required"))
        }
        this.ValidateFontSetting(font_face, RabbitI18n.Text("appearance.font_text"))
        this.ValidateFontSetting(preedit_font_face, RabbitI18n.Text("appearance.font_preedit"))
        this.ValidateFontSetting(label_font_face, RabbitI18n.Text("appearance.font_label"))
        this.ValidateFontSetting(comment_font_face, RabbitI18n.Text("appearance.font_comment"))
        if !label_format {
            throw Error(RabbitI18n.Text("appearance.label_format_required"))
        }
        try {
            Format(label_format, "1")
        } catch {
            throw Error(RabbitI18n.Text("appearance.label_format_invalid"))
        }
        return Map(
            "font_face", font_face,
            "preedit_font_face", preedit_font_face,
            "label_font_face", label_font_face,
            "comment_font_face", comment_font_face,
            "font_point", this.ReadNumber(this.font_point, RabbitI18n.Text("appearance.text_size"), 6, 72),
            "label_font_point", this.ReadNumber(
                this.label_font_point, RabbitI18n.Text("appearance.label_size"), 6, 72),
            "comment_font_point", this.ReadNumber(
                this.comment_font_point, RabbitI18n.Text("appearance.comment_size"), 6, 72),
            "label_format", label_format,
            "preedit_type", ["composition", "preview"][this.preedit_type.Value],
            "layout_type", ["stacked", "flow", "vertical_text"][this.layout_type.Value],
            "align_type", ["top", "center", "bottom"][this.align_type.Value],
            "margin_x", this.ReadNumber(this.margin_x, RabbitI18n.Text("appearance.margin_x"), 0, 500),
            "margin_y", this.ReadNumber(this.margin_y, RabbitI18n.Text("appearance.margin_y"), 0, 500),
            "preedit_margin_x", this.ReadOptionalNumber(
                this.preedit_margin_x, RabbitI18n.Text("appearance.preedit_margin_x"), 0, 500),
            "preedit_margin_y", this.ReadOptionalNumber(
                this.preedit_margin_y, RabbitI18n.Text("appearance.preedit_margin_y"), 0, 500),
            "candidate_padding_x", this.ReadNumber(
                this.candidate_padding_x, RabbitI18n.Text("appearance.padding_x"), 0, 500),
            "candidate_padding_y", this.ReadNumber(
                this.candidate_padding_y, RabbitI18n.Text("appearance.padding_y"), 0, 500),
            "candidate_spacing", this.ReadNumber(this.candidate_spacing, RabbitI18n.Text("appearance.spacing"), 0, 500),
            "shadow_radius", this.ReadNumber(this.shadow_radius, RabbitI18n.Text("appearance.shadow_radius"), 0, RabbitUIStyleSnapshot.MAX_SHADOW_RADIUS),
            "shadow_offset_x", this.ReadNumber(this.shadow_offset_x, RabbitI18n.Text("appearance.shadow_x"), -RabbitUIStyleSnapshot.MAX_SHADOW_OFFSET, RabbitUIStyleSnapshot.MAX_SHADOW_OFFSET),
            "shadow_offset_y", this.ReadNumber(this.shadow_offset_y, RabbitI18n.Text("appearance.shadow_y"), -RabbitUIStyleSnapshot.MAX_SHADOW_OFFSET, RabbitUIStyleSnapshot.MAX_SHADOW_OFFSET),
            "border_width", this.ReadNumber(this.border_width, RabbitI18n.Text("appearance.border"), 0, 500),
            "corner_radius", this.ReadNumber(this.corner_radius, RabbitI18n.Text("appearance.corner"), 0, 500),
            "round_corner", this.ReadNumber(this.round_corner, RabbitI18n.Text("appearance.round_corner"), 0, 500),
            "preedit_border_width", this.ReadOptionalNumber(
                this.preedit_border_width,
                RabbitI18n.Text("appearance.preedit_border_width"),
                0,
                500
            ),
            "preedit_corner_radius", this.ReadOptionalNumber(
                this.preedit_corner_radius,
                RabbitI18n.Text("appearance.preedit_corner_radius"),
                0,
                500
            ),
            "preedit_round_corner", this.ReadOptionalNumber(
                this.preedit_round_corner,
                RabbitI18n.Text("appearance.preedit_round_corner"),
                0,
                500
            ),
            "min_width", this.ReadNumber(this.min_width, RabbitI18n.Text("appearance.min_width"), 0, 2000),
            "min_height", this.ReadNumber(this.min_height, RabbitI18n.Text("appearance.min_height"), 0, 2000),
            "flow_rows", this.ReadNumber(this.flow_rows, RabbitI18n.Text("appearance.pages"), 1, 9),
            "vertical_text_left_to_right", !!this.vertical_direction.Value,
            "floating_preedit", !!this.floating_preedit.Value,
            "floating_preedit_opacity", this.ReadNumber(
                this.floating_opacity, RabbitI18n.Text("appearance.opacity"), 0, 100) / 100,
            "floating_preedit_min_height", this.ReadNumber(
                this.floating_height, RabbitI18n.Text("appearance.floating_height"), 0, 500)
        )
    }

    ValidateFontSetting(value, label) {
        try {
            RabbitFontSpec.Parse(value)
        } catch as err {
            throw Error(RabbitI18n.Text("messages.font_invalid", Map("label", label, "reason", err.Message)))
        }
    }

    ReadNumber(ctrl, name, minimum, maximum) {
        local text := Trim(ctrl.Value)
        if text = "" || !IsNumber(text) {
            throw Error(RabbitI18n.Text("messages.number_required", Map("name", name)))
        }
        local value := Number(text)
        if value != Integer(value) {
            throw Error(RabbitI18n.Text("messages.integer_required", Map("name", name)))
        }
        if value < minimum || value > maximum {
            throw Error(RabbitI18n.Text("messages.number_range", Map("name", name, "minimum", minimum, "maximum", maximum)))
        }
        return Integer(value)
    }

    ReadOptionalNumber(ctrl, name, minimum, maximum) {
        return Trim(ctrl.Value) = "" ? "" : this.ReadNumber(ctrl, name, minimum, maximum)
    }

    FindPreset(color_scheme_id) {
        for index, info in this.presets {
            if info.color_scheme_id = color_scheme_id {
                return index
            }
        }
        return 0
    }

    GetPreviewStyleValues(values := 0) {
        if !values && this.typesetting_created {
            try values := this.GetValues()
        }
        return values
    }

    RenderPreview(values := 0) {
        local index, info, selected_id, style
        if !this.preview || !this.presets.Length {
            return false
        }
        try {
            index := this.SelectedSchemeIndex()
            if !index {
                selected_id := this.target.Value = 2 && this.dark_scheme
                    ? this.dark_scheme
                    : this.light_scheme
                index := this.FindPreset(selected_id)
                if !index {
                    index := 1
                }
            }
            info := this.presets[index]
            ; Preset snapshots already contain the shared typography and layout values. Before the
            ; typesetting controls exist, GetValues() returns the full startup snapshot, whose colors
            ; must not override the scheme selected for preview.
            values := this.GetPreviewStyleValues(values)
            style := info.BuildPreviewStyle(values)
            this.preview.Render(style, this.owner.GetAppearancePreviewLabels())
            if this.preview_error && this.status.Value == this.preview_error {
                this.status.Value := ""
                this.preview_error := ""
            }
            return true
        } catch as err {
            this.preview_error := RabbitI18n.Text("messages.preview_error", Map("reason", err.Message))
            this.status.Value := this.preview_error
            return false
        }
    }

    Save(values) {
        if !this.settings && !this.EnsureSettings() {
            return false
        }
        if HasMethod(this.settings, "SetStyleValues") {
            this.settings.SetStyleValues(values)
        }
        if this.selection_dirty {
            if HasMethod(this.settings, "StageColorSchemeSelection") {
                this.settings.StageColorSchemeSelection(this.light_scheme, this.dark_scheme)
            } else {
                this.settings.SelectColorScheme(this.light_scheme)
                if this.dark_scheme && HasMethod(this.settings, "SelectDarkColorScheme") {
                    this.settings.SelectDarkColorScheme(this.dark_scheme)
                } else if !this.dark_scheme && HasMethod(this.settings, "FollowLightColorScheme") {
                    this.settings.FollowLightColorScheme()
                }
            }
        }
        return this.settings.Save()
    }

    AcceptSave() {
        this.dirty := false
        this.selection_dirty := false
        this.status.Value := RabbitI18n.Text("controls.appearance_saved")
    }

    DetachModel() {
        local settings := this.settings
        this.settings := 0
        if settings {
            ; The visible list cannot distinguish edits, additions and pending deletions.
            if !this.disposed && this.dirty && HasMethod(settings, "ExportColorSchemeChanges") {
                this.detached_scheme_changes := settings.ExportColorSchemeChanges()
            }
            settings.Dispose()
        }
    }

    Resume(workflow, preserve_draft) {
        this.workflow := workflow
        if preserve_draft {
            this.EnsureSettings()
        }
    }

    RestoreDraft() {
        local selected
        if this.detached_scheme_changes {
            this.settings.RestoreColorSchemeChanges(this.detached_scheme_changes)
            this.detached_scheme_changes := 0
        }
        if !this.selection_dirty {
            ; Save needs the new model's active scheme even for a typography-only draft.
            selected := this.SelectedScheme()
            this.ReadActiveSchemes()
            this.PopulateColorList(selected ? selected.color_scheme_id : "")
        }
    }

    Dispose() {
        if this.disposed {
            return
        }
        this.disposed := true
        try {
            if this.preview {
                this.preview.Dispose()
                this.preview := 0
            }
        } finally {
            this.DetachModel()
        }
        this.owner := 0
    }
}
