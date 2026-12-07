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

#Requires AutoHotkey v2.0
#SingleInstance Off
#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitConfigValue.ahk

RunTest("config reads preserve map keys and skip missing list items", TestNestedConfigRead.Bind())
RunTest("recursive config failures release every acquired handle once", TestConfigReadFailure.Bind())

TestNestedConfigRead() {
    local api := RabbitConfigReadProbe(), value
    AssertTrue(RabbitConfigValue.Read(api, "root", "field", &value), "The nested map was unreadable.")
    AssertTrue(value is Map && value.Count = 1 && value.Has("items"), "The map lost its key or kept a missing item.")
    local items := value["items"]
    AssertTrue(items is Array && items.Length = 2 && items[1] = "first" && items[2] = "last",
        "Missing or unreadable list items displaced valid entries.")
    AssertEqual("close:first close:unknown close:last end:list close:rows end:map ", api.released,
        "The reader released the wrong handles or closed the borrowed root.")
}

TestConfigReadFailure() {
    local api := RabbitConfigReadProbe(), value, message := ""
    api.fail_at := "first"
    try {
        RabbitConfigValue.Read(api, "root", "field", &value)
    } catch as err {
        message := err.Message
    }
    AssertEqual("Injected scalar read failure.", message, "The recursive error did not reach the caller.")
    AssertEqual("close:first end:list close:rows end:map ", api.released, "The failed read leaked or reused a handle.")
}

class RabbitConfigReadProbe {
    released := ""
    fail_at := ""

    config_begin_map(config, path) {
        return config = "root" && path = "field" ? {name: "map", paths: ["missing", "rows"], index: 0} : 0
    }

    config_begin_list(config, path) {
        if config = "root" {
            throw Error("The list probe ran despite a matching map.")
        }
        return config = "rows" && path = "/"
            ? {name: "list", paths: ["first", "missing", "unknown", "last"], index: 0} : 0
    }

    config_next(iter) {
        iter.index += 1
        if iter.index > iter.paths.Length {
            return false
        }
        iter.path := iter.paths[iter.index]
        if iter.name = "map" {
            iter.key := iter.path = "rows" ? "items" : "absent"
        }
        return true
    }

    config_get_item(config, path) => path = "missing" ? 0 : path

    config_test_get_string(config, path, &value) {
        if config = this.fail_at {
            throw Error("Injected scalar read failure.")
        }
        if path != "/" || config = "unknown" {
            return false
        }
        value := config
        return true
    }

    config_test_get_int(*) => false
    config_test_get_double(*) => false
    config_test_get_bool(*) => false
    config_close(item) => this.released .= "close:" . item . " "
    config_end(iter) => this.released .= "end:" . iter.name . " "
}
