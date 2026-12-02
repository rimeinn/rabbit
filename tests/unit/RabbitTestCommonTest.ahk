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

RunTest("test runner captures callback exceptions", TestRunTestCapturesCallbackExceptions.Bind())
RunTest("test result log retries temporary sharing conflicts", TestLogSurvivesSharingConflict.Bind())

TestRunTestCapturesCallbackExceptions() {
    global test_failure_count
    local failure_count := test_failure_count
    local reported := []
    try {
        local passed := RunTest(
            "intentional callback exception",
            TestThrowCallbackException,
            TestCaptureFailure.Bind(reported)
        )
        AssertTrue(!passed, "RunTest did not report a callback exception as a failed test.")
        ; A pending idle timer must leave this outer case running after its nested case has returned.
        TestExitWhenIdle()
        AssertEqual(
            "intentional callback exception: callback exception",
            reported[1],
            "RunTest did not send the callback exception to its failure reporter."
        )
        passed := RunTest("non-object exception", TestThrowString, (name, err) => reported.Push(err))
        AssertTrue(!passed, "A thrown scalar escaped the test boundary.")
        AssertEqual("scalar exception", reported[2], "The reporter lost the thrown value.")
    } finally {
        test_failure_count := failure_count
    }
}

TestLogSurvivesSharingConflict() {
    local previous := EnvGet("RABBIT_TEST_LOG_FILE")
    local path := A_Temp . "\rabbit-test-log-" . ProcessExist() . "-" . A_TickCount . ".log"
    local blocker := FileOpen(path, "w-w", "UTF-8-RAW"), release := ObjBindMethod(blocker, "Close")
    try {
        EnvSet("RABBIT_TEST_LOG_FILE", path)
        SetTimer(release, -30)
        TestWrite("result after sharing conflict`n")
        blocker.Close()
        AssertEqual("result after sharing conflict`n", FileRead(path, "UTF-8"), "The test log lost or repeated a line.")
    } finally {
        SetTimer(release, 0)
        blocker.Close()
        EnvSet("RABBIT_TEST_LOG_FILE", previous)
        FileDelete(path)
    }
}

TestThrowCallbackException() {
    throw Error("callback exception")
}

TestThrowString() {
    throw "scalar exception"
}

TestCaptureFailure(reported, name, err) {
    reported.Push(name . ": " . err.Message)
}
