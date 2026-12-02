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
#Include ..\..\Lib\RabbitCommandLine.ahk

RunTest("Rabbit named command line options", TestRabbitCommandLineOptions.Bind())
RunTest("entry point routes deployment mode", TestRabbitEntryOptions.Bind())
RunTest("deployer named command line options", TestDeployerCommandLineOptions.Bind())
RunTest("worker command line options", TestWorkerCommandLineOptions.Bind())
RunTest("command line rejects invalid forms", TestCommandLineRejectsInvalidForms.Bind())
RunTest("Windows command line quoting", TestWindowsCommandLineQuoting.Bind())

TestRabbitCommandLineOptions() {
    local defaults := RabbitApplicationOptions.Parse([])
    AssertEqual(RABBIT_PARTIAL_MAINTENANCE, defaults.maintenance, "Rabbit changed its default maintenance mode.")
    local options := RabbitApplicationOptions.Parse(["--maintenance", "none"])
    AssertEqual(RABBIT_NO_MAINTENANCE, options.maintenance, "Rabbit parsed the wrong maintenance mode.")
}

TestRabbitEntryOptions() {
    local options := RabbitEntryOptions.Parse(["--maintenance", "none"])
    AssertTrue(!options.is_deployer, "The Rabbit entry point misrouted frontend arguments.")
    AssertEqual(2, options.application_args.Length, "The Rabbit entry point changed frontend arguments.")
    AssertEqual("--maintenance", options.application_args[1], "The Rabbit entry point dropped a frontend option.")

    options := RabbitEntryOptions.Parse(["--deployer", "deploy"])
    AssertTrue(options.is_deployer, "The Rabbit entry point did not select deployment mode.")
    AssertEqual(1, options.application_args.Length, "The Rabbit entry point retained its deployment selector.")
    AssertEqual("deploy", options.application_args[1], "The Rabbit entry point changed the deployment command.")

    options := RabbitEntryOptions.Parse(["--maintenance", "none", "--deployer"])
    AssertTrue(!options.is_deployer, "The deployment selector was accepted outside the first argument.")
    AssertThrows(
        RabbitApplicationOptions.Parse.Bind(options.application_args),
        "Rabbit accepted a deployment selector outside the first argument."
    )

    options := RabbitEntryOptions.Parse(["--deployer", "--deployer"])
    AssertThrows(
        RabbitParseDeployerCommand.Bind(options.application_args),
        "Rabbit accepted a duplicate deployment selector."
    )

    options := RabbitEntryOptions.Parse(["--deployer-worker", "sync"])
    AssertTrue(options.is_worker, "The Rabbit entry point did not select worker mode.")
    AssertTrue(!options.is_deployer, "Worker mode was confused with the interactive deployer.")
    AssertEqual("sync", options.application_args[1], "The worker selector changed its operation.")
}

TestWorkerCommandLineOptions() {
    local serialized := RabbitDeploymentPlan.FullRedeploy()
        .Merge(RabbitDeploymentPlan.DefaultConfig())
        .Merge(RabbitDeploymentPlan.SchemaConfig("demo"))
        .Serialize()
    local options := RabbitWorkerOptions.Parse(["deploy", "--plan", serialized])
    AssertEqual("deploy", options.operation, "The worker parsed the wrong operation.")
    AssertEqual(serialized, options.plan.Serialize(), "The worker changed its deployment plan.")

    options := RabbitWorkerOptions.Parse(["sync"])
    AssertEqual("sync", options.operation, "The worker rejected synchronization.")
    options := RabbitWorkerOptions.Parse([
        "dictionary",
        "--action",
        "export",
        "--dictionary",
        "demo",
        "--path",
        "C:\Temp\demo.txt"
    ])
    AssertEqual("export", options.dictionary_action, "The worker changed the dictionary action.")
    AssertEqual("demo", options.dictionary_name, "The worker changed the dictionary name.")
    AssertEqual("C:\Temp\demo.txt", options.path, "The worker changed the dictionary path.")
    AssertThrows(RabbitWorkerOptions.Parse.Bind(["deploy"]), "The worker accepted a missing plan.")
    AssertThrows(
        RabbitWorkerOptions.Parse.Bind(["sync", "--plan", "v1|rabbit"]),
        "The sync worker accepted a deployment plan."
    )
    AssertThrows(
        RabbitWorkerOptions.Parse.Bind(["dictionary", "--action", "export", "--dictionary", "demo"]),
        "The dictionary worker accepted a missing path."
    )
}

TestDeployerCommandLineOptions() {
    AssertEqual("deploy", RabbitParseDeployerCommand(["deploy"]), "The deployer rejected deployment.")
    AssertEqual("sync", RabbitParseDeployerCommand(["sync"]), "The deployer rejected synchronization.")
}

TestCommandLineRejectsInvalidForms() {
    for args in [
        ["--maintenance", "fast"],
        ["--maintenance", "none", "--maintenance", "full"],
        ["--keyboard-layout", "0x0409"],
        ["obsolete"],
    ] {
        AssertThrows(
            RabbitApplicationOptions.Parse.Bind(args),
            "Rabbit accepted an invalid command line."
        )
    }

    for args in [
        [],
        ["settings"],
        ["legacy-settings"],
        ["deploy", "extra"],
        ["deploy", "--install"],
        ["sync", "--return-to-rabbit"],
    ] {
        AssertThrows(
            RabbitParseDeployerCommand.Bind(args),
            "RabbitDeployer accepted an invalid command line."
        )
    }
}

TestWindowsCommandLineQuoting() {
    AssertEqual('"plain"', RabbitQuoteCommandLineArgument("plain"), "A plain argument was quoted incorrectly.")
    AssertEqual('"two words"', RabbitQuoteCommandLineArgument("two words"), "Whitespace was quoted incorrectly.")
    AssertEqual('""', RabbitQuoteCommandLineArgument(""), "An empty argument was quoted incorrectly.")
    AssertEqual(
        '"C:\path with space\\"',
        RabbitQuoteCommandLineArgument("C:\path with space\"),
        "A trailing backslash was not doubled before the closing quote."
    )
    AssertEqual(
        '"say \"hello\""',
        RabbitQuoteCommandLineArgument('say "hello"'),
        "Embedded quotes were not escaped for CommandLineToArgvW."
    )
}
