/*
 * Copyright (c) 2023 - 2027 Xuesong Peng <pengxuesong.cn@gmail.com>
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
#Include ..\..\Lib\RabbitAppearancePreview.ahk
#Include ..\..\Lib\RabbitCandidateBox.ahk

try {
    RunCandidateBoxTests()
} catch as err {
    TestReportFailure("candidate box test startup", err)
    ExitApp(1)
}

RunCandidateBoxTests() {
    local candidate_context := CreateCandidateContext()
    local candidate_style := RabbitUIStyleSnapshot(0, Map("preedit_margin_x", 0, "preedit_margin_y", 0))

    if A_Args.Length {
        switch A_Args[1] {
            case "modern-preedit-style":
                RunTest("modern preedit uses its independent font", TestModernPreeditFont.Bind(candidate_style))
                RunTest("floating preedit uses its independent style", TestFloatingPreeditStyle.Bind(candidate_style))
            case "floating-preedit-placement":
                RunTest(
                    "floating preedit anchors candidates below its minimum height",
                    TestFloatingPreeditMinimumHeight.Bind(candidate_style)
                )
                RunTest(
                    "inactive floating preedit keeps the caret anchor",
                    TestFloatingPreeditFallback.Bind(candidate_style)
                )
            case "visual-modern":
                RunTest("candidate preview", () => ShowVisualCandidate(CandidateBox(candidate_style), candidate_context))
            default:
                throw Error("Unknown test mode: " . A_Args[1])
        }
        ExitApp()
    }

    RunTest("modern candidate lifecycle", TestCandidateLifecycle.Bind(candidate_context, candidate_style))
    RunTest("closing an appearance preview releases windows and timers", TestPreviewCandidateCleanup)
    RunTest("Direct2D trailing whitespace measurement", TestDirect2DTrailingWhitespaceMeasurement)
    RunTest(
        "modern labels include trailing whitespace",
        TestModernLabelTrailingWhitespace.Bind(candidate_style)
    )
    local layout_type
    for layout_type in ["stacked", "flow", "vertical_text"] {
        RunTest(layout_type . " preserves zero labels, candidates and comments",
            TestZeroCandidateText.Bind(candidate_style, layout_type))
    }
    RunTest(
        "modern candidate geometry separates margins padding and spacing",
        TestModernCandidateGeometry.Bind(candidate_style)
    )
    RunTest("modern candidate text alignment", TestModernCandidateTextAlignment.Bind(candidate_style))
    RunTest("modern candidate rows use candidate background colors", TestModernCandidateBackgroundColors.Bind(candidate_style))
    RunTest("modern flow candidate layout", TestModernFlowCandidateLayout.Bind(candidate_style))
    RunTest("modern flow reuses text metrics and draws visible text", TestModernFlowTextWork.Bind(candidate_style))
    RunTest("modern input frame reuses layout and presentation", TestModernInputFrameReuse.Bind(candidate_style))
    RunTest("candidate highlight changes reuse geometry but repaint", TestCandidateHighlightReuse.Bind(candidate_style))
    RunTest("candidate labels retain only current font metrics", TestCandidateLabelReuse.Bind(candidate_style))
    RunTest("modern flow animation state", TestModernFlowAnimationState.Bind(candidate_style))
    RunTest("floating preedit splits modern candidate layout", TestFloatingPreeditLayout.Bind(candidate_style))
    RunTest("floating preedit hides an empty candidate box", TestFloatingPreeditWithoutCandidates.Bind(candidate_style))
    RunTest("floating input frame reuses stationary preedit", TestFloatingInputFrameReuse.Bind(candidate_style))
    RunTest("floating preedit adapts small corner radii", TestFloatingPreeditCornerRadius.Bind(candidate_style))
    RunTest("floating preedit applies its minimum height", TestFloatingPreeditMinimumHeight.Bind(candidate_style))
    RunTest("floating preedit reuses font calibration", TestFloatingPreeditFontCalibration.Bind(candidate_style))
    RunTest("floating preedit failure falls back to docked layout", TestFloatingPreeditFallback.Bind(candidate_style))
    RunTest("modern vertical text candidate layout", TestModernVerticalTextCandidateLayout.Bind(candidate_style))
    RunTest(
        "modern left-to-right vertical text candidate layout",
        TestModernVerticalTextLeftToRightCandidateLayout.Bind(candidate_style)
    )
    RunTest("horizontal preedit text stays unconstrained", TestHorizontalPreeditTextDraw.Bind(candidate_style))
    RunTest("modern preedit uses its independent font", TestModernPreeditFont.Bind(candidate_style))
    RunTest("floating preedit uses its independent style", TestFloatingPreeditStyle.Bind(candidate_style))
    RunTest("floating preedit uses independent frame geometry", TestFloatingPreeditFrameStyle.Bind(candidate_style))
    RunTest("partial construction cleanup", TestPartialConstructionCleanup.Bind(candidate_style))
    if EnvGet("RABBIT_PERF") = "1" {
        RunTest("candidate frame performance", MeasureCandidateFrames.Bind(candidate_style))
    }
}

ShowVisualCandidate(candidate_box, context) {
    local width, height
    try {
        candidate_box.Build(context, &width, &height)
        candidate_box.Show(100, 100)
        Sleep(5000)
    } finally {
        candidate_box.Dispose()
    }
}

CreateCandidateContext() {
    return {
        composition: {
            length: 5,
            preedit: "shuru",
            cursor_pos: 5,
            sel_start: 0,
            sel_end: 0
        },
        menu: {
            candidates: [
                { text: "输入法", comment: "测试" },
                { text: "输入", comment: "" }
            ],
            highlighted_candidate_index: 0,
            num_candidates: 2,
            page_size: 5,
            select_keys: "12345"
        },
        select_labels: Map(0, "", 1, "", 2, "")
    }
}

LoadCandidateBoxGolden() {
    local path := RegExReplace(A_LineFile, "\\[^\\]+$") . "\RabbitCandidateBoxGolden.ini"
    if !FileExist(path) {
        throw Error("Candidate box golden file was not found: " . path)
    }
    return Map(
        "width", ReadGoldenInteger(path, "modern", "width"),
        "height", ReadGoldenInteger(path, "modern", "height")
    )
}

ReadGoldenInteger(path, section, key) {
    local value := IniRead(path, section, key, "")
    if value = "" || !RegExMatch(value, "^\d+$") {
        throw Error(Format("Invalid candidate box golden [{}] {}: {}", section, key, value))
    }
    return Integer(value)
}

TestDirect2DTrailingWhitespaceMeasurement() {
    local d2d := Direct2D()
    try {
        local without_space := d2d.GetMetrics("1.", "Segoe UI", 16)
        local default_with_space := d2d.GetMetrics("1. ", "Segoe UI", 16)
        local included_with_space := d2d.GetMetrics("1. ", "Segoe UI", 16, 400, 0, {
            include_trailing_whitespace: true
        })
        AssertEqual(
            without_space.w,
            default_with_space.w,
            "The default Direct2D measurement unexpectedly included trailing whitespace."
        )
        AssertTrue(
            included_with_space.w > default_with_space.w,
            "The opt-in Direct2D measurement excluded trailing whitespace."
        )
    } finally {
        d2d := 0
    }
}

TestModernLabelTrailingWhitespace(style) {
    for layout_type in ["stacked", "flow"] {
        local candidate_box := CandidateBox(style.With(Map("layout_type", layout_type)))
        local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}  ")
        local width, height
        try {
            if layout_type = "flow" {
                presentation.flow_page_size := 5
            }
            candidate_box.BuildPresentation(presentation, &width, &height, 400)
            local label := presentation.candidates[1].label
            local default_metrics := candidate_box.d2d.GetMetrics(
                label,
                candidate_box.labFont.name,
                candidate_box.labFont.size
            )
            local included_metrics := candidate_box.d2d.GetMetrics(
                label,
                candidate_box.labFont.name,
                candidate_box.labFont.size,
                400,
                0,
                {include_trailing_whitespace: true}
            )
            AssertTrue(
                included_metrics.w > default_metrics.w,
                layout_type . " label test did not contain measurable trailing whitespace."
            )
            AssertEqual(
                included_metrics.w,
                candidate_box.candidatesLayout.labels[1].w,
                layout_type . " label layout excluded trailing whitespace."
            )
            AssertEqual(
                candidate_box.candidatesLayout.labels[1].x + included_metrics.w,
                candidate_box.candidatesLayout.cands[1].x,
                layout_type . " candidate did not start after the full label width."
            )
        } finally {
            candidate_box.Dispose()
        }
    }
}

TestZeroCandidateText(style, layout_type) {
    local context := CreateCandidateContext()
    context.menu.select_keys := "_09876"
    context.menu.page_size := 6
    context.menu.candidates[1] := {text: "0", comment: "0"}
    local presentation := RabbitCandidatePresentation(context, "{:s}. ")
    if layout_type = "flow" {
        presentation.flow_page_size := context.menu.page_size
    }
    local box := CandidateBox(style.With(Map("layout_type", layout_type)))
    local width, height, layout, label, candidate
    try {
        box.BuildPresentation(presentation, &width, &height)
        layout := box.candidatesLayout
        label := layout.labels[2]
        candidate := layout.cands[2]
        AssertEqual("0. ", label.text, "The second select key lost its formatted label.")
        AssertTrue(label.w > 0 && label.h > 0, "The zero label was measured as empty.")
        if layout_type = "vertical_text" {
            AssertEqual(label.y + label.h, candidate.y, "The candidate overlapped its vertical zero label.")
            AssertVerticalLabelPainted(box, label)
        } else {
            AssertEqual(label.x + label.w, candidate.x, "The candidate overlapped its zero label.")
        }
        AssertTrue(layout.cands[1].w > 0 && layout.cands[1].h > 0, "The zero candidate was measured as empty.")
        AssertTrue(layout.comments[1].w > 0 && layout.comments[1].h > 0, "The zero comment was measured as empty.")
        AssertEqual(0, layout.comments[2].w, "An empty comment reserved space.")
        AssertEqual(0, box.GetLabelTextMetrics("").w, "An empty label reserved space.")
    } finally {
        box.Dispose()
    }
}

AssertVerticalLabelPainted(box, label) {
    ; Text rendering can leave alpha unchanged. Check for white ink on an opaque black background.
    local result
    box.EnsureRenderTarget()
    box.d2d.BeginDraw()
    try {
        box.d2d.FillRectangle(0, 0, box.boxWidth, box.boxHeight, 0xff000000)
        box.DrawLayoutText(label, box.labFont, 0xffffffff)
    } finally {
        result := box.d2d.EndDraw()
    }
    AssertEqual(0, result, "Drawing the vertical label failed.")
    local pixels := Buffer(box.boxWidth * box.boxHeight * 4)
    ComCall(7, box.d2d.ID2D1RenderTarget.GetWICBitmap(), "ptr", 0, "uint", box.boxWidth * 4,
        "uint", pixels.Size, "ptr", pixels)
    Loop box.boxWidth * box.boxHeight {
        if NumGet(pixels, (A_Index - 1) * 4, "uint") & 0xffffff {
            return
        }
    }
    throw Error("The measured vertical zero label was not drawn.")
}

TestModernCandidateGeometry(style) {
    local candidate_box := CandidateBox(style.With(Map(
        "min_width", 0,
        "margin_x", 11,
        "margin_y", 13,
        "candidate_padding_x", 3,
        "candidate_padding_y", 4,
        "candidate_spacing", 7
    )), RabbitTextMetricsProbe)
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height, first_row, second_row, label, text_height
    try {
        candidate_box.BuildPresentation(presentation, &width, &height)
        first_row := candidate_box.candidatesLayout.rows[1]
        second_row := candidate_box.candidatesLayout.rows[2]
        label := candidate_box.candidatesLayout.labels[1]
        text_height := Max(
            label.h,
            candidate_box.candidatesLayout.cands[1].h,
            candidate_box.candidatesLayout.comments[1].h
        )
        AssertEqual(candidate_box.borderWidth + 11, first_row.x,
            "The horizontal margin did not offset the candidate content area.")
        AssertEqual(candidate_box.borderWidth + 13, candidate_box.preeditLayout.top,
            "The vertical margin did not offset the complete content area.")
        AssertEqual(candidate_box.preeditLayout.top + candidate_box.preeditLayout.height, first_row.y,
            "Candidate spacing was incorrectly inserted between preedit and candidates.")
        AssertEqual(3, label.x - first_row.x, "The horizontal candidate padding was not internal to the row.")
        AssertEqual(4, label.y - first_row.y, "The vertical candidate padding was not internal to the row.")
        AssertEqual(8, first_row.h - text_height, "The vertical candidate padding did not cover both sides.")
        AssertEqual(7, second_row.y - first_row.y - first_row.h,
            "Candidate spacing was not measured between candidate rectangles.")
        AssertEqual(22, width - first_row.w - candidate_box.borderWidth * 2,
            "The horizontal margin was mixed into candidate width.")
        AssertTrue(
            Abs(height - second_row.y - second_row.h - candidate_box.borderWidth - 13) < 0.001,
            "The vertical margin was not preserved below the final candidate."
        )
    } finally {
        candidate_box.Dispose()
    }
}

TestModernCandidateTextAlignment(style) {
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height, candidate_box, row, text_layout, content_y, content_height, expected_y
    presentation.flow_page_size := 2
    for layout_type in ["stacked", "flow"] {
        for align_type in ["top", "center", "bottom"] {
            candidate_box := CandidateBox(style.With(Map(
                "layout_type", layout_type,
                "align_type", align_type,
                "font_point", 24,
                "label_font_point", 12,
                "comment_font_point", 8,
                "candidate_padding_y", 4
            )), RabbitTextMetricsProbe)
            try {
                candidate_box.BuildPresentation(presentation, &width, &height, 400)
                row := candidate_box.candidatesLayout.rows[1]
                content_y := row.y + candidate_box.candidatePaddingY
                content_height := row.h - candidate_box.candidatePaddingY * 2
                for text_layout in [
                    candidate_box.candidatesLayout.labels[1],
                    candidate_box.candidatesLayout.cands[1],
                    candidate_box.candidatesLayout.comments[1]
                ] {
                    expected_y := content_y
                    if align_type = "center" {
                        expected_y += (content_height - text_layout.h) / 2
                    } else if align_type = "bottom" {
                        expected_y += content_height - text_layout.h
                    }
                    AssertTrue(
                        Abs(expected_y - text_layout.y) < 0.001,
                        Format(
                            "{} layout did not apply {} candidate text alignment.",
                            layout_type,
                            align_type
                        )
                    )
                }
            } finally {
                candidate_box.Dispose()
            }
        }
    }
}

TestModernFlowCandidateLayout(style) {
    local candidate_box := CandidateBox(style.With(Map(
        "layout_type", "flow",
        "min_width", 1000,
        "margin_x", 11,
        "margin_y", 13,
        "candidate_padding_x", 3,
        "candidate_padding_y", 4,
        "candidate_spacing", 7,
        "align_type", "center"
    )))
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height
    presentation.flow_page_size := 2
    Loop 4 {
        presentation.candidates.Push({
            label: "",
            text: "预览候选" . A_Index,
            comment: A_Index = 1 ? "预览注释" : "",
            highlighted: false,
            preview: true
        })
    }
    try {
        candidate_box.BuildPresentation(presentation, &width, &height, 400)
        AssertTrue(width < 1000, "The flow candidate layout was constrained by stacked minimum width.")
        AssertTrue(
            candidate_box.candidatesLayout.rows[3].y > candidate_box.candidatesLayout.rows[1].y,
            "A flow page did not advance to the next candidate row."
        )
        AssertEqual(
            candidate_box.candidatesLayout.rows[1].y,
            candidate_box.candidatesLayout.rows[2].y,
            "Candidates from the same flow page were split into separate rows."
        )
        AssertEqual(
            candidate_box.borderWidth + candidate_box.marginX,
            candidate_box.candidatesLayout.rows[1].x,
            "The flow layout did not preserve the horizontal window margin."
        )
        AssertEqual(
            candidate_box.candidatePaddingX,
            candidate_box.candidatesLayout.labels[1].x - candidate_box.candidatesLayout.rows[1].x,
            "The flow layout did not apply horizontal candidate padding."
        )
        AssertEqual(
            candidate_box.candidateSpacing,
            candidate_box.candidatesLayout.rows[2].x
                - candidate_box.candidatesLayout.rows[1].x
                - candidate_box.candidatesLayout.rows[1].w,
            "Flow candidate columns did not use candidate spacing."
        )
        AssertEqual(
            candidate_box.candidateSpacing,
            candidate_box.candidatesLayout.rows[3].y
                - candidate_box.candidatesLayout.rows[1].y
                - candidate_box.candidatesLayout.rows[1].h,
            "Flow candidate rows did not use candidate spacing."
        )
        AssertEqual(
            candidate_box.candidatesLayout.cands[1].x,
            candidate_box.candidatesLayout.cands[3].x,
            "The first candidate column was not aligned across flow pages."
        )
        AssertEqual(
            candidate_box.candidatesLayout.cands[2].x,
            candidate_box.candidatesLayout.cands[4].x,
            "The second candidate column was not aligned across flow pages."
        )
        AssertEqual(
            "",
            candidate_box.candidatesLayout.labels[3].text,
            "A preloaded flow candidate retained its selection label."
        )
        AssertTrue(
            candidate_box.candidateHighlights[1],
            "The selected current-page candidate lost its card highlight."
        )
        AssertTrue(
            !candidate_box.candidateHighlights[3],
            "A preloaded candidate received a highlight."
        )
    } finally {
        candidate_box.Dispose()
    }
}

TestModernFlowTextWork(style) {
    local render_probe := RabbitFlowRenderProbe()
    local candidate_box := CandidateBox(style.With(Map(
        "layout_type", "flow",
        "border_width", 2,
        "margin_x", 3,
        "candidate_padding_x", 2,
        "candidate_spacing", 6
    )), ReturnCandidateRenderProbe.Bind(render_probe))
    local presentation := {
        preedit: {before_selection: "", selected: "", after_selection: "", cursor: 0},
        flow_page_size: 2,
        candidates: [
            {label: "1 ", text: "abcdef", comment: "removed", highlighted: true, preview: false},
            {label: "2 ", text: "xy", comment: "details", highlighted: false, preview: false},
            {label: "", text: "next", comment: "", highlighted: false, preview: true}
        ]
    }
    local width, height, layout, index, text

    try {
        candidate_box.BuildPresentation(presentation, &width, &height, 144)
        layout := candidate_box.candidatesLayout
        AssertEqual(144, width, "Truncating flow text changed the width of the two columns.")
        AssertEqual("abc…", layout.cands[1].text, "An oversized candidate must keep the longest fitting prefix.")
        AssertEqual(40, layout.cands[1].w, "The truncated candidate must keep its measured width.")
        AssertEqual("", layout.comments[1].text, "An oversized candidate must take priority over its comment.")
        AssertEqual("xy", layout.cands[2].text, "A fitting candidate must survive comment truncation.")
        AssertEqual("d…", layout.comments[2].text, "The comment must be truncated to the remaining width.")
        AssertEqual(20, layout.comments[2].w, "The truncated comment must keep its measured width.")
        AssertEqual("abcdef", presentation.candidates[1].text, "Flow truncation changed the input candidate.")
        AssertEqual("removed", presentation.candidates[1].comment, "Flow truncation cleared an input comment.")
        AssertEqual("details", presentation.candidates[2].comment, "Flow truncation shortened an input comment.")
        for text in ["1 ", "2 ", "abcdef", "xy", "details", "abc…", "d…"] {
            AssertEqual(1, render_probe.measurements.Get(text, 0), Format('Expected one measurement for "{}".', text))
        }

        candidate_box.RenderFrame(height, false)
        AssertEqual(6, render_probe.drawn_text.Length, "Flow drew empty text or missed a visible run.")
        for index, text in ["1 ", "abc…", "2 ", "xy", "d…", "next"] {
            AssertTrue(text == render_probe.drawn_text[index], "Flow drew an unexpected text run.")
        }
        candidate_box.BuildPresentation(presentation, &width, &height, 800)
        AssertEqual("abcdef", candidate_box.candidatesLayout.cands[1].text, "Widening kept truncated text.")
        AssertEqual(60, candidate_box.candidatesLayout.cands[1].w, "Widening reused a truncated width.")
        AssertEqual("details", candidate_box.candidatesLayout.comments[2].text, "Widening lost the comment.")

        ; Two glyphs fit after each label, leaving no room for the second comment.
        presentation.candidates[1].text := "0abc"
        presentation.candidates[2].comment := "0"
        candidate_box.BuildPresentation(presentation, &width, &height, 104)
        AssertEqual("0…", candidate_box.candidatesLayout.cands[1].text, "Truncation dropped the zero prefix.")
        AssertEqual("", candidate_box.candidatesLayout.comments[2].text, "A zero comment exceeded the card width.")
    } finally {
        candidate_box.Dispose()
    }
}

MeasureCandidateFrames(style) {
    local context := CreateCandidateContext()
    context.menu.candidates.Push({text: "输", comment: ""}, {text: "书", comment: ""}, {text: "树", comment: ""})
    context.menu.num_candidates := context.menu.candidates.Length
    local box := CandidateBox(style)
    try {
        ; Exercise real DirectWrite metrics and WIC rendering. The presentation
        ; probe excludes native window updates from the offscreen measurement.
        box.layered_window := RabbitCandidateLayeredWindowProbe()
        box.visible := true
        ; Unchanged frames take microseconds. Sample longer than a scheduler time slice.
        RabbitPerformance.Measure("candidate_stacked_stable", DrawFrame, 2000, 100)
        RabbitPerformance.Measure("candidate_stacked_highlight", ChangeHighlight)
        RabbitPerformance.Measure("candidate_stacked_text", ChangeText)
    } finally {
        box.Dispose()
    }

    ChangeHighlight() {
        context.menu.highlighted_candidate_index := 1 - context.menu.highlighted_candidate_index
        DrawFrame()
    }

    ChangeText() {
        local first := context.menu.candidates[1]
        first.text := first.text == "输入法" ? "输入框" : "输入法"
        DrawFrame()
    }

    DrawFrame() {
        local width, height, presentation := RabbitCandidatePresentation(context, style.label_format)
        box.BuildInputPresentation(presentation, &width, &height, 0, 0)
        box.Show(100, 150)
    }
}

TestCandidateHighlightReuse(style) {
    local kind, probe, layer, box, context, measured, width, height, layout
    for kind in ["stacked", "flow", "vertical_text"] {
        probe := RabbitFlowRenderProbe()
        layer := RabbitCandidateLayeredWindowProbe()
        box := CandidateBox(style.With(Map("layout_type", kind)), ReturnCandidateRenderProbe.Bind(probe))
        box.layered_window := layer
        context := CreateCandidateContext()
        try {
            Draw()
            measured := probe.measurement_count
            layout := box.candidatesLayout
            context.menu.highlighted_candidate_index := 1
            Draw()
            AssertTrue(box.candidatesLayout == layout && probe.measurement_count == measured,
                kind . " remeasured rows after a highlight-only change.")
            AssertTrue(!box.candidateHighlights[1] && box.candidateHighlights[2] && layer.updates.Length = 2,
                kind . " skipped painting the new highlight.")
            Draw()
            AssertEqual(2, layer.updates.Length, kind . " did not retain the newly presented highlight.")
            context.menu.candidates[2].comment := "updated"
            context.menu.highlighted_candidate_index := 0
            Draw()
            AssertTrue(box.candidatesLayout != layout && probe.measurements.Has("updated"),
                kind . " ignored a comment change during a highlight update.")
            AssertEqual(1, probe.measurements.Get("1", 0), kind . " remeasured an unchanged label.")
            local unchanged := context.menu.candidates[1]
            AssertEqual(1, probe.measurements[unchanged.text], kind . " remeasured unchanged candidate text.")
            AssertEqual(1, probe.measurements[unchanged.comment], kind . " remeasured an unchanged comment.")
            box.UpdateStyle(style.With(Map("layout_type", kind, "font_point", style.font_point + 1)))
            Draw()
            AssertEqual(2, probe.measurements[unchanged.text], kind . " reused text after a font change.")
            box.Hide()
            Draw()
            AssertEqual(3, probe.measurements[unchanged.text], kind . " reused a hidden input frame.")
        } finally {
            box.Dispose()
        }
    }

    Draw() {
        local presentation := RabbitCandidatePresentation(context, "{}")
        if box.layoutType = "flow" {
            presentation.flow_page_size := context.menu.page_size
        }
        box.BuildInputPresentation(presentation, &width, &height, 0, 0)
        box.Show(100, 150)
    }
}

TestCandidateLabelReuse(style) {
    local probe := RabbitFlowRenderProbe()
    local box := CandidateBox(style, ReturnCandidateRenderProbe.Bind(probe))
    local context := CreateCandidateContext()
    local width, height
    box.layered_window := RabbitCandidateLayeredWindowProbe()
    try {
        context.menu.select_keys := "ab"
        Draw()
        context.menu.candidates[1].text := "changed"
        Draw()
        AssertEqual(1, probe.measurements.Get("a ", 0), "An unchanged label was measured twice.")
        AssertEqual(1, probe.measurements.Get("changed", 0), "The new candidate was not measured.")
        context.menu.candidates[1].text := "Changed"
        Draw()
        AssertEqual(1, probe.measurements.Get("Changed", 0), "A case-sensitive text change reused old dimensions.")
        context.menu.select_keys := "Ab"
        Draw()
        AssertEqual(1, probe.measurements.Get("A ", 0), "A case-sensitive label change was lost.")
        box.UpdateStyle(style.With(Map("label_font_point", style.label_font_point + 2)))
        Draw()
        AssertEqual(2, probe.measurements.Get("A ", 0), "A font change retained earlier label metrics.")
        Loop CandidateBox.LABEL_METRICS_LIMIT + 1 {
            box.GetLabelTextMetrics("label " . A_Index)
            AssertTrue(box.labFont.metrics.Count <= CandidateBox.LABEL_METRICS_LIMIT,
                "Changing labels grew the metrics cache past its limit.")
        }
    } finally {
        box.Dispose()
    }

    Draw() {
        box.BuildInputPresentation(RabbitCandidatePresentation(context, "{} "), &width, &height, 0, 0)
        box.Show(100, 150)
    }
}

TestModernInputFrameReuse(style) {
    local render_probe := RabbitFlowRenderProbe()
    local layer_probe := RabbitCandidateLayeredWindowProbe()
    local box := CandidateBox(style, ReturnCandidateRenderProbe.Bind(render_probe))
    local context := CreateCandidateContext()
    local width := 0, height := 0, first_width, first_height, measured, drawn
    box.layered_window := layer_probe

    try {
        BuildAndShow(100, 150)
        first_width := width
        first_height := height
        measured := render_probe.measurement_count
        drawn := render_probe.drawn_text.Length
        AssertTrue(measured > 0 && drawn > 0, "The first frame did not measure and draw text.")
        AssertEqual(1, layer_probe.updates.Length, "The first frame was not presented.")

        width := 0
        height := 0
        BuildAndShow(100, 150)
        AssertEqual(first_width, width, "The reused layout did not return its width.")
        AssertEqual(first_height, height, "The reused layout did not return its height.")
        AssertEqual(measured, render_probe.measurement_count, "The unchanged input was measured again.")
        AssertEqual(drawn, render_probe.drawn_text.Length, "The unchanged frame was drawn again.")
        AssertEqual(1, layer_probe.updates.Length, "The unchanged frame was presented again.")

        BuildAndShow(120, 160)
        AssertEqual(measured, render_probe.measurement_count, "Moving the candidate window rebuilt the layout.")
        AssertEqual(2, layer_probe.updates.Length, "Moving the candidate window did not submit its new position.")
        AssertEqual(120, layer_probe.updates[-1].x, "The moved frame used the previous X coordinate.")
        AssertEqual(160, layer_probe.updates[-1].y, "The moved frame used the previous Y coordinate.")

        context.menu.candidates[1].text := "新候选"
        BuildAndShow(120, 160)
        AssertEqual(1, render_probe.measurements.Get("新候选", 0), "The changed candidate was not measured.")
        AssertEqual(3, layer_probe.updates.Length, "Changed content was not presented.")

        box.UpdateStyle(style.With(Map("back_color", 0xff336699)))
        BuildAndShow(120, 160)
        AssertEqual(1, CountCandidateRenderColor(render_probe, 0xff336699), "The frame ignored its new style.")
        AssertEqual(4, layer_probe.updates.Length, "The new style was not presented.")

        box.Hide()
        BuildAndShow(120, 160)
        AssertTrue(box.visible, "An identical frame stayed hidden after Hide.")
        AssertEqual(5, layer_probe.updates.Length, "The hidden frame was not presented again.")

        layer_probe.fail_next_update := true
        AssertThrows(BuildAndShow.Bind(140, 160), "The injected presentation failure was not reported.")
        AssertTrue(!layer_probe.fail_next_update, "The frame failed before reaching the layer probe.")
        AssertEqual(5, layer_probe.updates.Length, "A failed presentation was recorded as successful.")
        BuildAndShow(140, 160)
        AssertEqual(6, layer_probe.updates.Length, "The same frame was not retried after presentation failed.")
        AssertEqual(140, layer_probe.updates[-1].x, "The retried frame used the wrong position.")

        box.UpdateStyle(style)
        render_probe.on_next_measure := () => box.UpdateStyle(style.With(Map("margin_x", 40)))
        BuildAndShow(140, 160)
        measured := render_probe.measurement_count
        BuildAndShow(140, 160)
        AssertTrue(render_probe.measurement_count > measured, "The layout built during a style change was reused.")
        AssertEqual(8, layer_probe.updates.Length, "The layout did not refresh after a style change during building.")
    } finally {
        box.Dispose()
    }

    BuildAndShow(x, y) {
        local presentation := RabbitCandidatePresentation(context, "{}")
        box.BuildInputPresentation(presentation, &width, &height, 0, 0)
        box.Show(x, y)
    }
}

TestModernCandidateBackgroundColors(style) {
    local render_probe := RabbitCandidateRenderProbe()
    local candidate_box := CandidateBox(style.With(Map(
        "back_color", 0xff101010,
        "candidate_back_color", 0xff202020,
        "hilited_candidate_back_color", 0xff303030
    )), ReturnCandidateRenderProbe.Bind(render_probe))
    local width := 200
    local height := 100

    candidate_box.boxWidth := width
    candidate_box.boxHeight := height
    candidate_box.render_width := width
    candidate_box.render_height := height
    candidate_box.num_candidates := 2
    candidate_box.preeditLayout := { selectedBox: 0, segments: [] }
    candidate_box.candidatesLayout := {
        labels: [
            { x: 10, y: 10, w: 12, h: 20, text: "1. " },
            { x: 10, y: 30, w: 12, h: 20, text: "2. " }
        ],
        cands: [
            { x: 24, y: 10, w: 40, h: 20, text: "普通" },
            { x: 24, y: 30, w: 40, h: 20, text: "选中" }
        ],
        comments: [
            { x: 64, y: 10, w: 0, h: 20, text: "" },
            { x: 64, y: 30, w: 0, h: 20, text: "" }
        ],
        rows: [
            { x: 10, y: 10, w: 100, h: 20 },
            { x: 10, y: 30, w: 100, h: 20 }
        ]
    }
    candidate_box.candidateHighlights := [false, true]
    candidate_box.visible := true
    candidate_box.layered_window := RabbitCandidateLayeredWindowProbe()

    try {
        candidate_box.RenderFrame(height)
        AssertEqual(
            1,
            CountCandidateRenderColor(render_probe, 0xff202020),
            "The ordinary candidate row did not use candidate_back_color."
        )
        AssertEqual(
            1,
            CountCandidateRenderColor(render_probe, 0xff303030),
            "The highlighted candidate row did not retain its highlight background."
        )
        AssertEqual(
            1,
            CountCandidateRenderColor(render_probe, 0xff101010),
            "The candidate box did not retain back_color for its base background."
        )
    } finally {
        candidate_box.Dispose()
    }
}

ReturnCandidateRenderProbe(probe, parameters*) {
    return probe
}

CountCandidateRenderColor(probe, color) {
    local count := 0
    for call in probe.fill_calls {
        if call.color == color {
            count++
        }
    }
    return count
}

TestCandidateLifecycle(context, style) {
    local golden := LoadCandidateBoxGolden()
    local candidate_box := CandidateBox(style, RabbitGoldenDirect2D)
    local first_width, first_height, second_width, second_height
    local updated_width, updated_height, restored_width, restored_height
    local window_x, window_y
    try {
        candidate_box.Hide()
        candidate_box.Hide()
        candidate_box.Build(context, &first_width, &first_height)
        candidate_box.Build(context, &second_width, &second_height)

        local golden_width := golden["width"]
        local golden_height := golden["height"]

        AssertTrue(first_width > 0, "Candidate width must be positive.")
        AssertTrue(first_height > 0, "Candidate height must be positive.")
        AssertEqual(golden_width, first_width, "Candidate width changed from the golden dimensions.")
        AssertEqual(golden_height, first_height, "Candidate height changed from the golden dimensions.")
        AssertEqual(first_width, second_width, "Candidate width must be stable across repeated builds.")
        AssertEqual(first_height, second_height, "Candidate height must be stable across repeated builds.")
        AssertTrue(first_width >= style.min_width, "Candidate width must honor the configured minimum.")

        local updated_style := style.With(Map(
            "min_width", style.min_width + 40,
            "font_point", style.font_point + 2,
            "label_font_point", style.label_font_point + 2,
            "comment_font_point", style.comment_font_point + 2
        ))
        candidate_box.UpdateStyle(updated_style)
        candidate_box.UpdateStyle(updated_style)
        candidate_box.Build(context, &updated_width, &updated_height)
        AssertTrue(
            updated_width >= updated_style.min_width,
            "Candidate width must honor an updated style snapshot."
        )
        AssertTrue(updated_height > first_height, "Candidate height did not reflect the updated fonts.")

        candidate_box.UpdateStyle(style)
        candidate_box.Build(context, &restored_width, &restored_height)
        AssertEqual(first_width, restored_width, "Candidate width must restore with the original style snapshot.")
        AssertEqual(first_height, restored_height, "Candidate height must restore with the original style snapshot.")

        candidate_box.Show(10, 10)
        candidate_box.gui.GetPos(&window_x, &window_y)
        AssertEqual(10, window_x, "The first modern candidate window display used the wrong x position.")
        AssertEqual(10, window_y, "The first modern candidate window display used the wrong y position.")
        candidate_box.Show(10, 10)
        candidate_box.Hide()
        candidate_box.Hide()
    } finally {
        candidate_box.Dispose()
    }

    candidate_box.Hide()
    candidate_box.Dispose()
    AssertThrows(
        BuildCandidate.Bind(candidate_box, context),
        "Candidate Build() must fail after disposal.")
    AssertThrows(
        candidate_box.Show.Bind(candidate_box, 10, 10),
        "Candidate Show() must fail after disposal.")
    AssertThrows(
        candidate_box.UpdateStyle.Bind(candidate_box, style),
        "Candidate UpdateStyle() must fail after disposal.")
}

TestPreviewCandidateCleanup() {
    local owner := Gui("+ToolWindow"), preview, style, box, hwnd, caret_hwnd, floating_hwnd, floating
    try {
        owner.Show("NA x50 y50 w500 h360")
        for floating in [false, true] {
            style := RabbitUIStyleSnapshot(0, Map("floating_preedit", floating))
            preview := RabbitAppearancePreview(owner, RabbitPreviewCandidateProbe)
            try {
                AssertTrue(preview.Render(style), "Preview did not render.")
                box := preview.candidate_box
                hwnd := box.gui.Hwnd
                if floating {
                    caret_hwnd := preview.caret_gui.Hwnd
                    floating_hwnd := box.floating_preedit.gui.Hwnd
                }
                preview.Hide()
                AssertTrue(DllCall("IsWindow", "Ptr", hwnd), "Hiding the preview destroyed the reusable window.")
                AssertTrue(preview.Render(style) && preview.candidate_box == box, "The hidden preview was not reused.")
                ; Keep a one-shot redraw pending until disposal, independently of the animation state.
                SetTimer(box.render_pending_callback, -10000)
                RabbitPreviewCandidateProbe.released := false
            } finally {
                preview.Dispose()
            }
            preview.Dispose()
            AssertTrue(!DllCall("IsWindow", "Ptr", hwnd), "Preview disposal left a hidden candidate window.")
            if floating {
                AssertTrue(!DllCall("IsWindow", "Ptr", caret_hwnd), "Preview disposal left a caret window.")
                AssertTrue(!DllCall("IsWindow", "Ptr", floating_hwnd), "Preview disposal left a floating preedit.")
            }
            AssertTrue(!preview.refresh_callback && !preview.candidate_box, "Preview retained its timer or candidate.")
            box := 0
            AssertTrue(RabbitPreviewCandidateProbe.released, "A callback or timer retained the disposed candidate.")
        }
    } finally {
        owner.Destroy()
    }
}

class RabbitPreviewCandidateProbe extends CandidateBox {
    static released := false

    __Delete() {
        super.__Delete()
        RabbitPreviewCandidateProbe.released := true
    }
}

BuildCandidate(candidate_box, context) {
    local width, height
    candidate_box.Build(context, &width, &height)
}

TestPartialConstructionCleanup(style) {
    RabbitFailingModernCandidateBox.dispose_calls := 0
    AssertThrows(
        (*) => RabbitFailingModernCandidateBox(style, ThrowDirect2D.Bind()),
        "Modern construction failure must be rethrown.")
    AssertEqual(1, RabbitFailingModernCandidateBox.dispose_calls,
        "Modern construction failure must dispose partial resources once.")
}

ThrowDirect2D(parameters*) {
    throw Error("Injected Direct2D construction failure.")
}

TestModernFlowAnimationState(style) {
    local candidate_box := CandidateBox(style.With(Map("layout_type", "flow")))
    local collapsed := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local expanded := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local collapsed_width, collapsed_height, expanded_width, expanded_height, expanded_target

    collapsed.flow_page_size := 2
    expanded.flow_page_size := 2
    Loop 4 {
        expanded.candidates.Push({
            label: "",
            text: "预览候选" . A_Index,
            comment: "",
            highlighted: false,
            preview: true
        })
    }
    try {
        candidate_box.BuildInputPresentation(collapsed, &collapsed_width, &collapsed_height, 0, 0)
        AssertTrue(!candidate_box.flow_expanded, "A single flow page was treated as expanded.")
        candidate_box.Show(100, 100)
        candidate_box.BuildInputPresentation(expanded, &expanded_width, &expanded_height, 0, 0)
        AssertTrue(candidate_box.flow_expanded, "Preloaded flow pages did not mark the layout as expanded.")
        candidate_box.SetFlowAnimationAnchor(true)
        candidate_box.Show(100, 70)
        AssertTrue(candidate_box.flow_animation_active, "Flow expansion did not start an animation.")
        AssertTrue(!candidate_box.CanReuseInputFrame(), "A partial Flow frame was marked reusable.")
        AssertEqual(
            collapsed_height,
            candidate_box.display_height,
            "Flow expansion did not start from the previous height."
        )
        Sleep(CandidateBox.FLOW_ANIMATION_DURATION + 60)
        AssertTrue(!candidate_box.flow_animation_active, "Flow expansion animation did not finish.")
        AssertEqual(expanded_height, candidate_box.display_height, "Flow expansion reached the wrong height.")
        AssertEqual(70, candidate_box.display_render_y, "Flow expansion reached the wrong above-caret position.")
        expanded_target := ObjPtr(candidate_box.d2d.ID2D1RenderTarget)

        candidate_box.BuildInputPresentation(collapsed, &collapsed_width, &collapsed_height, 0, 0)
        AssertTrue(!candidate_box.flow_expanded, "Returning to one flow page did not mark the layout as collapsed.")
        candidate_box.SetFlowAnimationAnchor(false)
        candidate_box.Show(100, 100)
        AssertTrue(candidate_box.flow_animation_active, "Flow collapse did not start an animation.")
        AssertEqual(expanded_target, ObjPtr(candidate_box.d2d.ID2D1RenderTarget),
            "Flow collapse replaced the WIC target before animating the previous frame.")
        AssertEqual(
            0,
            candidate_box.flow_animation_target_height,
            "A side-changing flow collapse did not shrink to zero before moving."
        )
        AssertEqual(
            expanded_height,
            candidate_box.display_height,
            "Flow collapse did not start from the previous height."
        )
        AssertEqual(
            70,
            candidate_box.display_render_y,
            "Flow collapse flipped position before its shrink animation."
        )
        Sleep(CandidateBox.FLOW_ANIMATION_DURATION + 60)
        AssertTrue(!candidate_box.flow_animation_active, "Flow collapse animation did not finish.")
        AssertTrue(expanded_target != ObjPtr(candidate_box.d2d.ID2D1RenderTarget),
            "Flow collapse kept the expanded WIC target after the animation.")
        AssertEqual(collapsed_height, candidate_box.display_height, "Flow collapse reached the wrong height.")
        AssertEqual(100, candidate_box.display_render_y, "Flow collapse did not move after its shrink animation.")
        AssertEqual(
            CandidateBox.FLOW_ANIMATION_DURATION,
            160,
            "The flow animation duration changed unexpectedly."
        )
    } finally {
        candidate_box.Dispose()
    }
}

TestFloatingPreeditLayout(style) {
    local layout_type, candidate_box, presentation, width, height
    for layout_type in ["stacked", "flow", "vertical_text"] {
        candidate_box := CandidateBox(style.With(Map(
            "floating_preedit", true,
            "layout_type", layout_type
        )))
        presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
        if layout_type = "flow" {
            presentation.flow_page_size := 2
        }
        try {
            candidate_box.BuildFloatingPresentation(presentation, 100, 200, 2, 24, &width, &height)
            AssertTrue(
                candidate_box.floating_preedit_active,
                layout_type . " floating preedit was not enabled for a valid caret: "
                    . candidate_box.floating_preedit_error
            )
            AssertEqual(
                0,
                candidate_box.preeditLayout.segments.Length,
                layout_type . " candidate box retained docked preedit text."
            )
            AssertTrue(
                candidate_box.candidatesLayout.rows.Length > 0,
                layout_type . " floating preedit removed candidate rows."
            )
            AssertEqual(
                candidate_box.borderWidth + candidate_box.marginY,
                candidate_box.candidatesLayout.rows[1].y,
                layout_type . " candidate rows retained space for floating preedit."
            )
            AssertEqual(102, candidate_box.floating_preedit.x, "Floating preedit did not start after the caret.")
            AssertEqual(
                candidate_box.preeditFont.name,
                candidate_box.floating_preedit.font_face,
                "Floating preedit did not use the independent preedit font."
            )
            AssertEqual(
                candidate_box.preeditFont.size * 20 / candidate_box.d2d.GetMetrics(
                    RabbitFloatingPreedit.FONT_HEIGHT_CALIBRATION_TEXT,
                    candidate_box.preeditFont.name,
                    candidate_box.preeditFont.size
                ).h,
                candidate_box.floating_preedit.font_size,
                "Floating preedit did not scale the preedit font to the caret height."
            )
            AssertEqual(204, candidate_box.floating_preedit.opacity, "Floating preedit did not use 80% opacity.")
            AssertEqual(24, candidate_box.floating_preedit.box_height, "Floating preedit did not match the caret height.")
            AssertEqual(2, candidate_box.floating_preedit.content_y, "Floating preedit did not reserve the top border.")
            AssertEqual(20, candidate_box.floating_preedit.content_height, "Floating preedit used the wrong inner height.")
            AssertEqual(2, candidate_box.floating_preedit.content_x, "Floating preedit did not reserve the left border.")
            AssertEqual(
                candidate_box.floating_preedit.box_width - 4,
                candidate_box.floating_preedit.content_width,
                "Floating preedit used the wrong inner width."
            )
            AssertEqual(6, candidate_box.floating_preedit.draw_corner_radius, "Floating preedit changed a valid theme corner radius.")
            AssertTrue(
                candidate_box.floating_preedit.box_width > 0 && candidate_box.floating_preedit.box_height > 0,
                "Floating preedit did not build a visible text surface."
            )
        } finally {
            candidate_box.Dispose()
        }
    }
}

TestFloatingPreeditCornerRadius(style) {
    local candidate_box := CandidateBox(style.With(Map(
        "floating_preedit", true,
        "floating_preedit_min_height", 0,
        "preedit_corner_radius", 10,
        "preedit_round_corner", 8,
        "preedit_border_width", 4
    )))
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height
    try {
        candidate_box.BuildFloatingPresentation(presentation, 100, 200, 2, 12, &width, &height)
        AssertEqual(3, candidate_box.floating_preedit.draw_corner_radius, "Floating preedit corner radius exceeded one quarter of the caret height.")
        AssertEqual(3, candidate_box.floating_preedit.draw_border_width, "Floating preedit border exceeded one quarter of the caret height.")
    } finally {
        candidate_box.Dispose()
    }
}

TestFloatingPreeditMinimumHeight(style) {
    local candidate_box := CandidateBox(style.With(Map("floating_preedit", true)))
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height
    try {
        candidate_box.BuildFloatingPresentation(presentation, 100, 200, 1, 13, &width, &height)
        AssertEqual(20, candidate_box.floating_preedit.box_height, "Floating preedit did not apply its minimum height.")
        AssertEqual(16, candidate_box.floating_preedit.content_height, "Floating preedit used the wrong minimum-height content area.")
        AssertEqual(
            220,
            candidate_box.GetPopupAnchorBottom(213),
            "The candidate anchor did not clear the minimum-height floating preedit."
        )
    } finally {
        candidate_box.Dispose()
    }
}

TestFloatingPreeditFontCalibration(style) {
    local configured_style := style.With(Map("preedit_font_face", "Segoe UI", "font_point", 12))
    local box := RabbitFloatingPreedit(configured_style, RabbitFloatingPreeditMetricsProbe)
    local metrics_probe := box.d2d
    local preedit := {before_selection: "text", selected: "", after_selection: "", cursor: 0}
    local first_size, new_font_style

    try {
        box.Build(preedit, 100, 200, 2, 24)
        first_size := box.font_size
        box.Build(preedit, 100, 200, 2, 32)
        AssertEqual(1, metrics_probe.calibrations.Length, "Changing caret height repeated the font calibration.")
        AssertEqual(2, metrics_probe.font_faces.Length, "Each build must measure its preedit text.")
        AssertTrue(box.font_size > first_size, "A taller caret did not increase the preedit font size.")
        AssertEqual(box.content_height, box.font_size, "The preedit must scale to the current inner height.")

        new_font_style := configured_style.With(Map("preedit_font_face", "Consolas"))
        box.UpdateStyle(new_font_style)
        box.Build(preedit, 100, 200, 2, 32)
        AssertEqual(2, metrics_probe.calibrations.Length, "Changing the preedit font must recalibrate it.")
        AssertEqual("Consolas", metrics_probe.calibrations[2].face, "Calibration used the previous font.")

        box.UpdateStyle(new_font_style.With(Map("font_point", 18)))
        metrics_probe.calibration_height := 0
        AssertThrows(box.Build.Bind(box, preedit, 100, 200, 2, 32), "Invalid calibration must still fail.")
        metrics_probe.calibration_height := 20
        box.Build(preedit, 100, 200, 2, 32)
        AssertEqual(4, metrics_probe.calibrations.Length, "A failed calibration must be retried.")
        AssertEqual(30, metrics_probe.calibrations[4].size, "Calibration must use the DPI-adjusted base font size.")
    } finally {
        box.Dispose()
    }
}

TestFloatingPreeditWithoutCandidates(style) {
    local candidate_box := CandidateBox(style.With(Map("floating_preedit", true)))
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height
    presentation.candidates := []
    try {
        candidate_box.BuildFloatingPresentation(presentation, 100, 200, 2, 24, &width, &height)
        candidate_box.Show(102, 228)
        AssertTrue(candidate_box.floating_preedit.visible, "Composition-only input did not show floating preedit.")
        AssertTrue(!candidate_box.visible, "Composition-only input showed an empty candidate box.")
    } finally {
        candidate_box.Dispose()
    }
}

TestFloatingInputFrameReuse(style) {
    local render_probe := RabbitFlowRenderProbe()
    local layer_probe := RabbitCandidateLayeredWindowProbe()
    local body_probe := RabbitCandidateLayeredWindowProbe()
    local box := CandidateBox(style.With(Map("floating_preedit", true)), ReturnCandidateRenderProbe.Bind(render_probe))
    local context := CreateCandidateContext()
    local width := 0, height := 0, measured, drawn
    context.menu.num_candidates := 0
    box.layered_window := body_probe

    try {
        BuildAtCaret(100)
        box.floating_preedit.layered_window := layer_probe
        box.Show(102, 228)
        AssertTrue(box.floating_preedit.visible, "The first input frame did not show its floating preedit.")
        AssertEqual(1, layer_probe.updates.Length, "The floating preedit was not presented.")
        measured := render_probe.measurement_count
        drawn := render_probe.drawn_text.Length

        BuildAtCaret(100)
        box.Show(102, 228)
        AssertEqual(measured, render_probe.measurement_count, "The unchanged floating preedit was measured again.")
        AssertEqual(drawn, render_probe.drawn_text.Length, "The unchanged floating preedit was drawn again.")
        AssertEqual(1, layer_probe.updates.Length, "The unchanged floating preedit was presented again.")

        BuildAtCaret(130)
        box.Show(132, 228)
        AssertEqual(2, layer_probe.updates.Length, "Moving the caret did not update the floating preedit.")
        AssertEqual(132, layer_probe.updates[-1].x, "The floating preedit did not follow the moved caret.")
        AssertTrue(!box.visible, "The composition-only frame showed an empty candidate box.")
        AssertEqual(0, body_probe.updates.Length, "The composition-only frame was presented in the candidate window.")
    } finally {
        box.Dispose()
    }

    BuildAtCaret(caret_x) {
        local presentation := RabbitCandidatePresentation(context, "{}")
        local caret := {caret_x: caret_x, caret_y: 200, caret_w: 2, caret_h: 24}
        box.BuildInputPresentation(presentation, &width, &height, 0, caret)
    }
}

TestFloatingPreeditFallback(style) {
    local candidate_box := CandidateBox(style.With(Map("floating_preedit", true)))
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height
    try {
        candidate_box.BuildFloatingPresentation(presentation, 100, 200, 0, 0, &width, &height)
        AssertTrue(!candidate_box.floating_preedit_failed, "An invalid caret disabled floating preedit permanently.")
        AssertTrue(!candidate_box.floating_preedit_active, "An invalid caret retained the floating layout.")
        AssertTrue(
            candidate_box.preeditLayout.segments.Length > 0,
            "An invalid caret did not restore docked preedit text."
        )
        AssertEqual(
            200,
            candidate_box.GetPopupAnchorBottom(200),
            "An inactive floating preedit changed the candidate anchor."
        )
    } finally {
        candidate_box.Dispose()
    }
}

TestModernVerticalTextCandidateLayout(style) {
    local candidate_box := CandidateBox(style.With(Map(
        "layout_type", "vertical_text",
        "min_width", 1000,
        "min_height", 400,
        "margin_x", 11,
        "margin_y", 13,
        "candidate_padding_x", 3,
        "candidate_padding_y", 4,
        "candidate_spacing", 7
    )))
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height

    try {
        candidate_box.BuildPresentation(presentation, &width, &height)
        AssertEqual("vertical_text", candidate_box.layoutType, "The vertical text layout fell back to stacked.")
        AssertTrue(width < 1000, "Vertical text was constrained by stacked minimum width.")
        AssertEqual(400, height, "Vertical text did not honor its minimum height.")
        AssertTrue(
            candidate_box.candidatesLayout.rows[1].x > candidate_box.candidatesLayout.rows[2].x,
            "Vertical text candidates were not ordered from right to left."
        )
        AssertEqual(
            candidate_box.candidateSpacing,
            candidate_box.candidatesLayout.rows[1].x
                - candidate_box.candidatesLayout.rows[2].x
                - candidate_box.candidatesLayout.rows[2].w,
            "Vertical text candidate columns did not use candidate spacing."
        )
        AssertEqual(
            candidate_box.candidatePaddingX * 2,
            candidate_box.candidatesLayout.rows[1].w - Max(
                candidate_box.candidatesLayout.labels[1].w,
                candidate_box.candidatesLayout.cands[1].w,
                candidate_box.candidatesLayout.comments[1].w
            ),
            "Vertical text did not apply horizontal candidate padding."
        )
        AssertEqual(
            candidate_box.candidatePaddingY,
            candidate_box.candidatesLayout.labels[1].y - candidate_box.candidatesLayout.rows[1].y,
            "Vertical text did not apply vertical candidate padding."
        )
        AssertTrue(
            candidate_box.candidatesLayout.labels[1].y < candidate_box.candidatesLayout.cands[1].y,
            "A vertical text candidate did not place its label above the text."
        )
        AssertTrue(
            candidate_box.preeditLayout.left > candidate_box.candidatesLayout.rows[1].x,
            "The vertical preedit column was not placed to the right of the candidates."
        )
        AssertEqual(
            height - candidate_box.borderWidth - candidate_box.marginY - candidate_box.candidatePaddingY,
            candidate_box.candidatesLayout.comments[1].y + candidate_box.candidatesLayout.comments[1].h,
            "Vertical text comments were not aligned with the content bottom."
        )
        AssertEqual(
            height - candidate_box.borderWidth - candidate_box.marginY,
            candidate_box.candidatesLayout.rows[1].y + candidate_box.candidatesLayout.rows[1].h,
            "The selected vertical text column did not cover its bottom-aligned comment."
        )
        candidate_box.Show(100, 100)
        candidate_box.Hide()
    } finally {
        candidate_box.Dispose()
    }
}

TestModernVerticalTextLeftToRightCandidateLayout(style) {
    local candidate_box := CandidateBox(style.With(Map(
        "layout_type", "vertical_text",
        "vertical_text_left_to_right", true
    )))
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height

    try {
        candidate_box.BuildPresentation(presentation, &width, &height)
        AssertTrue(
            candidate_box.candidatesLayout.rows[1].x < candidate_box.candidatesLayout.rows[2].x,
            "Left-to-right vertical text candidates were not ordered from left to right."
        )
        AssertTrue(
            candidate_box.preeditLayout.left < candidate_box.candidatesLayout.rows[1].x,
            "The left-to-right vertical preedit column was not placed to the left of the candidates."
        )
        candidate_box.Show(100, 100)
        candidate_box.Hide()
    } finally {
        candidate_box.Dispose()
    }
}

TestHorizontalPreeditTextDraw(style) {
    local candidate_box := CandidateBox(style)
    local draw_probe := RabbitDrawTextProbe()
    local layout := { text: "preedit", x: 10, y: 20, w: 30, h: 40 }

    try {
        candidate_box.d2d := draw_probe
        candidate_box.DrawLayoutText(layout, candidate_box.mainFont, 0xff000000)
        AssertEqual(6, draw_probe.args.Length, "Horizontal preedit text was constrained to its measured bounds.")
        AssertEqual("preedit", draw_probe.args[1], "The horizontal preedit text changed before drawing.")
        candidate_box.layoutType := "vertical_text"
        candidate_box.DrawLayoutText(layout, candidate_box.mainFont, 0xff000000)
        AssertEqual("DrawTextWithLayout", draw_probe.method, "Vertical preedit text did not use a DirectWrite layout.")
        AssertEqual(9, draw_probe.args.Length, "Vertical preedit text did not receive a drawing rectangle.")
        AssertEqual(
            layout.h + candidate_box.mainFont.size,
            draw_probe.args[8],
            "Vertical preedit text did not reserve enough height to avoid wrapping."
        )
    } finally {
        candidate_box.Dispose()
    }
}

TestModernPreeditFont(style) {
    local candidate_box := CandidateBox(style.With(Map(
        "font_face", "Arial",
        "preedit_font_face", "Segoe UI"
    )), RabbitTextMetricsProbe)
    local metrics_probe := candidate_box.d2d
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")

    try {
        candidate_box.BuildPreeditLayout(presentation, 0, 0)
        candidate_box.BuildVerticalPreeditLayout(presentation, 0, 0)
        AssertTrue(metrics_probe.font_faces.Length > 0, "Preedit layout did not measure any text.")
        for font_face in metrics_probe.font_faces {
            AssertEqual("Segoe UI", font_face, "Preedit layout used the candidate font.")
        }
    } finally {
        candidate_box.Dispose()
    }
}

TestFloatingPreeditStyle(style) {
    local configured_style := style.With(Map(
        "floating_preedit", true,
        "preedit_font_face", "Segoe UI",
        "preedit_back_color", 0xff123456,
        "floating_preedit_hilited_back_color", 0xff654321
    ))
    local candidate_box := CandidateBox(configured_style, RabbitTextMetricsProbe)
    local presentation := RabbitCandidatePresentation(CreateCandidateContext(), "{}")
    local width, height

    try {
        candidate_box.BuildFloatingPresentation(presentation, 100, 200, 2, 24, &width, &height)
        AssertTrue(candidate_box.floating_preedit_active, "The floating preedit style probe did not build.")
        AssertEqual(
            "Segoe UI",
            candidate_box.floating_preedit.font_face,
            "Floating preedit did not use the independent preedit font."
        )
        AssertEqual(
            0xff123456,
            candidate_box.floating_preedit.background_color,
            "Floating preedit did not use the preedit background."
        )
        AssertEqual(
            0xff654321,
            candidate_box.floating_preedit.highlighted_background_color,
            "Floating preedit did not use its resolved highlighted background."
        )
        AssertEqual(style.back_color, candidate_box.backgroundColor, "Candidate background used preedit color.")
        AssertEqual(style.hilited_back_color, candidate_box.hlBgColor, "Candidate highlight used preedit color.")
    } finally {
        candidate_box.Dispose()
    }
}

TestFloatingPreeditFrameStyle(style) {
    local configured_style := style.With(Map(
        "floating_preedit", true,
        "preedit_border_width", 1,
        "preedit_border_color", 0xff123456,
        "preedit_corner_radius", 4,
        "preedit_round_corner", 2,
        "preedit_margin_x", 3,
        "preedit_margin_y", 2
    ))
    local candidate_box := CandidateBox(configured_style, RabbitTextMetricsProbe)
    local context := CreateCandidateContext()
    context.composition.sel_start := 1
    context.composition.sel_end := 3
    local presentation := RabbitCandidatePresentation(context, "{}")
    local width, height

    try {
        candidate_box.BuildFloatingPresentation(presentation, 100, 200, 2, 24, &width, &height)
        AssertEqual(1, candidate_box.floating_preedit.draw_border_width,
            "Floating preedit did not use its border width.")
        AssertEqual(0xff123456, candidate_box.floating_preedit.border_color,
            "Floating preedit did not use its border color.")
        AssertEqual(4, candidate_box.floating_preedit.draw_corner_radius,
            "Floating preedit did not use its outer corner radius.")
        AssertEqual(2, candidate_box.floating_preedit.draw_highlighted_corner_radius,
            "Floating preedit did not use its highlighted corner radius.")
        AssertEqual(4, candidate_box.floating_preedit.content_x,
            "Floating preedit did not apply its horizontal margin.")
        AssertEqual(3, candidate_box.floating_preedit.content_y,
            "Floating preedit did not apply its vertical margin.")
        AssertEqual(18, candidate_box.floating_preedit.content_height,
            "Floating preedit did not reserve its vertical margin.")
        AssertEqual(
            candidate_box.floating_preedit.box_width - 2 - 6,
            candidate_box.floating_preedit.content_width,
            "Floating preedit did not reserve its horizontal margin."
        )
    } finally {
        candidate_box.Dispose()
    }
}

class RabbitDrawTextProbe {
    DrawText(args*) {
        this.args := args
        this.method := "DrawText"
    }

    DrawTextWithLayout(args*) {
        this.args := args
        this.method := "DrawTextWithLayout"
    }
}

class RabbitTextMetricsProbe {
    font_faces := []

    SetRenderTarget(parameters*) {
    }

    GetDesktopDpiScale() {
        return 1
    }

    GetMetrics(text, font_face, font_size, options*) {
        this.font_faces.Push(font_face)
        return { w: StrLen(text) * font_size, h: font_size }
    }
}

class RabbitFloatingPreeditMetricsProbe extends RabbitTextMetricsProbe {
    calibrations := []
    calibration_height := 20

    GetDesktopDpiScale() {
        return 1.25
    }

    GetMetrics(text, font_face, font_size, options*) {
        if text == RabbitFloatingPreedit.FONT_HEIGHT_CALIBRATION_TEXT {
            this.calibrations.Push({face: font_face, size: font_size})
            return {w: 20, h: this.calibration_height}
        }
        return super.GetMetrics(text, font_face, font_size, options*)
    }
}

class RabbitCandidateRenderProbe {
    __New() {
        this.fill_calls := []
        this.ID2D1RenderTarget := RabbitCandidateRenderTargetProbe()
    }

    GetDesktopDpiScale() {
        return 1
    }

    SetRenderTarget(parameters*) {
    }

    BeginDraw() {
    }

    EndDraw() {
    }

    PushAxisAlignedClip(parameters*) {
    }

    PopAxisAlignedClip() {
    }

    FillRoundedRectangle(x, y, width, height, radius_x, radius_y, color) {
        this.fill_calls.Push({ x: x, y: y, width: width, height: height, color: color })
    }

    DrawText(parameters*) {
    }

    DrawTextWithLayout(parameters*) {
    }
}

class RabbitFlowRenderProbe extends RabbitCandidateRenderProbe {
    measurements := Map()
    measurement_count := 0
    on_next_measure := 0
    drawn_text := []

    GetMetrics(text, parameters*) {
        local callback
        if (callback := this.on_next_measure) {
            this.on_next_measure := 0
            callback.Call()
        }
        this.measurement_count++
        this.measurements[text] := this.measurements.Get(text, 0) + 1
        return {w: StrLen(text) * 10, h: 10}
    }

    DrawText(text, parameters*) {
        this.drawn_text.Push(text)
    }
}

class RabbitCandidateRenderTargetProbe {
    GetWICBitmap() {
        return 1
    }
}

class RabbitCandidateLayeredWindowProbe {
    updates := []
    fail_next_update := false

    Update(bitmap, width, height, x, y, source_y := 0, opacity := 255) {
        if this.fail_next_update {
            this.fail_next_update := false
            throw Error("Injected layered window update failure.")
        }
        this.updates.Push({x: x, y: y})
    }
}

class RabbitGoldenDirect2D extends Direct2D {
    ; Golden dimensions use a 96-DPI font baseline regardless of the desktop scaling setting.
    GetDesktopDpiScale() {
        return 1
    }
}

class RabbitFailingModernCandidateBox extends CandidateBox {
    static dispose_calls := 0

    Dispose() {
        if !this.disposed {
            RabbitFailingModernCandidateBox.dispose_calls++
        }
        super.Dispose()
    }
}
