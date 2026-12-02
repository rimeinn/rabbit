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

class RabbitLocaleCatalog {
    static Parse(source, path, source_order := 0) {
        local result := Map(), section := "", line, match, key
        result.CaseSense := "On"
        for line in StrSplit(source, "`n", "`r") {
            line := Trim(line)
            if !line || SubStr(line, 1, 1) = ";" {
                continue
            }
            if RegExMatch(line, "^\[([a-zA-Z0-9_]+)\]$", &match) {
                section := match[1]
            } else if section && RegExMatch(line, "^([a-zA-Z0-9_]+)=(.*)$", &match) {
                key := section . "." . match[1]
                if result.Has(key) {
                    throw Error("Duplicate translation key: " . key, , path)
                }
                result[key] := this.Decode(match[2])
                if source_order {
                    ; Map enumeration sorts its keys. The fallback generator preserves the INI source order.
                    source_order.Push(key)
                }
            } else {
                throw Error("Invalid translation line: " . line, , path)
            }
        }
        return result
    }

    static Decode(value) {
        local result := "", index := 1, char, escaped
        while index <= StrLen(value) {
            char := SubStr(value, index++, 1)
            if char = "\" && index <= StrLen(value) {
                escaped := SubStr(value, index++, 1)
                switch escaped {
                    case "n": result .= "`n"
                    case "r": result .= "`r"
                    case "\": result .= "\"
                    default: throw Error("Unknown translation escape: \" . escaped)
                }
            } else {
                result .= char
            }
        }
        return result
    }
}
