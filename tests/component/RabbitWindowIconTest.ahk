/*
 * Copyright (c) 2023 - 2026 Xuesong Peng <pengxuesong.cn@gmail.com>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#Requires AutoHotkey v2.0
#SingleInstance Off

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitAbout.ahk
#Include ..\..\Lib\RabbitSettingsWindow.ahk

RunTest("settings and about retain the main icon across tray changes", TestWindowIcons)
ExitApp()

TestWindowIcons() {
    local icon_dir := A_ScriptDir . "\..\..\Lib\"
    local original_file := A_IconFile, original_number := A_IconNumber
    local windows := [], index, file_name, window, tray_file, tray_number
    try {
        for index, file_name in ["rabbit-ascii.ico", "rabbit-alt.ico", "rabbit-ascii.ico"] {
            TraySetIcon(icon_dir . file_name)
            tray_file := A_IconFile
            tray_number := A_IconNumber
            if index = 1 {
                windows.Push(RabbitSettingsWindow())
            } else if index = 2 {
                windows.Push(RabbitAboutDialog())
            }
            for window in windows {
                AssertWindowIcon(window, 0, icon_dir . "rabbit.ico") ; ICON_SMALL
                AssertWindowIcon(window, 1, icon_dir . "rabbit.ico") ; ICON_BIG
            }
            AssertEqual(tray_file, A_IconFile, "Opening the window changed the tray icon file.")
            AssertEqual(tray_number, A_IconNumber, "Opening the window changed the tray icon index.")
        }
    } finally {
        for window in windows {
            window.Dispose()
        }
        if original_file {
            TraySetIcon(original_file, original_number)
        } else {
            TraySetIcon("*")
        }
    }
}

AssertWindowIcon(window, kind, main_icon_path) {
    local icon := DllCall("user32\SendMessageW", "Ptr", window.Hwnd, "UInt", 0x007F, "Ptr", kind, "Ptr", 0, "Ptr")
    local label := Type(window) . (kind ? " large icon" : " small icon")
    AssertTrue(icon, label . " is missing.")
    local width, height
    local actual := ReadWindowIconPixels(icon, &width, &height)
    local reference := DllCall("user32\LoadImageW", "Ptr", 0, "WStr", main_icon_path, "UInt", 1,
        "Int", width, "Int", height, "UInt", 0x0010, "Ptr") ; IMAGE_ICON, LR_LOADFROMFILE
    AssertTrue(reference, "Could not load the reference Rabbit icon.")
    try {
        local expected := ReadWindowIconPixels(reference, &width, &height)
        AssertEqual(expected.Size, actual.Size, label . " has the wrong bitmap size.")
        AssertEqual(0, DllCall("msvcrt\memcmp", "Ptr", actual, "Ptr", expected, "UPtr", expected.Size, "CDecl Int"),
            label . " does not match rabbit.ico.")
    } finally {
        DllCall("user32\DestroyIcon", "Ptr", reference)
    }
}

ReadWindowIconPixels(icon, &width, &height) {
    local bitmap_offset := A_PtrSize = 8 ? 16 : 12
    local info := Buffer(bitmap_offset + 2 * A_PtrSize, 0)
    if !DllCall("user32\GetIconInfo", "Ptr", icon, "Ptr", info) {
        throw OSError(A_LastError, "GetIconInfo")
    }
    local mask := NumGet(info, bitmap_offset, "Ptr")
    local color := NumGet(info, bitmap_offset + A_PtrSize, "Ptr")
    try {
        local bitmap := Buffer(A_PtrSize = 8 ? 32 : 24, 0)
        AssertTrue(DllCall("gdi32\GetObjectW", "Ptr", color, "Int", bitmap.Size, "Ptr", bitmap),
            "The window icon has no color bitmap.")
        width := NumGet(bitmap, 4, "Int")
        height := NumGet(bitmap, 8, "Int")
        local pixels := Buffer(NumGet(bitmap, 12, "Int") * height)
        AssertEqual(pixels.Size, DllCall("gdi32\GetBitmapBits", "Ptr", color, "Int", pixels.Size, "Ptr", pixels),
            "Could not read all window icon pixels.")
        return pixels
    } finally {
        DllCall("gdi32\DeleteObject", "Ptr", color)
        DllCall("gdi32\DeleteObject", "Ptr", mask)
    }
}
