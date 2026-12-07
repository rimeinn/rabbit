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

; Tests opt in through RABBIT_PERF=1. Keep logging, sorting and warmup outside
; the measured region. Each value is elapsed wall time for one callback.
class RabbitPerformance {
    static Counter() {
        local ticks := 0
        DllCall("QueryPerformanceCounter", "Int64*", &ticks)
        return ticks
    }

    static Measure(name, callback, count := 100, warmup := 5) {
        local samples := [], started
        Loop warmup {
            callback.Call()
        }
        Loop count {
            started := this.Counter()
            callback.Call()
            samples.Push(this.Counter() - started)
        }
        this.Report(name, samples)
    }

    static Report(name, samples) {
        local ticks, frequency := 0, values := "", n := samples.Length
        DllCall("QueryPerformanceFrequency", "Int64*", &frequency)
        for ticks in samples {
            values .= ticks . Chr(10)
        }
        local ordered := StrSplit(Sort(RTrim(values, Chr(10)), "N"), Chr(10))
        FileAppend(Format("METRIC: {} n={} p50_us={:.2f} p95_us={:.2f} p99_us={:.2f}{}",
            name, n, ordered[Ceil(n * 0.50)] * 1000000 / frequency,
            ordered[Ceil(n * 0.95)] * 1000000 / frequency,
            ordered[Ceil(n * 0.99)] * 1000000 / frequency, Chr(10)), "*")
    }
}
