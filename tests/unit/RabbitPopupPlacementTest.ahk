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
#Include ..\..\Lib\RabbitPopupPlacement.ahk

RunTest("popup placement below caret", TestPlacementBelowCaret.Bind())
RunTest("popup placement clears lower floating content", TestPlacementClearsLowerFloatingContent.Bind())
RunTest("popup placement keeps the lower caret edge", TestPlacementKeepsLowerCaretEdge.Bind())
RunTest("popup placement flips above caret", TestPlacementFlipsAboveCaret.Bind())
RunTest("popup placement accounts for floating content when flipping", TestPlacementFloatingContentFlips.Bind())
RunTest("popup placement clamps horizontal edges", TestPlacementClampsHorizontalEdges.Bind())
RunTest("popup placement clamps mouse fallback", TestPlacementClampsMouseFallback.Bind())
RunTest("Start popup placement uses the nearest left edge", TestStartPlacementUsesNearestLeftEdge.Bind())
RunTest("Start popup placement uses the nearest right edge", TestStartPlacementUsesNearestRightEdge.Bind())
RunTest("Start popup placement uses the nearest top edge", TestStartPlacementUsesNearestTopEdge.Bind())
RunTest("Start popup placement uses the nearest bottom edge", TestStartPlacementUsesNearestBottomEdge.Bind())
RunTest("Start popup top distance includes caret height", TestStartTopDistanceIncludesCaretHeight.Bind())
RunTest("Start popup skips a nearest edge without space", TestStartPlacementSkipsUnavailableEdge.Bind())
RunTest("Start popup side placement grows upward near the bottom", TestStartSidePlacementGrowsUpward.Bind())
RunTest("Start popup ignores a caret outside the menu", TestStartPlacementIgnoresOutsideCaret.Bind())
RunTest("Start popup rejects a full-work-area host", TestStartPlacementRejectsFullWorkAreaHost.Bind())
RunTest("Start anchor queries the caret only for a usable surface", TestActiveStartMenuAnchor.Bind())
RunTest("Start popups follow the mobile companion as it toggles", TestStartCompanionToggle.Bind())
RunTest("Start popups skip a crowded companion side", TestStartCompanionSkipsCrowdedSide.Bind())
RunTest("Start ignores unrelated windows and full-area hosts", TestStartCompanionRejection.Bind())

TestStartCompanionToggle() {
    local probe := RabbitStartCompanionProbe
    local menu := Rect(0, 987, 1073, 2100)
    local monitor_info := { work: Rect(0, 0, 3840, 2100) }
    local anchor, position, panel
    try {
        for panel in [Rect(1059, 1001, 1426, 2086), Rect(1080, 1001, 1501, 2086)] {
            probe.surface := panel
            anchor := probe.GetStartMenuBounds(0, menu, monitor_info)
            position := probe.PlaceOutsideRect(anchor, 382, 77, monitor_info)
            AssertEqual(panel.right + probe.GAP, position.x, "The popup did not clear the visible companion.")
            AssertEqual(menu.top, position.y, "The companion moved the popup vertically.")
        }
        probe.surface := 0
        anchor := probe.GetStartMenuBounds(0, menu, monitor_info)
        AssertEqual(1073, anchor.right, "A closed companion kept its space.")
    } finally {
        probe.surface := 0
    }
}

TestStartCompanionSkipsCrowdedSide() {
    local probe := RabbitStartCompanionProbe
    local menu := Rect(-1030, 30, -380, 760)
    local monitor_info := { work: Rect(-1280, 0, 0, 800) }
    local caret := { x: -400, y: 150, w: 2, h: 20 }
    local anchor, position
    try {
        probe.surface := Rect(-370, 30, -90, 760)
        anchor := probe.GetStartMenuBounds(0, menu, monitor_info)
        AssertEqual(-90, anchor.right, "The companion boundary on the left monitor was incorrect.")
        position := probe.PlaceOutsideRect(anchor, 200, 80, monitor_info, caret)
        AssertEqual("left", position.side, "The popup used the occupied right side of Start.")
        AssertEqual(caret.y, position.y, "The popup lost caret alignment on the opposite side.")
        probe.surface.right := monitor_info.work.right
        anchor := probe.GetStartMenuBounds(0, menu, monitor_info)
        AssertEqual(0, anchor.right, "A companion reaching the monitor edge was mistaken for a full-screen host.")
    } finally {
        probe.surface := 0
    }
}

TestStartCompanionRejection() {
    local probe := RabbitStartCompanionProbe
    local menu := Rect(0, 100, 800, 900)
    local monitor_info := { work: Rect(0, 0, 1600, 900) }
    local surface
    try {
        for surface in [monitor_info.work, Rect(810, 300, 1100, 700), Rect(810, 100, 1100, 650)] {
            probe.surface := surface
            AssertTrue(probe.GetStartMenuBounds(0, menu, monitor_info) == menu,
                "A full-screen host or short flyout displaced the popup.")
        }
        probe.surface := Rect(810, 100, 1100, 900)
        probe.is_start := false
        AssertTrue(probe.GetStartMenuBounds(0, menu, monitor_info) == menu,
            "An unrelated window beside Start displaced the popup.")
    } finally {
        probe.surface := 0
        probe.is_start := true
    }
}

class RabbitStartCompanionProbe extends RabbitPopupPlacement {
    static surface := 0
    static is_start := true

    static WindowAtPoint(x, y) {
        local panel := this.surface
        return panel && x >= panel.left && x < panel.right && y >= panel.top && y < panel.bottom ? 1 : 0
    }

    static IsStartCompanionHost(hwnd) {
        return this.is_start
    }
}

TestActiveStartMenuAnchor() {
    local probe := RabbitStartMenuPlacementProbe
    local monitor_info := { work: { left: -1000, top: 100, right: 0, bottom: 900 } }
    local rect := { left: -800, top: 200, right: -200, bottom: 700 }
    local caret_calls := [], found := false, anchor
    try {
        AssertTrue(!probe.GetActiveStartMenuAnchor(false, FindCaret), "An inactive Start window supplied an anchor.")
        probe.info := { monitor_info: monitor_info, anchor_rect: rect, usable: false }
        anchor := probe.GetActiveStartMenuAnchor(true, FindCaret)
        AssertTrue(anchor.mode = "top_left" && anchor.monitor_info == monitor_info
            && anchor.x = -1000 + probe.GAP && anchor.y = 100 + probe.GAP, "Invalid Start fallback position.")
        AssertEqual(0, caret_calls.Length, "An absent or unusable Start surface queried the caret.")
        probe.info.usable := true
        anchor := probe.GetActiveStartMenuAnchor(false, FindCaret)
        AssertTrue(anchor.mode = "start_menu" && anchor.anchor_rect == rect && anchor.monitor_info == monitor_info
            && !anchor.caret, "A missing caret discarded the visible Start anchor.")
        found := true
        anchor := probe.GetActiveStartMenuAnchor(true, FindCaret)
        AssertTrue(anchor.caret.x = -700 && anchor.caret.y = 250 && anchor.caret.w = 2 && anchor.caret.h = 20,
            "The Start anchor lost caret coordinates.")
        AssertTrue(caret_calls.Length = 2 && !caret_calls[1] && caret_calls[2], "The caret hook option changed.")
    } finally {
        probe.info := 0
    }

    FindCaret(&x, &y, &w, &h, use_caret_hook) {
        caret_calls.Push(use_caret_hook)
        x := -700
        y := 250
        w := 2
        h := 20
        return found
    }
}

class RabbitStartMenuPlacementProbe extends RabbitPopupPlacement {
    static info := 0

    static GetActiveStartMenuInfo() {
        return this.info
    }
}

TestPlacementBelowCaret() {
    local position := RabbitPopupPlacement.PlaceBelowCaret(120, 200, 3, 20, 140, 50, TestWorkArea())
    AssertEqual(123, position.x, "The popup did not align with the caret edge.")
    AssertEqual(224, position.y, "The popup did not appear below the caret.")
    AssertTrue(!position.above, "A below-caret popup incorrectly requested a bottom animation anchor.")
}

TestPlacementClearsLowerFloatingContent() {
    local position := RabbitPopupPlacement.PlaceBelowCaret(120, 200, 3, 13, 140, 50, TestWorkArea(), 220)
    AssertEqual(224, position.y, "The popup overlapped floating content below a short caret.")
    AssertTrue(!position.above, "A popup with enough lower space incorrectly flipped above the caret.")
}

TestPlacementKeepsLowerCaretEdge() {
    local position := RabbitPopupPlacement.PlaceBelowCaret(120, 200, 3, 20, 140, 50, TestWorkArea(), 213)
    AssertEqual(224, position.y, "Floating content moved the popup above the lower caret edge.")
    AssertTrue(!position.above, "A popup with enough lower space incorrectly flipped above the caret.")
}

TestPlacementFlipsAboveCaret() {
    local position := RabbitPopupPlacement.PlaceBelowCaret(120, 560, 3, 20, 140, 50, TestWorkArea())
    AssertEqual(506, position.y, "The popup did not move above a bottom-edge caret.")
    AssertTrue(position.above, "An above-caret popup did not request a bottom animation anchor.")
}

TestPlacementFloatingContentFlips() {
    local monitor_info := { work: { left: 0, top: 0, right: 1000, bottom: 290 } }
    local position := RabbitPopupPlacement.PlaceBelowCaret(120, 200, 3, 13, 140, 50, monitor_info, 240)
    AssertEqual(146, position.y, "The popup did not flip when floating content consumed the lower space.")
    AssertTrue(position.above, "A popup flipped by floating content did not request a bottom animation anchor.")
}

TestPlacementClampsHorizontalEdges() {
    local left := RabbitPopupPlacement.PlaceBelowCaret(0, 200, 0, 20, 140, 50, TestWorkArea())
    local right := RabbitPopupPlacement.PlaceBelowCaret(980, 200, 20, 20, 140, 50, TestWorkArea())
    AssertEqual(0, left.x, "The popup escaped the left work-area edge.")
    AssertEqual(860, right.x, "The popup escaped the right work-area edge.")
}

TestPlacementClampsMouseFallback() {
    local position := RabbitPopupPlacement.PlaceAtPoint(990, 590, 140, 50, TestWorkArea())
    AssertEqual(860, position.x, "The mouse fallback escaped the right work-area edge.")
    AssertEqual(550, position.y, "The mouse fallback escaped the bottom work-area edge.")
}

TestStartPlacementUsesNearestLeftEdge() {
    local anchor := { left: 300, top: 200, right: 700, bottom: 600 }
    local caret := { x: 320, y: 400, w: 2, h: 20 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 50, TallTestWorkArea(), caret)
    AssertEqual("left", position.side, "The popup did not use the nearest left edge of Start.")
    AssertEqual(156, position.x, "The left-side popup overlapped Start.")
    AssertEqual(400, position.y, "The left-side popup did not align with the caret.")
    AssertTrue(!position.above, "The left-side popup unexpectedly requested upward flow.")
}

TestStartPlacementUsesNearestRightEdge() {
    local anchor := { left: 300, top: 200, right: 700, bottom: 600 }
    local caret := { x: 680, y: 400, w: 2, h: 20 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 50, TallTestWorkArea(), caret)
    AssertEqual("right", position.side, "The popup did not use the nearest right edge of Start.")
    AssertEqual(704, position.x, "The right-side popup overlapped Start.")
    AssertEqual(400, position.y, "The right-side popup did not align with the caret.")
}

TestStartPlacementUsesNearestTopEdge() {
    local anchor := { left: 300, top: 200, right: 700, bottom: 600 }
    local caret := { x: 500, y: 220, w: 2, h: 20 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 50, TallTestWorkArea(), caret)
    AssertEqual("above", position.side, "The popup did not use the nearest top edge of Start.")
    AssertEqual(500, position.x, "The above-Start popup did not align with the caret.")
    AssertEqual(146, position.y, "The above-Start popup did not preserve its lower edge.")
    AssertTrue(position.above, "The above-Start popup did not request upward flow.")
}

TestStartPlacementUsesNearestBottomEdge() {
    local anchor := { left: 300, top: 200, right: 700, bottom: 600 }
    local caret := { x: 500, y: 570, w: 2, h: 20 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 50, TallTestWorkArea(), caret)
    AssertEqual("below", position.side, "The popup did not use the nearest bottom edge of Start.")
    AssertEqual(500, position.x, "The below-Start popup did not align with the caret.")
    AssertEqual(604, position.y, "The below-Start popup overlapped Start.")
    AssertTrue(!position.above, "The below-Start popup unexpectedly requested upward flow.")
}

TestStartTopDistanceIncludesCaretHeight() {
    local anchor := { left: 200, top: 100, right: 800, bottom: 500 }
    local caret := { x: 500, y: 285, w: 2, h: 50 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 50, TallTestWorkArea(), caret)
    AssertEqual("below", position.side, "The top-edge distance ignored the caret height.")
}

TestStartPlacementSkipsUnavailableEdge() {
    local anchor := { left: 200, top: 100, right: 600, bottom: 590 }
    local caret := { x: 550, y: 570, w: 2, h: 20 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 50, TestWorkArea(), caret)
    AssertEqual("right", position.side, "The popup did not use the nearest edge with enough screen space.")
}

TestStartSidePlacementGrowsUpward() {
    local anchor := { left: 200, top: 300, right: 600, bottom: 590 }
    local caret := { x: 550, y: 550, w: 2, h: 20 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 150, TestWorkArea(), caret)
    AssertEqual("right", position.side, "The bottom-edge popup left the nearest available side.")
    AssertEqual(400, position.y, "The bottom-edge popup did not align its lower edge with the caret.")
    AssertTrue(position.above, "The bottom-edge popup did not request upward flow.")
}

TestStartPlacementIgnoresOutsideCaret() {
    local anchor := { left: 200, top: 100, right: 600, bottom: 500 }
    local caret := { x: 50, y: 550, w: 2, h: 20 }
    local position := RabbitPopupPlacement.PlaceOutsideRect(anchor, 140, 50, TestWorkArea(), caret)
    AssertEqual(100, position.y, "A caret outside Start changed the popup alignment.")
}

TestStartPlacementRejectsFullWorkAreaHost() {
    local work_area := TestWorkArea()
    local anchor := { left: 0, top: 0, right: 1000, bottom: 600 }
    local visible_start := { left: 200, top: 100, right: 800, bottom: 590 }
    AssertTrue(
        RabbitPopupPlacement.IsUsableAnchorRect(visible_start, work_area),
        "A visible Start surface was rejected as an anchor."
    )
    AssertTrue(
        !RabbitPopupPlacement.IsUsableAnchorRect(anchor, work_area),
        "A full-work-area composition host was accepted as the visible Start surface."
    )
}

TestWorkArea() {
    return { work: { left: 0, top: 0, right: 1000, bottom: 600 } }
}

TallTestWorkArea() {
    return { work: { left: 0, top: 0, right: 1000, bottom: 800 } }
}
