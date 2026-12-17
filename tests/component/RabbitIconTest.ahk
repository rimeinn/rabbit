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
#Include ..\..\Lib\RabbitIcon.ahk

RunTest("status icon selects the closest ICO size without upscaling", TestIconPreferredSize.Bind())
RunTest("status icon creates a Direct2D bitmap from the selected ICO frame", TestIconBitmapCreation.Bind())

TestIconPreferredSize() {
    local sizes := [16, 20, 24, 28, 32, 40, 48, 64, 96, 128, 256]
    local name, icon_path, previous_size, expected_size, target_size, selected_size, label

    for name in ["rabbit", "rabbit-ascii", "rabbit-alt"] {
        icon_path := A_ScriptDir . "\..\..\Lib\" . name . ".ico"
        previous_size := 0
        for expected_size in sizes {
            for target_size in [previous_size + 1, expected_size] {
                label := name . ".ico at " . target_size . " px"
                selected_size := RabbitIcon.GetPreferredSize(icon_path, target_size)
                AssertTrue(!!selected_size, label . " has no usable ICO frame.")
                AssertEqual(expected_size, selected_size.width, label . " selected the wrong ICO frame.")
                AssertEqual(expected_size, selected_size.height, label . " selected a non-square ICO frame.")
            }
            previous_size := expected_size
        }
    }
}

TestIconBitmapCreation() {
    local icon_path := A_ScriptDir . "\..\..\Lib\rabbit.ico"
    local d2d := Direct2D()
    local bitmap := 0

    try {
        ; A WIC target is a memory bitmap; it does not create or show a GUI window.
        d2d.SetRenderTarget("wic", 24, 24)
        bitmap := RabbitIcon.GetSavedOrCreateBitmap(d2d, icon_path, 19)
        AssertTrue(!!bitmap, "The selected ICO frame did not become a Direct2D bitmap.")
    } finally {
        d2d := 0
    }
}
