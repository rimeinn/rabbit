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

#Include RabbitFontSpec.ahk
#Include Direct2D/Direct2D.ahk
#Include RabbitShadowRenderer.ahk

class RabbitDirect2D extends Direct2D {
    shadow_renderer := 0
    static FONT_SPEC_CACHE_LIMIT := 32
    static factory_pool := { factory: 0, users: 0 }
    factory_owner := 0

    DrawShadow(rect, corner, style, color) {
        if !RabbitShadowRenderer.Enabled(style, color) {
            return
        }
        if !this.shadow_renderer {
            this.shadow_renderer := RabbitShadowRenderer()
        }
        this.shadow_renderer.Draw(this, rect, corner, style, color)
    }

    ReleaseRenderTargetResources() {
        this.shadow_renderer := 0
        super.ReleaseRenderTargetResources()
    }

    static INVALID_FALLBACK_FAMILY := "_RabbitInvalidFallbackFont_"

    __New(target?) {
        this.font_specs := Map()
        if IsSet(target) {
            super.__New(target)
        } else {
            super.__New()
        }
    }

    CreateD2DFactory() {
        ; Targets and their cached resources remain private to each renderer.
        if this.factory_owner {
            return this.factory_owner.factory
        }
        local pool := RabbitDirect2D.factory_pool
        local previous_critical := Critical()
        try {
            if !pool.factory {
                pool.factory := super.CreateD2DFactory()
            }
            pool.users += 1
            this.factory_owner := pool
            return pool.factory
        } finally {
            Critical(previous_critical)
        }
    }

    __Delete() {
        ; Only count successful acquisitions. The base still owns a reference during teardown.
        if this.factory_owner {
            local previous_critical := Critical()
            try {
                this.factory_owner.users -= 1
                if !this.factory_owner.users {
                    this.factory_owner.factory := 0
                }
            } finally {
                Critical(previous_critical)
            }
        }
        super.__Delete()
    }

    GetSavedOrCreateTextFormat(
        font_name,
        font_size,
        font_weight := 400,
        font_style := 0,
        horizon_align := 0,
        vertical_align := 0,
        reading_direction := 0,
        flow_direction := 0
    ) {
        local spec := this.GetFontSpec(font_name)
        local resolved_weight := spec.has_weight ? spec.font_weight : font_weight
        local resolved_style := spec.has_style ? spec.font_style : font_style
        local base_family := spec.requires_custom_fallback
            ? RabbitDirect2D.INVALID_FALLBACK_FAMILY
            : spec.entries[1].family
        return super.GetSavedOrCreateTextFormat(
            base_family,
            font_size,
            resolved_weight,
            resolved_style,
            horizon_align,
            vertical_align,
            reading_direction,
            flow_direction,
            spec.requires_custom_fallback ? spec.entries : 0,
            spec.source
        )
    }

    GetFontSpec(font_name) {
        local key := String(font_name)
        if !this.font_specs.Has(key) {
            local spec := RabbitFontSpec.Parse(key)
            if this.font_specs.Count >= RabbitDirect2D.FONT_SPEC_CACHE_LIMIT {
                this.font_specs.Clear()
            }
            this.font_specs[key] := spec
        }
        return this.font_specs[key]
    }
}
