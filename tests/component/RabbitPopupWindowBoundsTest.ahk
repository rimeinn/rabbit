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

RunTest("visible window bounds can be queried", TestVisibleWindowBounds.Bind())

TestVisibleWindowBounds() {
    local test_window := Gui("-DPIScale")
    try {
        test_window.Show("NA x-32000 y-32000 w200 h100")
        local bounds := RabbitPopupPlacement.GetVisibleWindowBounds(test_window.Hwnd)
        AssertTrue(IsObject(bounds), "The visible-window query did not return a rectangle.")
        AssertTrue(bounds.right > bounds.left, "The visible-window rectangle had no width.")
        AssertTrue(bounds.bottom > bounds.top, "The visible-window rectangle had no height.")
    } finally {
        test_window.Destroy()
    }
}
