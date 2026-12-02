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

#Include RabbitCommon.ahk
#Include RabbitDeploymentPlan.ahk
#Include RabbitI18n.ahk

class RabbitEntryOptions {
    __New() {
        this.is_deployer := false
        this.is_worker := false
        this.application_args := []
    }

    static Parse(args) {
        local options := RabbitEntryOptions()
        if !args.Length || (args[1] != "--deployer" && args[1] != "--deployer-worker") {
            options.application_args := args
            return options
        }

        options.is_deployer := args[1] = "--deployer"
        options.is_worker := args[1] = "--deployer-worker"
        Loop args.Length - 1 {
            options.application_args.Push(args[A_Index + 1])
        }
        return options
    }
}

class RabbitWorkerOptions {
    __New() {
        this.operation := ""
        this.plan := RabbitDeploymentPlan()
        this.dictionary_action := ""
        this.dictionary_name := ""
        this.path := ""
    }

    static Parse(args) {
        local argument, index := 1, options := RabbitWorkerOptions(), seen := Map()
        if !args.Length {
            throw ValueError("Missing worker operation.")
        }
        options.operation := args[1]
        if options.operation != "deploy" && options.operation != "sync"
            && options.operation != "dictionary" {
            throw ValueError("Invalid worker operation.")
        }
        index := 2
        while index <= args.Length {
            argument := args[index]
            switch argument {
                case "--plan":
                    RabbitRequireUniqueOption(seen, argument)
                    options.plan := RabbitDeploymentPlan.Parse(
                        RabbitRequireOptionValue(args, &index, argument)
                    )
                case "--action":
                    RabbitRequireUniqueOption(seen, argument)
                    options.dictionary_action := RabbitRequireOptionValue(args, &index, argument)
                case "--dictionary":
                    RabbitRequireUniqueOption(seen, argument)
                    options.dictionary_name := RabbitRequireOptionValue(args, &index, argument)
                case "--path":
                    RabbitRequireUniqueOption(seen, argument)
                    options.path := RabbitRequireOptionValue(args, &index, argument)
                default:
                    throw ValueError("Invalid worker option.")
            }
            index += 1
        }
        if options.operation = "deploy" && !seen.Has("--plan") {
            throw ValueError("Missing worker deployment plan.")
        }
        if options.operation = "sync" && seen.Has("--plan") {
            throw ValueError("Synchronization does not accept a deployment plan.")
        }
        if options.operation != "dictionary"
            && (seen.Has("--action") || seen.Has("--dictionary") || seen.Has("--path")) {
            throw ValueError("Dictionary options require a dictionary worker.")
        }
        if options.operation = "dictionary" {
            options.ValidateDictionary()
        }
        return options
    }

    ValidateDictionary() {
        if this.dictionary_action != "backup" && this.dictionary_action != "restore"
            && this.dictionary_action != "export" && this.dictionary_action != "import" {
            throw ValueError("Invalid dictionary action.")
        }
        if this.dictionary_name && RegExMatch(this.dictionary_name, '[\x00-\x1f\\/:*?"<>|]') {
            throw ValueError("Invalid dictionary name.")
        }
        if (this.dictionary_action = "backup" || this.dictionary_action = "export"
            || this.dictionary_action = "import") && !this.dictionary_name {
            throw ValueError("Missing dictionary name.")
        }
        if (this.dictionary_action = "restore" || this.dictionary_action = "export"
            || this.dictionary_action = "import") && !this.path {
            throw ValueError("Missing dictionary path.")
        }
        if this.dictionary_action = "backup" && this.path {
            throw ValueError("Dictionary backup does not accept a path.")
        }
    }
}

class RabbitApplicationOptions {
    __New() {
        this.maintenance := RABBIT_PARTIAL_MAINTENANCE
    }

    static Parse(args) {
        local argument, index, options, seen
        options := RabbitApplicationOptions()
        seen := Map()
        index := 1
        while index <= args.Length {
            argument := args[index]
            switch argument {
                case "--maintenance":
                    RabbitRequireUniqueOption(seen, argument)
                    options.maintenance := RabbitParseMaintenanceMode(
                        RabbitRequireOptionValue(args, &index, argument)
                    )
                default:
                    throw ValueError(RabbitI18n.Text("frontend.cli_rabbit", Map("value", argument)))
            }
            index++
        }
        return options
    }
}

RabbitParseDeployerCommand(args) {
    if !args.Length {
        throw ValueError(RabbitI18n.Text("frontend.cli_missing", Map("value", "--deployer")))
    }
    local command := args[1]
    if command != "deploy" && command != "sync" {
        throw ValueError(RabbitI18n.Text("frontend.cli_command", Map("value", command)))
    }
    if args.Length != 1 {
        throw ValueError(RabbitI18n.Text("frontend.cli_target", Map("value", command)))
    }
    return command
}

RabbitRequireUniqueOption(seen, option) {
    if seen.Has(option) {
        throw ValueError(RabbitI18n.Text("frontend.cli_duplicate", Map("value", option)))
    }
    seen[option] := true
}

RabbitRequireOptionValue(args, &index, option) {
    if index >= args.Length || SubStr(args[index + 1], 1, 2) = "--" {
        throw ValueError(RabbitI18n.Text("frontend.cli_missing", Map("value", option)))
    }
    index++
    return args[index]
}

RabbitParseMaintenanceMode(value) {
    switch value {
        case "none":
            return RABBIT_NO_MAINTENANCE
        case "partial":
            return RABBIT_PARTIAL_MAINTENANCE
        case "full":
            return RABBIT_FULL_MAINTENANCE
        default:
            throw ValueError(RabbitI18n.Text("frontend.cli_maintenance", Map("value", value)))
    }
}

RabbitQuoteCommandLineArgument(argument) {
    local backslashes := 0
    local character, quoted := '"'
    argument := String(argument)
    Loop Parse argument {
        character := A_LoopField
        if character = "\" {
            backslashes++
            continue
        }
        if character = '"' {
            quoted .= RabbitRepeatString("\", backslashes * 2 + 1) . '"'
        } else {
            quoted .= RabbitRepeatString("\", backslashes) . character
        }
        backslashes := 0
    }
    return quoted . RabbitRepeatString("\", backslashes * 2) . '"'
}

RabbitBuildCommandLine(arguments) {
    local argument, command_line := ""
    for argument in arguments {
        command_line .= (command_line ? " " : "") . RabbitQuoteCommandLineArgument(argument)
    }
    return command_line
}

RabbitRepeatString(value, count) {
    local result := ""
    Loop count {
        result .= value
    }
    return result
}
