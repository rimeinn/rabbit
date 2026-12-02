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
#Include ..\..\Lib\RabbitAppContext.ahk

RunTest("application context disposal order", TestAppContextDisposalOrder.Bind(""))
RunTest("partial application context disposal", TestPartialAppContextDisposal.Bind())
RunTest("application context cleanup after input disposal failure", TestAppContextDisposalOrder.Bind("input"))
RunTest("application context cleanup after candidate disposal failure", TestAppContextDisposalOrder.Bind("candidate"))
RunTest("application context cleanup after session destruction failure", TestAppContextDisposalOrder.Bind("destroy:42"))

TestAppContextDisposalOrder(failure) {
    local calls := []
    local context := RabbitAppContext(RabbitAppContextRimeProbe(calls, failure))
    context.rime_initialized := true
    context.session_id := 42
    context.input := RabbitAppContextDisposableProbe(calls, "input", failure)
    context.runtime_state := RabbitAppContextDisposableProbe(calls, "runtime", failure)
    context.appearance := RabbitAppContextDisposableProbe(calls, "appearance", failure)
    context.candidate_box := RabbitAppContextDisposableProbe(calls, "candidate", failure)
    context.status_tip := RabbitAppContextDisposableProbe(calls, "tip", failure)

    if failure {
        AssertThrows(context.Dispose.Bind(context), "The context swallowed the " . failure . " failure.")
    } else {
        context.Dispose()
    }
    context.Dispose()
    AssertEqual(
        "input,runtime,appearance,candidate,tip,destroy:42,finalize",
        JoinAppContextCalls(calls),
        "The application context disposed resources out of order."
    )
}

TestPartialAppContextDisposal() {
    local calls := []
    local context := RabbitAppContext(RabbitAppContextRimeProbe(calls))
    context.candidate_box := {}
    context.status_tip := {}
    context.Dispose()
    AssertEqual(
        "",
        JoinAppContextCalls(calls),
        "A partial application context finalized resources it did not initialize."
    )
}

JoinAppContextCalls(calls) {
    local result := ""
    for call in calls {
        result .= (result ? "," : "") . call
    }
    return result
}

class RabbitAppContextDisposableProbe {
    __New(calls, label, failure) {
        this.calls := calls
        this.label := label
        this.failure := failure
    }

    Dispose() {
        this.calls.Push(this.label)
        if this.failure = this.label {
            throw Error("Injected " . this.label . " disposal failure.")
        }
    }
}

class RabbitAppContextRimeProbe {
    __New(calls, failure := "") {
        this.calls := calls
        this.failure := failure
    }

    destroy_session(session) {
        this.calls.Push("destroy:" . session)
        if this.failure = "destroy:" . session {
            throw Error("Injected session destruction failure.")
        }
    }

    finalize() {
        this.calls.Push("finalize")
    }
}
