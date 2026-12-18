/*
 * Copyright (c) 2023 - 2026 Xuesong Peng <pengxuesong.cn@gmail.com>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#Requires AutoHotkey v2.0
#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitDirect2D.ahk

RunTest("Rabbit renderers share the factory but retain independent WIC targets", TestSharedFactory)
RunTest("failed renderer construction balances the factory lifetime", TestFailedRenderer)

TestSharedFactory() {
    local first := RabbitDirect2D(), second := RabbitDirect2D(), standalone := Direct2D()
    local pool := RabbitDirect2D.factory_pool
    local factory := first.ID2D1Factory
    AssertTrue(factory == second.ID2D1Factory, "The two Rabbit renderers created different factories.")
    AssertTrue(factory == first.CreateD2DFactory(), "A renderer acquired a different factory twice.")
    AssertTrue(factory !== standalone.ID2D1Factory, "The base renderer joined the Rabbit factory pool.")
    first.SetRenderTarget("wic", 8, 8)
    second.SetRenderTarget("wic", 8, 8)
    AssertTrue(first.ID2D1RenderTarget !== second.ID2D1RenderTarget, "The WIC target was shared.")
    AssertTrue(first.GetSavedOrCreateSolidBrush(0xff2277cc) != second.GetSavedOrCreateSolidBrush(0xff2277cc),
        "A target-specific brush was shared.")
    first.ResizeWicRenderTarget(16, 16)
    AssertEqual(1, second.solidBrushes.Count, "Resizing a peer cleared the surviving brush.")
    first := 0
    AssertTrue(pool.factory == factory, "Destroying one renderer evicted a live factory.")
    AssertFactoryFrame(second)
    second := 0
    AssertTrue(!pool.factory, "The last renderer left its factory in the pool.")

    ; Keep the old wrapper alive in this test so its address cannot be reused.
    first := RabbitDirect2D()
    AssertTrue(first.ID2D1Factory !== factory, "A new runtime inherited the old factory.")
    first := 0
    AssertTrue(!pool.factory, "The replacement renderer left a factory behind.")
}

AssertFactoryFrame(renderer) {
    local pixels := Buffer(8 * 8 * 4), result
    renderer.BeginDraw()
    try {
        renderer.FillRectangle(0, 0, 8, 8, 0xff2277cc)
    } finally {
        result := renderer.EndDraw()
    }
    AssertEqual(0, result, "Drawing failed after releasing another renderer.")
    ComCall(7, renderer.ID2D1RenderTarget.GetWICBitmap(), "ptr", 0, "uint", 8 * 4, "uint", pixels.Size, "ptr", pixels)
    AssertEqual(0xff2277cc, NumGet(pixels, 0, "uint"), "The surviving target lost its brush.")
}

TestFailedRenderer() {
    local pool := RabbitDirect2D.factory_pool, renderer := RabbitDirect2D()
    AssertThrows(() => RabbitFailedFactory(), "A failed factory should abort construction.")
    AssertThrows(() => RabbitFailedTarget("dc"), "A failed target should abort construction.")
    AssertTrue(pool.factory == renderer.ID2D1Factory, "Failed construction removed a live renderer's factory.")
    renderer := 0
    AssertTrue(!pool.factory, "Failed construction leaked a factory reference.")
    AssertThrows(() => RabbitFailedTarget("dc"), "The first target failure should abort construction.")
    AssertTrue(!pool.factory, "Failed first construction left its factory in the pool.")
}

class RabbitFailedFactory extends RabbitDirect2D {
    CreateD2DFactory() {
        throw Error("Injected failure before acquiring the factory.")
    }
}

class RabbitFailedTarget extends RabbitDirect2D {
    SetRenderTarget(*) {
        throw Error("Injected failure after acquiring the factory.")
    }
}
