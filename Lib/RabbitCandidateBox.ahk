/*
 * Copyright (c) 2023 - 2027 Xuesong Peng <pengxuesong.cn@gmail.com>
 * Copyright (c) 2005 Tim <zerxmega@foxmail.com>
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
#Include RabbitUIStyleSnapshot.ahk
#Include RabbitCandidatePresentation.ahk
#Include RabbitFloatingPreedit.ahk
#Include RabbitLayeredWindow.ahk
#Include RabbitDirect2D.ahk
#Include RabbitShadowSurface.ahk
#Include RabbitShadowRenderer.ahk

class CandidateBox {
    shadow_surface := 0
    render_shadow_shapes := []
    render_style := 0
    gui := 0
    input_frame := 0
    input_frame_epoch := 0
    static LABEL_METRICS_LIMIT := 32
    static FLOW_ANIMATION_DURATION := 160
    static FLOW_ANIMATION_INTERVAL := 15
    ; Track WIC render target recreations to detect size oscillation.
    static render_target_recreate_count := 0

    __New(style, d2d_constructor := RabbitDirect2D) {
        this.gui := 0
        this.d2d := 0
        this.d2d_constructor := d2d_constructor
        this.layered_window := 0
        this.render_width := 0
        this.render_height := 0
        this.built := false
        this.visible := false
        this.disposed := false
        this.flow_expanded := false
        this.flow_animation_pending := false
        this.flow_animation_active := false
        this.flow_animation_anchor_bottom := false
        this.flow_animation_start_height := 0
        this.flow_animation_target_height := 0
        this.flow_animation_started_at := 0
        this.flow_animation_uses_previous_frame := false
        this.flow_animation_collapse_to_zero := false
        this.flow_animation_finish_pending := false
        this.floating_preedit := 0
        this.floating_preedit_active := false
        this.floating_preedit_failed := false
        this.floating_preedit_error := ""
        this.flow_animation_anchor_y := 0
        this.display_height := 0
        this.display_x := 0
        this.display_y := 0
        this.display_render_y := 0
        this.display_anchor_bottom := false
        this.target_x := 0
        this.target_y := 0
        this.target_anchor_bottom := false
        this.rendering := false
        this.render_pending := false
        this.flow_animation_callback := this.RenderFlowAnimationFrame.Bind(this)
        this.flow_animation_finish_callback := this.FinishFlowAnimation.Bind(this)
        this.render_pending_callback := this.RenderPendingFrame.Bind(this)

        try {
            ; +E0x8080088: WS_EX_NOACTIVATE | WS_EX_LAYERED | WS_EX_TOOLWINDOW | WS_EX_TOPMOST
            this.gui := Gui("-Caption -DPIScale +E0x8080088")
            this.d2d := this.CreateRenderTarget(1, 1)
            this.layered_window := RabbitLayeredWindow(this.gui.Hwnd)
            this.dpiScale := this.d2d.GetDesktopDpiScale()
            this.UpdateStyle(style)
        } catch as err {
            this.Dispose()
            throw err
        }
    }

    __Delete() {
        this.Dispose()
    }

    Dispose() {
        if this.disposed {
            return
        }
        this.Hide()
        this.disposed := true
        ; EndRender can have queued a one-shot redraw even after render_pending was cleared.
        SetTimer(this.render_pending_callback, 0)
        this.render_pending_callback := 0
        this.flow_animation_callback := 0
        this.flow_animation_finish_callback := 0
        if this.floating_preedit {
            this.floating_preedit.Dispose()
            this.floating_preedit := 0
        }
        if this.shadow_surface {
            this.shadow_surface.Dispose()
            this.shadow_surface := 0
        }
        this.layered_window := 0
        this.d2d := 0
        if this.gui {
            this.gui.Destroy()
            this.gui := 0
        }
        this.built := false
    }

    UpdateStyle(style) {
        this.AssertNotDisposed()
        this.InvalidateInputFrame()
        if !HasProp(this, "style") || RabbitShadowRenderer.StyleKey(this.style) != RabbitShadowRenderer.StyleKey(style) {
            if this.d2d && HasProp(this.d2d, "shadow_renderer") {
                this.d2d.shadow_renderer := 0
            }
            if this.shadow_surface {
                this.shadow_surface.Dispose()
                this.shadow_surface := 0
            }
        }
        this.style := style
        this.borderWidth := style.border_width
        this.borderColor := style.border_color
        this.boxCornerR := style.corner_radius
        this.hlCornerR := style.round_corner
        this.marginX := style.margin_x
        this.marginY := style.margin_y
        this.candidatePaddingX := style.candidate_padding_x
        this.candidatePaddingY := style.candidate_padding_y
        this.candidateSpacing := style.candidate_spacing
        this.layoutType := style.layout_type = "flow"
            ? "flow"
            : style.layout_type = "vertical_text" ? "vertical_text" : "stacked"
        this.verticalTextLeftToRight := style.vertical_text_left_to_right
        this.alignType := style.align_type

        this.mainFont := this.CreateFontObj(style.font_face, style.font_point)
        this.preeditFont := this.CreateFontObj(style.preedit_font_face, style.font_point)
        this.labFont := this.CreateFontObj(style.label_font_face, style.label_font_point)
        this.labFont.metrics := Map()
        this.commentFont := this.CreateFontObj(style.comment_font_face, style.comment_font_point)

        ; Preedit style
        this.textColor := style.text_color
        this.backgroundColor := style.back_color
        this.hlTxtColor := style.hilited_text_color
        this.hlBgColor := style.hilited_back_color
        ; Candidate style
        this.hlCandTxtColor := style.hilited_candidate_text_color
        this.hlCandBgColor := style.hilited_candidate_back_color
        this.candTxtColor := style.candidate_text_color
        this.candBgColor := style.candidate_back_color

        ; Some color schemes do not define these colors.
        this.labelColor := style.label_color
        this.hlLabelColor := style.hilited_label_color
        this.commentTxtColor := style.comment_text_color
        this.hlCommentTxtColor := style.hilited_comment_text_color
        if this.floating_preedit {
            this.floating_preedit.UpdateStyle(style)
            if !style.floating_preedit {
                this.floating_preedit.Hide()
                this.floating_preedit_active := false
            }
        }
    }

    SetFlowAnimationAnchor(anchor_bottom) {
        this.flow_animation_anchor_bottom := !!anchor_bottom
    }

    GetPopupAnchorBottom(caret_bottom) {
        if this.floating_preedit_active {
            return this.floating_preedit.y + this.floating_preedit.box_height
        }
        return caret_bottom
    }

    CreateFontObj(name, size) {
        local em_to_pt := 96.0 / 72.0
        local px := size * em_to_pt * this.dpiScale
        return { name: name, size: px }
    }

    Build(context, &win_w, &win_h) {
        local presentation := RabbitCandidatePresentation(
            context, this.style.label_format, this.style.preedit_type)
        this.BuildPresentation(presentation, &win_w, &win_h)
    }

    BuildPresentation(presentation, &win_w, &win_h, max_width := 0) {
        this.input_frame := 0
        this.floating_preedit_active := false
        if this.floating_preedit {
            this.floating_preedit.Hide()
        }
        this.BuildPresentationLayout(presentation, &win_w, &win_h, max_width, true)
    }

    BuildFloatingPresentation(presentation, caret_x, caret_y, caret_w, caret_h, &win_w, &win_h, max_width := 0) {
        this.AssertNotDisposed()
        this.input_frame := 0
        this.floating_preedit_active := false
        if !this.style.floating_preedit || this.floating_preedit_failed {
            if this.floating_preedit {
                this.floating_preedit.Hide()
            }
            this.BuildPresentationLayout(presentation, &win_w, &win_h, max_width, true)
            return
        }
        if caret_h <= 0 {
            if this.floating_preedit {
                this.floating_preedit.Hide()
            }
            this.BuildPresentationLayout(presentation, &win_w, &win_h, max_width, true)
            return
        }
        if !RabbitFloatingPreedit.HasText(presentation.preedit) {
            if this.floating_preedit {
                this.floating_preedit.Hide()
            }
            this.BuildPresentationLayout(presentation, &win_w, &win_h, max_width, false)
            return
        }
        try {
            if !this.floating_preedit {
                this.floating_preedit := RabbitFloatingPreedit(this.style, this.d2d_constructor)
            }
            this.floating_preedit.Build(presentation.preedit, caret_x, caret_y, caret_w, caret_h)
        } catch as err {
            this.floating_preedit_failed := true
            this.floating_preedit_error := err.Message
            if this.floating_preedit {
                this.floating_preedit.Hide()
            }
            this.BuildPresentationLayout(presentation, &win_w, &win_h, max_width, true)
            return
        }
        this.floating_preedit_active := true
        this.BuildPresentationLayout(presentation, &win_w, &win_h, max_width, false)
    }

    BuildInputPresentation(presentation, &win_w, &win_h, max_width, caret) {
        this.AssertNotDisposed()
        local frame := this.input_frame
        local epoch := this.input_frame_epoch
        local screen_width := A_ScreenWidth, screen_height := A_ScreenHeight
        if !this.style.floating_preedit || !caret || caret.caret_h <= 0 {
            caret := 0
        }
        if frame && this.CanReuseInputFrame() && frame.max_width = max_width
            && frame.screen_width = screen_width && frame.screen_height = screen_height
            && this.SameInputCaret(frame.caret, caret) {
            local same_layout, same_content := presentation.HasSameContent(frame.presentation, &same_layout)
            if same_layout && this.input_frame == frame {
                if !same_content {
                    this.SetCandidateHighlights(presentation.candidates)
                    frame.presentation := presentation
                    frame.presented := false
                }
                ; Placement may choose a new anchor after building the layout.
                this.flow_animation_anchor_bottom := false
                win_w := this.boxWidth
                win_h := this.boxHeight
                return
            }
        }
        if caret {
            this.BuildFloatingPresentation(presentation, caret.caret_x, caret.caret_y, caret.caret_w, caret.caret_h,
                &win_w, &win_h, max_width)
        } else {
            this.BuildPresentation(presentation, &win_w, &win_h, max_width)
        }
        ; The input controller supplies fresh, owned presentation and placement data.
        if epoch = this.input_frame_epoch {
            this.input_frame := { epoch: epoch, presentation: presentation, max_width: max_width, caret: caret,
                screen_width: screen_width, screen_height: screen_height, presented: false }
        }
    }

    SameInputCaret(previous, current) {
        if !previous || !current {
            return !previous && !current
        }
        return previous.caret_x = current.caret_x && previous.caret_y = current.caret_y
            && previous.caret_w = current.caret_w && previous.caret_h = current.caret_h
    }

    CanReuseInputFrame() {
        local frame := this.input_frame
        if !frame || !frame.presented || this.rendering || this.render_pending
            || this.flow_animation_pending || this.flow_animation_active || this.flow_animation_finish_pending {
            return false
        }
        local shadow := this.shadow_surface
        local floating := this.floating_preedit_active ? this.floating_preedit : 0
        local floating_shadow := floating ? floating.shadow_surface : 0
        return (!shadow || !shadow.update_failed)
            && (!floating || (floating.visible && (!floating_shadow || !floating_shadow.update_failed)))
            && (this.visible || (floating && !this.num_candidates))
            && this.input_frame == frame && frame.epoch = this.input_frame_epoch
    }

    InvalidateInputFrame() {
        ; Window messages can change the style while an input layout is being built.
        this.input_frame_epoch++
        this.input_frame := 0
    }

    SetCandidateHighlights(candidates) {
        local candidate, highlights := []
        for candidate in candidates {
            highlights.Push(candidate.highlighted)
        }
        this.candidateHighlights := highlights
    }

    BuildPresentationLayout(presentation, &win_w, &win_h, max_width, include_preedit) {
        local expanded
        this.AssertNotDisposed()
        this.num_candidates := presentation.candidates.Length
        this.SetCandidateHighlights(presentation.candidates)
        this.flow_animation_anchor_bottom := false
        if this.layoutType = "flow" && HasProp(presentation, "flow_page_size") {
            expanded := presentation.candidates.Length > presentation.flow_page_size
            this.flow_animation_pending := this.visible
                && (this.flow_animation_active || expanded != this.flow_expanded)
            this.flow_expanded := expanded
            this.BuildFlow(presentation, &win_w, &win_h, max_width, include_preedit)
            return
        }
        this.flow_animation_pending := false
        this.flow_expanded := false
        if this.layoutType = "vertical_text" {
            this.BuildVerticalText(presentation, &win_w, &win_h, include_preedit)
            return
        }
        this.BuildStacked(presentation, &win_w, &win_h, include_preedit)
    }

    BeginCandidateLayout() {
        local previous := HasProp(this, "candidatesLayout") ? this.candidatesLayout : 0
        local layout := { labels: [], cands: [], comments: [], rows: [],
            epoch: this.input_frame_epoch, screen_width: A_ScreenWidth, screen_height: A_ScreenHeight }
        this.candidatesLayout := layout
        return previous && previous.epoch = layout.epoch
            && previous.screen_width = layout.screen_width && previous.screen_height = layout.screen_height
            ? previous : 0
    }

    MeasureCandidateRuns(previous, index, candidate, &text_box, &comment_box) {
        text_box := Measure(candidate.text, this.mainFont, previous ? previous.cands : 0)
        comment_box := Measure(candidate.comment, this.commentFont, previous ? previous.comments : 0)

        Measure(text, font, runs) {
            ; Compare the actual rendered run. A truncated flow row must never
            ; supply the width of the original, unabridged candidate.
            if runs && runs.Has(index) && runs[index].text == text {
                return runs[index]
            }
            return this.layoutType = "vertical_text"
                ? this.GetVerticalTextMetrics(text, font)
                : this.GetTextMetrics(text, font)
        }
    }

    BuildStacked(presentation, &win_w, &win_h, include_preedit := true) { ; build text layout
        local base_x := this.borderWidth + this.marginX
        local base_y := this.borderWidth + this.marginY
        local content_width, candidate_width := 0, total_height
        local label_box, candidate_box, comment_box, row_rect, row, text_height

        ; Build preedit layout
        this.preeditLayout := include_preedit
            ? this.BuildPreeditLayout(presentation, base_x, base_y)
            : this.CreateEmptyPreeditLayout(base_x, base_y)
        content_width := this.preeditLayout.width
        total_height := this.preeditLayout.height

        ; Build candidates layout
        base_y += this.preeditLayout.height
        local previous := this.BeginCandidateLayout()

        Loop this.num_candidates {
            local candidate := presentation.candidates[A_Index]
            label_box := this.GetLabelTextMetrics(candidate.label)
            this.MeasureCandidateRuns(previous, A_Index, candidate, &candidate_box, &comment_box)
            text_height := Max(label_box.h, candidate_box.h, comment_box.h)
            row_rect := {
                x: base_x, y: base_y,
                w: label_box.w + candidate_box.w + comment_box.w + this.candidatePaddingX * 2,
                h: text_height + this.candidatePaddingY * 2
            }
            this.candidatesLayout.labels.Push({
                x: base_x + this.candidatePaddingX,
                y: this.AlignCandidateText(
                    base_y + this.candidatePaddingY,
                    text_height,
                    label_box.h
                ),
                w: label_box.w,
                h: label_box.h,
                text: candidate.label
            })
            this.candidatesLayout.cands.Push({
                x: base_x + this.candidatePaddingX + label_box.w,
                y: this.AlignCandidateText(
                    base_y + this.candidatePaddingY,
                    text_height,
                    candidate_box.h
                ),
                w: candidate_box.w,
                h: candidate_box.h,
                text: candidate.text
            })
            this.candidatesLayout.comments.Push({
                x: base_x + this.candidatePaddingX + label_box.w + candidate_box.w,
                y: this.AlignCandidateText(
                    base_y + this.candidatePaddingY,
                    text_height,
                    comment_box.h
                ),
                w: comment_box.w,
                h: comment_box.h,
                text: candidate.comment
            })
            this.candidatesLayout.rows.Push(row_rect)
            candidate_width := Max(candidate_width, row_rect.w)
            base_y += row_rect.h
            total_height += row_rect.h
            if A_Index < this.num_candidates {
                base_y += this.candidateSpacing
                total_height += this.candidateSpacing
            }
        }
        content_width := Max(content_width, candidate_width)
        this.boxWidth := Ceil(content_width) + this.borderWidth * 2 + this.marginX * 2
        if this.boxWidth < this.style.min_width {
            this.boxWidth := this.style.min_width
        }
        content_width := this.boxWidth - this.borderWidth * 2 - this.marginX * 2
        for row in this.candidatesLayout.rows {
            row.w := content_width
        }
        this.boxHeight := Ceil(total_height) + this.borderWidth * 2 + this.marginY * 2
        win_w := this.boxWidth
        win_h := this.boxHeight
        this.built := true

        ; get better spacing to align comments
        Loop this.num_candidates {
            local comment := this.candidatesLayout.comments[A_Index]
            if comment.w > 0 {
                comment.x := base_x + content_width - this.candidatePaddingX - comment.w
            }
        }
    }

    BuildPreeditLayout(presentation, base_x, base_y) {
        local groups := RabbitGetPreeditGroups(presentation.preedit)
        local group, segment
        local x := base_x
        local height := 0
        local selected_x := 0
        local selected_width := 0
        local selected_height := 0
        local layout := {
            segments: [],
            selectedBox: 0,
            left: base_x,
            top: base_y,
            width: 0,
            height: 0
        }

        for group in groups {
            for segment in group.segments {
                local metrics := this.GetTextMetrics(segment.text, this.preeditFont)
                layout.segments.Push({
                    x: x,
                    y: base_y,
                    w: metrics.w,
                    h: metrics.h,
                    text: segment.text,
                    highlighted: group.highlighted,
                    cursor: segment.cursor
                })
                if group.highlighted {
                    if !selected_width {
                        selected_x := x
                    }
                    selected_width += metrics.w
                    selected_height := Max(selected_height, metrics.h)
                }
                height := Max(height, metrics.h)
                x += metrics.w
            }
        }

        if selected_width {
            layout.selectedBox := {
                x: selected_x,
                y: base_y,
                w: selected_width,
                h: selected_height
            }
        }
        layout.width := x - base_x
        layout.height := height
        return layout
    }

    CreateEmptyPreeditLayout(base_x, base_y) {
        return {
            segments: [],
            selectedBox: 0,
            left: base_x,
            top: base_y,
            width: 0,
            height: 0
        }
    }

    BuildVerticalText(presentation, &win_w, &win_h, include_preedit := true) {
        local base_x := this.borderWidth + this.marginX
        local base_y := this.borderWidth + this.marginY
        local preedit_layout := include_preedit
            ? this.BuildVerticalPreeditLayout(presentation, base_x, base_y)
            : this.CreateEmptyPreeditLayout(base_x, base_y)
        local cards := []
        local candidates_width := 0
        local content_height := preedit_layout.height
        local content_width, content_bottom, x, y, card, label, candidate, candidate_box, comment

        this.AssertNotDisposed()
        this.preeditLayout := preedit_layout
        local previous := this.BeginCandidateLayout()

        Loop this.num_candidates {
            candidate := presentation.candidates[A_Index]
            label := this.GetLabelTextMetrics(candidate.label)
            this.MeasureCandidateRuns(previous, A_Index, candidate, &candidate_box, &comment)
            card := {
                label: label,
                candidate: candidate_box,
                comment: comment,
                width: Max(label.w, candidate_box.w, comment.w) + this.candidatePaddingX * 2,
                height: label.h + candidate_box.h + comment.h + this.candidatePaddingY * 2
            }
            cards.Push(card)
            candidates_width += card.width
            if A_Index > 1 {
                candidates_width += this.candidateSpacing
            }
            content_height := Max(content_height, card.height)
        }

        content_width := candidates_width
        if preedit_layout.width {
            content_width += preedit_layout.width
        }
        this.boxWidth := Ceil(content_width) + this.borderWidth * 2 + this.marginX * 2
        this.boxHeight := Max(
            this.style.min_height,
            Ceil(content_height) + this.borderWidth * 2 + this.marginY * 2
        )
        content_bottom := this.boxHeight - this.borderWidth - this.marginY
        x := this.verticalTextLeftToRight ? base_x : base_x + content_width
        if preedit_layout.width && !this.verticalTextLeftToRight {
            x -= preedit_layout.width
            this.OffsetLayoutX(preedit_layout, x - preedit_layout.left)
        } else if preedit_layout.width {
            x += preedit_layout.width
        }

        Loop this.num_candidates {
            candidate := presentation.candidates[A_Index]
            card := cards[A_Index]
            if !this.verticalTextLeftToRight {
                x -= card.width
            }
            y := base_y + this.candidatePaddingY
            this.candidatesLayout.labels.Push({
                x: x + (card.width - card.label.w) / 2,
                y: y,
                w: card.label.w,
                h: card.label.h,
                text: candidate.label
            })
            y += card.label.h
            this.candidatesLayout.cands.Push({
                x: x + (card.width - card.candidate.w) / 2,
                y: y,
                w: card.candidate.w,
                h: card.candidate.h,
                text: candidate.text
            })
            this.candidatesLayout.comments.Push({
                x: x + (card.width - card.comment.w) / 2,
                y: content_bottom - this.candidatePaddingY - card.comment.h,
                w: card.comment.w,
                h: card.comment.h,
                text: candidate.comment
            })
            this.candidatesLayout.rows.Push({ x: x, y: base_y, w: card.width, h: content_bottom - base_y })
            x += this.verticalTextLeftToRight ? card.width + this.candidateSpacing : -this.candidateSpacing
        }

        win_w := this.boxWidth
        win_h := this.boxHeight
        this.built := true
    }

    BuildVerticalPreeditLayout(presentation, base_x, base_y) {
        local groups := RabbitGetPreeditGroups(presentation.preedit)
        local group, segment
        local y := base_y
        local width := 0
        local selected_y := 0
        local selected_height := 0
        local layout := {
            segments: [],
            selectedBox: 0,
            left: base_x,
            top: base_y,
            width: 0,
            height: 0
        }

        for group in groups {
            for segment in group.segments {
                local metrics := this.GetVerticalTextMetrics(segment.text, this.preeditFont)
                layout.segments.Push({
                    x: base_x,
                    y: y,
                    w: metrics.w,
                    h: metrics.h,
                    text: segment.text,
                    highlighted: group.highlighted,
                    cursor: segment.cursor
                })
                if group.highlighted {
                    if !selected_height {
                        selected_y := y
                    }
                    selected_height += metrics.h
                    width := Max(width, metrics.w)
                }
                width := Max(width, metrics.w)
                y += metrics.h
            }
        }

        if selected_height {
            layout.selectedBox := { x: base_x, y: selected_y, w: width, h: selected_height }
        }
        layout.width := width
        layout.height := y - base_y
        return layout
    }

    OffsetLayoutX(layout, offset) {
        local segment
        if !offset {
            return
        }
        for segment in layout.segments {
            segment.x += offset
        }
        if layout.selectedBox {
            layout.selectedBox.x += offset
        }
        layout.left += offset
    }

    OffsetCandidateLayoutX(offset) {
        local layout_name, layout, row
        for layout_name in ["labels", "cands", "comments", "rows"] {
            layout := this.candidatesLayout.%layout_name%
            for row in layout {
                row.x += offset
            }
        }
    }

    BuildFlow(presentation, &win_w, &win_h, max_width, include_preedit := true) {
        local base_x := this.borderWidth + this.marginX
        local base_y := this.borderWidth + this.marginY
        local preedit_layout := include_preedit
            ? this.BuildPreeditLayout(presentation, base_x, base_y)
            : this.CreateEmptyPreeditLayout(base_x, base_y)
        local preedit_width := preedit_layout.width
        local preedit_height := preedit_layout.height
        local page_size := presentation.flow_page_size
        local max_row_width := preedit_width
        local available_width := max_width
            ? Max(1, max_width - this.borderWidth * 2 - this.marginX * 2)
            : 0
        local card_max_width := available_width
            ? Max(1, (available_width - (page_size - 1) * this.candidateSpacing) / page_size)
            : 0
        local column_count, row_count, column_widths := [], label_widths := [], row_heights := []
        local cards := [], column_x := [], row_y := []
        local content_width := 0

        this.AssertNotDisposed()
        this.preeditLayout := preedit_layout
        local previous := this.BeginCandidateLayout()
        if include_preedit {
            base_y += preedit_height
        }

        Loop page_size {
            label_widths.Push(0)
        }
        Loop this.num_candidates {
            local candidate := presentation.candidates[A_Index]
            local column := Mod(A_Index - 1, page_size) + 1
            local label_box := this.GetLabelTextMetrics(candidate.label)
            cards.Push({label_box: label_box, column: column})
            label_widths[column] := Max(label_widths[column], label_box.w)
        }
        column_count := Min(page_size, this.num_candidates)
        row_count := Ceil(this.num_candidates / page_size)
        Loop column_count {
            column_widths.Push(0)
        }
        Loop row_count {
            row_heights.Push(0)
        }

        Loop this.num_candidates {
            local candidate := presentation.candidates[A_Index]
            local card := cards[A_Index]
            local column := card.column
            local row := Ceil(A_Index / page_size)
            local label_width := label_widths[column]
            local candidate_box, comment_box
            this.MeasureCandidateRuns(previous, A_Index, candidate, &candidate_box, &comment_box)
            local card_width := label_width + candidate_box.w + comment_box.w + this.candidatePaddingX * 2
            if card_max_width && card_width > card_max_width {
                candidate := candidate.Clone()
                this.TruncateFlowCandidate(candidate, label_width, card_max_width, &candidate_box, &comment_box)
                card_width := label_width + candidate_box.w + comment_box.w + this.candidatePaddingX * 2
            }
            card.candidate := candidate
            card.row := row
            card.candidate_box := candidate_box
            card.comment_box := comment_box
            local card_height := Max(card.label_box.h, candidate_box.h, comment_box.h) + this.candidatePaddingY * 2
            column_widths[column] := Max(column_widths[column], card_width)
            row_heights[row] := Max(row_heights[row], card_height)
        }

        Loop column_count {
            column_x.Push(base_x + content_width)
            content_width += column_widths[A_Index]
            if A_Index < column_count {
                content_width += this.candidateSpacing
            }
        }
        max_row_width := Max(max_row_width, content_width)
        Loop row_count {
            row_y.Push(base_y)
            base_y += row_heights[A_Index]
            if A_Index < row_count {
                base_y += this.candidateSpacing
            }
        }

        Loop this.num_candidates {
            local card_info := cards[A_Index]
            local candidate := card_info.candidate
            local label_width := label_widths[card_info.column]
            local card_x := column_x[card_info.column]
            local card_y := row_y[card_info.row]
            local text_x := card_x + this.candidatePaddingX
            local text_y := card_y + this.candidatePaddingY
            local text_height := row_heights[card_info.row] - this.candidatePaddingY * 2
            local candidate_x := text_x + label_width
            local comment_x := candidate_x + card_info.candidate_box.w
            this.candidatesLayout.labels.Push({
                x: text_x,
                y: this.AlignCandidateText(text_y, text_height, card_info.label_box.h),
                w: card_info.label_box.w,
                h: card_info.label_box.h,
                text: candidate.label
            })
            this.candidatesLayout.cands.Push({
                x: candidate_x,
                y: this.AlignCandidateText(text_y, text_height, card_info.candidate_box.h),
                w: card_info.candidate_box.w,
                h: card_info.candidate_box.h,
                text: candidate.text
            })
            this.candidatesLayout.comments.Push({
                x: comment_x,
                y: this.AlignCandidateText(text_y, text_height, card_info.comment_box.h),
                w: card_info.comment_box.w,
                h: card_info.comment_box.h,
                text: candidate.comment
            })
            this.candidatesLayout.rows.Push({
                x: card_x, y: card_y, w: column_widths[card_info.column], h: row_heights[card_info.row]
            })
        }

        this.boxWidth := Ceil(max_row_width) + this.borderWidth * 2 + this.marginX * 2
        this.boxHeight := Ceil(base_y + this.borderWidth + this.marginY)
        win_w := this.boxWidth
        win_h := this.boxHeight
        this.built := true
    }

    AlignCandidateText(row_y, row_height, text_height) {
        if this.alignType = "center" {
            return row_y + (row_height - text_height) / 2
        }
        if this.alignType = "bottom" {
            return row_y + row_height - text_height
        }
        return row_y
    }

    TruncateFlowCandidate(candidate, label_width, available_width, &candidate_box, &comment_box) {
        local content_width := Max(0, available_width - label_width - this.candidatePaddingX * 2)
        if candidate_box.w > content_width {
            candidate.comment := ""
            comment_box := {w: 0, h: 0}
            candidate.text := this.TruncateText(candidate.text, content_width, this.mainFont, &candidate_box)
            return
        }
        if candidate.comment !== "" {
            local comment_width := Max(0, content_width - candidate_box.w)
            candidate.comment := this.TruncateText(candidate.comment, comment_width, this.commentFont, &comment_box)
        }
    }

    TruncateText(text, max_width, font, &metrics) {
        if max_width <= 0 {
            metrics := {w: 0, h: 0}
            return ""
        }
        if metrics.w <= max_width {
            return text
        }
        local ellipsis := "…"
        local ellipsis_metrics := this.GetTextMetrics(ellipsis, font)
        if ellipsis_metrics.w > max_width {
            metrics := {w: 0, h: 0}
            return ""
        }
        while text !== "" {
            local shortened := text . ellipsis
            metrics := this.GetTextMetrics(shortened, font)
            if metrics.w <= max_width {
                return shortened
            }
            text := SubStr(text, 1, -1)
        }
        metrics := ellipsis_metrics
        return ellipsis
    }

    Show(x, y) {
        local collapse, frame := this.input_frame
        this.AssertNotDisposed()
        if !this.built {
            throw Error("Candidate box must be built before it is shown.")
        }
        if this.CanReuseInputFrame() && (!this.visible || (this.display_x = x && this.display_render_y = y
            && this.display_anchor_bottom = this.flow_animation_anchor_bottom)) && this.input_frame == frame {
            return
        }
        if frame {
            frame.presented := false
        }
        if this.floating_preedit_active {
            this.floating_preedit.Show()
        }
        this.CancelFlowAnimationFinish()
        this.StopFlowAnimation()
        if this.floating_preedit_active && !this.num_candidates {
            this.flow_animation_pending := false
            this.render_pending := false
            if this.visible {
                this.gui.Hide()
                if this.shadow_surface {
                    this.shadow_surface.Hide()
                }
                this.visible := false
            }
            if frame && this.input_frame == frame {
                frame.presented := true
            }
            return
        }
        this.target_x := x
        this.target_y := y
        this.target_anchor_bottom := this.flow_animation_anchor_bottom
        if this.flow_animation_pending {
            collapse := this.display_height > this.boxHeight
            if !collapse {
                this.display_x := x
                this.display_y := y
                this.display_render_y := y
                this.display_anchor_bottom := this.target_anchor_bottom
            } else {
                this.flow_animation_anchor_bottom := this.display_anchor_bottom
            }
            this.flow_animation_collapse_to_zero := collapse
                && this.display_anchor_bottom != this.target_anchor_bottom
            this.StartFlowAnimation()
            return
        }
        this.flow_animation_collapse_to_zero := false
        this.display_x := x
        this.display_y := y
        this.display_render_y := y
        this.display_anchor_bottom := this.target_anchor_bottom
        this.RenderFrame(this.boxHeight)
    }

    StartFlowAnimation() {
        local start_height := this.display_height ? this.display_height : this.boxHeight
        this.flow_animation_pending := false
        this.flow_animation_active := true
        this.flow_animation_start_height := Max(1, start_height)
        this.flow_animation_target_height := this.flow_animation_collapse_to_zero ? 0 : this.boxHeight
        this.flow_animation_uses_previous_frame := this.flow_animation_start_height > this.flow_animation_target_height
            && this.render_height >= this.flow_animation_start_height
        this.flow_animation_anchor_y := this.flow_animation_anchor_bottom
            ? this.display_render_y + (this.flow_animation_uses_previous_frame ? this.display_height : this.boxHeight)
            : this.display_render_y
        this.flow_animation_started_at := A_TickCount
        this.RenderFlowAnimationFrame()
        if this.flow_animation_active {
            SetTimer(this.flow_animation_callback, CandidateBox.FLOW_ANIMATION_INTERVAL)
        }
    }

    RenderFlowAnimationFrame() {
        if this.disposed {
            return
        }
        local elapsed := A_TickCount - this.flow_animation_started_at
        local progress := Min(1, Max(0, elapsed / CandidateBox.FLOW_ANIMATION_DURATION))
        local eased_progress := 1 - (1 - progress) ** 3
        local height := Round(
            this.flow_animation_start_height
                + (this.flow_animation_target_height - this.flow_animation_start_height) * eased_progress)

        if this.flow_animation_uses_previous_frame {
            this.RenderPreviousFrame(height)
        } else {
            this.RenderFrame(height)
        }
        if progress >= 1 && !this.disposed {
            local used_previous_frame := this.flow_animation_uses_previous_frame
            local collapse_to_zero := this.flow_animation_collapse_to_zero
            this.StopFlowAnimation()
            if used_previous_frame {
                if collapse_to_zero {
                    this.flow_animation_finish_pending := true
                    SetTimer(this.flow_animation_finish_callback, -1)
                } else {
                    this.FinishFlowAnimation()
                }
            }
        }
    }

    FinishFlowAnimation() {
        this.flow_animation_finish_pending := false
        if this.disposed || !this.visible {
            return
        }
        this.display_x := this.target_x
        this.display_y := this.target_y
        this.display_render_y := this.target_y
        this.flow_animation_anchor_bottom := this.target_anchor_bottom
        this.display_anchor_bottom := this.target_anchor_bottom
        this.RenderFrame(this.boxHeight)
    }

    RenderPreviousFrame(height) {
        local source_y, display_y
        if !this.BeginRender() {
            return
        }
        try {
            if this.input_frame {
                this.input_frame.presented := false
            }
            height := Min(this.render_height, Max(1, height))
            source_y := this.flow_animation_anchor_bottom ? this.render_height - height : 0
            display_y := this.flow_animation_anchor_bottom ? this.flow_animation_anchor_y - height : this.flow_animation_anchor_y
            this.layered_window.Update(
                this.d2d.ID2D1RenderTarget.GetWICBitmap(),
                this.render_width,
                height,
                this.display_x,
                display_y,
                source_y
            )
            this.UpdateShadowSurface(
                this.render_width, height, this.display_x, display_y, source_y)
            this.display_height := height
            this.display_render_y := display_y
            this.display_anchor_bottom := this.flow_animation_anchor_bottom
        } finally {
            this.EndRender()
        }
    }

    RenderFrame(height, present := true) {
        local background_x, background_y, background_width, background_height, background_radius
        local row_rect, row_width, row_background
        local label_color, candidate_color, comment_color, label, cand, comment
        local segment, selected_box, source_y, display_y
        local num_candidates, preedit_layout, candidates_layout, candidate_highlights
        local shadow_shapes, shape, frame_style, input_frame
        if !this.BeginRender() {
            return
        }
        try {
            input_frame := this.input_frame
            if input_frame {
                input_frame.presented := false
            }
            ; A new input thread can build the next layout while this frame is drawing.
            ; Keep this frame internally consistent; the queued render will draw the newer layout.
            num_candidates := this.num_candidates
            preedit_layout := this.preeditLayout
            candidates_layout := this.candidatesLayout
            candidate_highlights := this.candidateHighlights
            frame_style := this.style
            shadow_shapes := this.GetShadowShapes(preedit_layout, candidates_layout, candidate_highlights, frame_style)
            height := Min(this.boxHeight, Max(1, height))
            source_y := this.flow_animation_anchor_bottom ? this.boxHeight - height : 0
            if this.flow_animation_active && this.flow_animation_anchor_bottom {
                display_y := this.flow_animation_anchor_y - height
            } else {
                display_y := this.display_y + (this.flow_animation_anchor_bottom ? source_y : 0)
            }
            this.EnsureRenderTarget()
            this.d2d.BeginDraw()
            this.d2d.PushAxisAlignedClip(0, source_y, this.boxWidth, height)

            if this.borderWidth > 0 {
                ; Draw outer border as filled rounded rectangle (border color)
                this.d2d.FillRoundedRectangle(0, 0, this.boxWidth, this.boxHeight, this.boxCornerR, this.boxCornerR, this.borderColor)
                ; Draw inner background next
                background_x := this.borderWidth, background_y := this.borderWidth
                background_width := this.boxWidth - this.borderWidth * 2
                background_height := this.boxHeight - this.borderWidth * 2
                background_radius := this.boxCornerR > this.borderWidth ? this.boxCornerR - this.borderWidth : 0
                this.d2d.FillRoundedRectangle(background_x, background_y, background_width, background_height, background_radius, background_radius, this.backgroundColor)
            } else {
                this.d2d.FillRoundedRectangle(0, 0, this.boxWidth, this.boxHeight, this.boxCornerR, this.boxCornerR, this.backgroundColor)
            }

            ; Paint all internal shadows and backgrounds before any text.
            for shape in shadow_shapes {
                this.d2d.DrawShadow(shape.rect, shape.corner, frame_style, shape.color)
            }
            if shadow_shapes.Length {
                Loop num_candidates {
                    row_rect := candidates_layout.rows[A_Index]
                    this.d2d.FillRoundedRectangle(row_rect.x, row_rect.y, row_rect.w, row_rect.h,
                        this.hlCornerR, this.hlCornerR,
                        candidate_highlights[A_Index] ? this.hlCandBgColor : this.candBgColor)
                }
            }

            ; Draw preedit
            if (selected_box := preedit_layout.selectedBox) {
                ; Highlight background for preedit selection.
                this.d2d.FillRoundedRectangle(
                    selected_box.x, selected_box.y,
                    selected_box.w, selected_box.h,
                    this.hlCornerR, this.hlCornerR, this.hlBgColor)
            }
            for segment in preedit_layout.segments {
                this.DrawLayoutText(segment, this.preeditFont, segment.highlighted ? this.hlTxtColor : this.textColor)
            }

            ; Draw candidates
            Loop num_candidates {
                row_rect := candidates_layout.rows[A_Index]
                row_width := row_rect.w
                row_background := this.candBgColor
                label_color := this.labelColor
                candidate_color := this.candTxtColor
                comment_color := this.commentTxtColor
                if candidate_highlights[A_Index] { ; Draw highlight if selected
                    row_background := this.hlCandBgColor
                    label_color := this.hlLabelColor
                    candidate_color := this.hlCandTxtColor
                    comment_color := this.hlCommentTxtColor
                }
                if !shadow_shapes.Length {
                    this.d2d.FillRoundedRectangle(
                        row_rect.x,
                        row_rect.y,
                        row_width,
                        row_rect.h,
                        this.hlCornerR,
                        this.hlCornerR,
                        row_background
                    )
                }

                label := candidates_layout.labels[A_Index]
                if label.text !== "" || frame_style.layout_type != "flow" {
                    this.DrawLayoutText(label, this.labFont, label_color)
                }

                cand := candidates_layout.cands[A_Index]
                this.DrawLayoutText(cand, this.mainFont, candidate_color)

                comment := candidates_layout.comments[A_Index]
                if comment.w > 0 {
                    this.DrawLayoutText(comment, this.commentFont, comment_color)
                }
            }

            this.d2d.PopAxisAlignedClip()
            this.d2d.EndDraw()
            this.render_shadow_shapes := shadow_shapes
            this.render_style := frame_style
            if !present {
                return
            }
            if !this.visible {
                this.gui.Show(Format("NA x{} y{} w{} h{}", this.display_x, display_y, this.boxWidth, height))
                this.visible := true
            }
            this.layered_window.Update(
                this.d2d.ID2D1RenderTarget.GetWICBitmap(),
                this.boxWidth,
                height,
                this.display_x,
                display_y,
                source_y
            )
            this.UpdateShadowSurface(
                this.render_width, height, this.display_x, display_y, source_y)
            this.display_height := height
            this.display_render_y := display_y
            this.display_anchor_bottom := this.flow_animation_anchor_bottom
            if input_frame && this.input_frame == input_frame && height = this.boxHeight && !this.render_pending {
                input_frame.presented := true
            }
        } finally {
            this.EndRender()
        }
    }

    GetShadowShapes(preedit_layout, candidates_layout, highlights, style) {
        local result := [], rect, index, color
        if !style.shadow_radius {
            return result
        }
        if (rect := preedit_layout.selectedBox) && RabbitShadowRenderer.Enabled(style, style.hilited_shadow_color) {
            result.Push({ rect: rect, corner: this.hlCornerR, color: style.hilited_shadow_color })
        }
        for index, rect in candidates_layout.rows {
            color := highlights[index] ? style.hilited_candidate_shadow_color : style.candidate_shadow_color
            if RabbitShadowRenderer.Enabled(style, color) {
                result.Push({ rect: rect, corner: this.hlCornerR, color: color })
            }
        }
        return result
    }

    UpdateShadowSurface(width, height, x, y, source_y) {
        local style := this.render_style
        if !style || !style.shadow_radius || (!style.shadow_color && !this.render_shadow_shapes.Length) {
            if this.shadow_surface {
                this.shadow_surface.Hide()
            }
            return
        }
        if !this.shadow_surface {
            this.shadow_surface := RabbitShadowSurface(this.gui.Hwnd)
        }
        this.shadow_surface.Update(width, height, x, y, source_y, style,
            style.corner_radius, this.render_shadow_shapes)
    }

    BeginRender() {
        if this.rendering {
            this.render_pending := true
            return false
        }
        this.rendering := true
        return true
    }

    EndRender() {
        this.rendering := false
        if this.render_pending && !this.disposed {
            this.render_pending := false
            SetTimer(this.render_pending_callback, -1)
        }
    }

    RenderPendingFrame() {
        if this.disposed || !this.visible {
            return
        }
        if this.flow_animation_active {
            this.RenderFlowAnimationFrame()
        } else {
            this.RenderFrame(this.boxHeight)
        }
    }

    Hide() {
        if this.disposed {
            return
        }
        this.InvalidateInputFrame()
        this.StopFlowAnimation()
        this.CancelFlowAnimationFinish()
        this.flow_animation_pending := false
        this.render_pending := false
        if this.floating_preedit {
            this.floating_preedit.Hide()
        }
        if this.shadow_surface {
            this.shadow_surface.Hide()
        }
        if this.visible {
            this.gui.Hide()
            this.visible := false
        }
    }

    StopFlowAnimation() {
        if this.flow_animation_active {
            SetTimer(this.flow_animation_callback, 0)
            this.flow_animation_active := false
        }
        this.flow_animation_uses_previous_frame := false
    }

    CancelFlowAnimationFinish() {
        if this.flow_animation_finish_pending {
            SetTimer(this.flow_animation_finish_callback, 0)
            this.flow_animation_finish_pending := false
        }
    }

    EnsureRenderTarget() {
        if this.render_width = this.boxWidth && this.render_height = this.boxHeight {
            return
        }
        CandidateBox.render_target_recreate_count++
        if CandidateBox.render_target_recreate_count <= 3
            || Mod(CandidateBox.render_target_recreate_count, 100) == 0 {
            RabbitDebug(
                Format(
                    "candidate box recreated Direct2D render target to {}x{} (total {})",
                    this.boxWidth,
                    this.boxHeight,
                    CandidateBox.render_target_recreate_count
                ),
                Format("RabbitCandidateBox.ahk:{}", A_LineNumber)
            )
        }
        if HasMethod(this.d2d, "ResizeWicRenderTarget") {
            this.d2d.ResizeWicRenderTarget(this.boxWidth, this.boxHeight)
        } else {
            this.d2d := this.CreateRenderTarget(this.boxWidth, this.boxHeight)
        }
        this.render_width := this.boxWidth
        this.render_height := this.boxHeight
    }

    CreateRenderTarget(width, height) {
        local d2d := this.d2d_constructor.Call()
        if HasMethod(d2d, "SetRenderTarget") {
            d2d.SetRenderTarget("wic", width, height)
        }
        return d2d
    }

    AssertNotDisposed() {
        if this.disposed {
            throw Error("Candidate box has been disposed.")
        }
    }

    GetTextMetrics(text, font_obj) {
        if text == "" {
            return { w: 0, h: 0 }
        }
        return this.d2d.GetMetrics(text, font_obj.name, font_obj.size)
    }

    GetLabelTextMetrics(text) {
        ; A formatted select key such as "0. " is false in a boolean test.
        if text == "" {
            return { w: 0, h: 0 }
        }
        ; Only label metrics persist beyond one layout. A style change replaces this font and
        ; its small cache. DirectWrite also constrains layout to the screen.
        local font := this.labFont, cache := font.metrics
        local width := A_ScreenWidth, height := A_ScreenHeight
        if cache.Has(text) {
            local entry := cache[text]
            if entry.width = width && entry.height = height {
                return entry.size
            }
        }
        local size := this.layoutType = "vertical_text"
            ? this.GetVerticalTextMetrics(text, font)
            : this.d2d.GetMetrics(text, font.name, font.size, 400, 0, {include_trailing_whitespace: true})
        if cache.Count >= CandidateBox.LABEL_METRICS_LIMIT {
            cache.Clear()
        }
        cache[text] := {width: width, height: height, size: size}
        return size
    }

    GetVerticalTextMetrics(text, font_obj) {
        if text == "" {
            return { w: 0, h: 0 }
        }
        return this.d2d.GetMetrics(text, font_obj.name, font_obj.size, 400, 0, {
            reading_direction: Direct2D.DWRITE_READING_DIRECTION_TOP_TO_BOTTOM,
            flow_direction: Direct2D.DWRITE_FLOW_DIRECTION_RIGHT_TO_LEFT
        })
    }

    DrawLayoutText(layout, font_obj, color) {
        local text_box_height
        if this.layoutType = "vertical_text" {
            ; DirectWrite can wrap a Latin vertical glyph when its measured line height is exact.
            text_box_height := layout.h + font_obj.size
            this.d2d.DrawTextWithLayout(
                layout.text,
                layout.x,
                layout.y,
                font_obj.size,
                color,
                font_obj.name,
                layout.w,
                text_box_height,
                {
                    readingDirection: Direct2D.DWRITE_READING_DIRECTION_TOP_TO_BOTTOM,
                    flowDirection: Direct2D.DWRITE_FLOW_DIRECTION_RIGHT_TO_LEFT
                }
            )
            return
        }
        this.d2d.DrawText(layout.text, layout.x, layout.y, font_obj.size, color, font_obj.name)
    }
}
