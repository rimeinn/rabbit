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

#Include ..\support\RabbitTestCommon.ahk
#Include ..\..\Lib\RabbitCommon.ahk

RunTest("application and deployment mutexes are independent", TestIndependentMutexes.Bind())
RunTest("a non-mutex name collision reports acquisition failure", TestInvalidMutexObject.Bind())

TestIndependentMutexes() {
    local suffix := "-test-" . ProcessExist()
    local application := RabbitNamedMutex(RabbitApplicationMutex().name . suffix)
    local duplicate_application := RabbitNamedMutex(application.name)
    local deployment := RabbitNamedMutex(RabbitDeploymentMutex().name . suffix)
    try {
        AssertTrue(application.TryAcquire(), "The application gate could not be acquired.")
        AssertTrue(deployment.TryAcquire(), "The application gate blocked the independent deployment gate.")
        AssertTrue(!duplicate_application.TryAcquire(), "A second process could enter the same application gate.")
        AssertTrue(duplicate_application.busy, "An existing application gate was not reported as busy.")
        AssertEqual(0, duplicate_application.handle, "The busy gate retained a duplicate kernel handle.")
        application.Close()
        AssertTrue(duplicate_application.TryAcquire(), "The application gate could not be acquired after release.")
        AssertTrue(!duplicate_application.busy, "The successful retry retained the previous busy result.")
    } finally {
        duplicate_application.Close()
        deployment.Close()
        application.Close()
    }
}

TestInvalidMutexObject() {
    local mutex := RabbitNamedMutex("Rabbit-test-event-" . ProcessExist())
    local event := DllCall("CreateEvent", "Ptr", 0, "Int", false, "Int", false, "Str", mutex.name, "Ptr")
    AssertTrue(event, "The test event could not be created.")
    try {
        AssertTrue(!mutex.TryAcquire(), "The mutex acquired the name of a different kernel object.")
        AssertTrue(!mutex.busy, "A creation failure was confused with a busy maintenance gate.")
        AssertEqual(0, mutex.handle, "The failed acquisition retained a handle.")
    } finally {
        mutex.Close()
        DllCall("CloseHandle", "Ptr", event)
    }
}
