"""Run Rabbit's fixed performance probes on a private Windows desktop.

Pass --ahk with the actual AutoHotkey v2 interpreter, not the launcher.
--persistence additionally requires x64 AutoHotkey, x64 rime.dll and stock Data.
"""
import argparse
import ctypes as c
from ctypes import wintypes as w
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import uuid


REPO = Path(__file__).resolve().parents[1]
PROBES = {
    "unit/RabbitInputControllerTest": {"input_steady_empty", "input_reentrant_pair", "input_reentrant_context_reads"},
    "unit/RabbitInputTargetTest": {
        "input_browser_web_probe", "input_browser_native_menu", "input_browser_native_uia_queries",
    },
    "component/RabbitSettingsStartupTests": {
        "first_show_ms", "settings_equal_height_roundtrip", "settings_switcher_reselect",
    },
    "component/RabbitCandidateBoxTest": {
        "candidate_stacked_stable", "candidate_stacked_highlight", "candidate_stacked_text",
    },
}
PERSISTENCE = "integration/RabbitSettingsPersistenceTests"

# RunTest owns assertions and reporting. Cover startup and callback failures too,
# including the interval before RabbitTestCommon registers its own handler.
GUARD = r"""#Requires AutoHotkey v2.0
#NoTrayIcon
#SingleInstance Off
#Warn All, StdOut
OnError(RabbitPerfFailure)
RabbitPerfFailure(err, *) {
    try TestReportFailure("uncaught performance probe error", err)
    ExitApp(1)
    return true
}
try {
    DllCall("SetErrorMode", "UInt", 0x8003)
    rabbit_perf_desktop := DllCall("User32\GetThreadDesktop", "UInt", DllCall("GetCurrentThreadId"), "Ptr")
    rabbit_perf_name := Buffer(512)
    if !DllCall("User32\GetUserObjectInformationW", "Ptr", rabbit_perf_desktop, "Int", 2,
        "Ptr", rabbit_perf_name, "UInt", rabbit_perf_name.Size, "Ptr", 0)
        || StrGet(rabbit_perf_name) !== "DESKTOP_NAME" || A_Temp !== EnvGet("TEMP")
        || (EnvGet("RABBIT_PERF_X64") = "1" && A_PtrSize != 8)
        || !FileExist(A_ScriptDir . "\.portable") || !DirExist(A_ScriptDir . "\Rime") {
        throw Error("Performance probe isolation failed")
    }
    rabbit_perf_mutex := DllCall("CreateMutexW", "Ptr", 0, "Int", true, "Str", "Local\DESKTOP_NAME", "Ptr")
    if !rabbit_perf_mutex || A_LastError = 183 {
        throw Error("Performance probe mutex unavailable")
    }
    FileAppend("ISOLATED DESKTOP_NAME" . Chr(10), "*")
} catch Any as rabbit_perf_isolation_error {
    RabbitPerfFailure(rabbit_perf_isolation_error)
}
"""


def require_x64(path):
    with path.open("rb") as stream:
        stream.seek(0x3C)
        stream.seek(int.from_bytes(stream.read(4), "little"))
        if stream.read(6) != b"PE\0\0\x64\x86":
            raise ValueError(f"Expected an x64 executable or DLL: {path}")


def copy_persistence_fixtures(root):
    def check(path):
        if path.lstat().st_file_attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT:
            raise ValueError(f"Refusing a reparse point in persistence fixtures: {path}")

    def check_data(directory, entries):
        # copytree calls this before descending into any children.
        for entry in entries:
            path = Path(directory) / entry
            check(path)
            name = entry.casefold()
            if path.is_dir():
                allowed = path == REPO / "Data/opencc"
            elif path.parent == REPO / "Data":
                allowed = name.endswith((".yaml", ".gram", ".txt")) or name == "schema.rabbit-fallback.ini"
            else:
                allowed = name.endswith((".json", ".ocd2"))
            if (not allowed or ".custom." in name or ".userdb" in name or ".recipe." in name
                    or name in {"user.yaml", "installation.yaml", "recipe.yaml"}):
                raise ValueError(f"Expected stock shared Data, found {path}")
        return []

    for relative in ("Lib/librime-ahk/rime.dll", "schemas/schema.rabbit-fallback.ini", "Data"):
        source = REPO
        for part in Path(relative).parts:
            source /= part
            check(source)
        if relative == "Data":
            if not all((source / name).is_file() for name in ("luna_pinyin_simp.schema.yaml", "rabbit.yaml")):
                raise ValueError("Missing stock Data fixtures")
            shutil.copytree(source, root / relative, ignore=check_data)
        else:
            if source.suffix == ".dll":
                require_x64(source)
            (root / relative).parent.mkdir(parents=True)
            shutil.copyfile(source, root / relative)


# subprocess.STARTUPINFO does not expose lpDesktop. Hiding the process alone
# cannot prevent settings.Show() from displaying on the interactive desktop.
class StartupInfo(c.Structure):
    _fields_ = [
        ("cb", w.DWORD), ("reserved", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR),
        ("position_size_and_fill", w.DWORD * 7), ("flags", w.DWORD), ("show", w.WORD),
        ("reserved_size", w.WORD), ("reserved_ptr", c.c_void_p),
        ("stdin", w.HANDLE), ("stdout", w.HANDLE), ("stderr", w.HANDLE),
    ]


class ProcessInfo(c.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


def launch(ahk, script, name, output, env, timeout):
    import msvcrt

    user = c.WinDLL("user32", use_last_error=True)
    kernel = c.WinDLL("kernel32", use_last_error=True)
    user.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, c.c_void_p, w.DWORD, w.DWORD, c.c_void_p]
    user.CreateDesktopW.restype = w.HANDLE
    user.CloseDesktop.argtypes = [w.HANDLE]
    kernel.CreateProcessW.argtypes = [
        w.LPCWSTR, w.LPWSTR, c.c_void_p, c.c_void_p, w.BOOL, w.DWORD, c.c_void_p, w.LPCWSTR,
        c.POINTER(StartupInfo), c.POINTER(ProcessInfo),
    ]
    kernel.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    kernel.WaitForSingleObject.restype = w.DWORD
    kernel.GetExitCodeProcess.argtypes = [w.HANDLE, c.POINTER(w.DWORD)]
    kernel.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
    kernel.CloseHandle.argtypes = [w.HANDLE]

    desktop = user.CreateDesktopW(name, None, None, 0, 0x000F01FF, None)
    if not desktop:
        raise c.WinError(c.get_last_error())
    try:
        cmd = subprocess.list2cmdline([str(ahk), "/ErrorStdOut=UTF-8", str(script)])
        environment = c.create_unicode_buffer("\0".join(f"{key}={env[key]}" for key in sorted(env)) + "\0")
        with open(os.devnull, "rb") as stdin, output.open("wb") as stdout:
            startup = StartupInfo(cb=c.sizeof(StartupInfo), desktop=name, flags=0x101)  # std handles + SW_HIDE
            startup.stdin = msvcrt.get_osfhandle(stdin.fileno())
            startup.stdout = startup.stderr = msvcrt.get_osfhandle(stdout.fileno())
            for handle in (startup.stdin, startup.stdout):
                os.set_handle_inheritable(handle, True)
            proc = ProcessInfo()
            if not kernel.CreateProcessW(
                str(ahk), c.create_unicode_buffer(cmd), None, None, True, subprocess.CREATE_NO_WINDOW | 0x400,
                environment, str(script.parent), c.byref(startup), c.byref(proc),
            ):
                raise c.WinError(c.get_last_error())
            try:
                if kernel.WaitForSingleObject(proc.process, timeout):
                    raise RuntimeError(f"{script.name} timed out or wait failed")
                code = w.DWORD()
                if not kernel.GetExitCodeProcess(proc.process, c.byref(code)):
                    raise c.WinError(c.get_last_error())
                return code.value
            except BaseException:
                # Stop our own child before temporary data cleanup, including on Ctrl+C.
                kernel.TerminateProcess(proc.process, 124)
                if kernel.WaitForSingleObject(proc.process, 3000):
                    raise RuntimeError(f"Could not stop {script.name} (PID {proc.pid})")
                raise
            finally:
                kernel.CloseHandle(proc.thread)
                kernel.CloseHandle(proc.process)
    finally:
        user.CloseDesktop(desktop)


def measure(ahk, probe, expected, root):
    name = "RabbitPerf_" + uuid.uuid4().hex
    source = REPO / "tests" / (probe + ".ahk")
    script = root / source.relative_to(REPO)
    script.parent.mkdir(parents=True)
    (script.parent / ".portable").touch()
    (script.parent / "Rime").mkdir()
    if probe == PERSISTENCE:
        copy_persistence_fixtures(root)
    script.write_text(GUARD.replace("DESKTOP_NAME", name) + f"#Include {source}\n", encoding="utf-8-sig")
    log, output = root / "results.log", root / "console.log"
    env = dict(os.environ, TEMP=str(root), TMP=str(root), RABBIT_PERF="1", RABBIT_TEST_LOG_FILE=str(log),
               RABBIT_PERF_X64=str(int(probe == PERSISTENCE)))
    code = launch(ahk, script, name, output, env, 120000 if probe == PERSISTENCE else 30000)
    console = output.read_text("utf-8-sig", errors="replace")
    report = log.read_text("utf-8-sig", errors="replace") if log.exists() else ""
    missing = expected.difference(re.findall(r"(?m)^METRIC: (\w+)", console))
    if (code or missing or f"ISOLATED {name}" not in console.splitlines()
            or "PASS: " not in report or "FAIL: " in console + report):
        raise RuntimeError(f"{probe} failed (exit={code}, missing={sorted(missing)})\n{console}{report}")
    print(probe, flush=True)
    for line in console.splitlines():
        if line and line != f"ISOLATED {name}" and not re.match(r"^D\d{8} \d{2}:\d{2}:\d{2} ", line):
            print(line, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ahk", required=True, type=Path, help="Path to AutoHotkey64.exe or AutoHotkey32.exe")
    parser.add_argument("--persistence", action="store_true", help="Include real x64 librime settings persistence")
    args = parser.parse_args()
    if sys.platform != "win32":
        parser.error("A private Windows desktop is required")
    ahk = args.ahk.resolve(strict=True)
    probes = PROBES.copy()
    if args.persistence:
        require_x64(ahk)
        probes[PERSISTENCE] = {"settings_styles_and_active_preview"}
    for probe, expected in probes.items():
        with tempfile.TemporaryDirectory(prefix="RabbitPerf_") as directory:
            measure(ahk, probe, expected, Path(directory))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError) as error:
        sys.exit(str(error))
