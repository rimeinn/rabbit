# Repository Guidelines

## Agent Operating Rules (Read First)

The rules in this section bind every agent run of this repository's scripts and take precedence over convenience. Read them before running anything.

### Catch AutoHotkey exceptions in agent runs and tests

An uncaught AutoHotkey exception pops up a native error dialog on the machine running the script. No agent tool can see that dialog; it can leave the process hanging, exiting with a misleading status, or failing silently while the GUI waits for a click. Therefore:

- `Rabbit.ahk` is the only exception: its shipped top-level startup MUST NOT catch exceptions. Preserve AutoHotkey's default error dialog so users can report complete error details.
- For all other AutoHotkey scripts, MUST wrap the top-level startup or test entry point in `try/catch` and print the exception details (message, location, stack) to standard output.
- When an agent needs to exercise the application entry point in normal or `--deployer` mode, use a separate test harness with an observable exception boundary; do not add a catch to the shipped entry script.
- MUST NOT rely on the default error dialog as the record of a failure — the dialog is invisible to the agent, so the failure must be observable on stdout and in the exit status.
- MUST NOT treat `/ErrorStdOut` as the exception boundary; it only covers startup and load diagnostics, and destructor or callback-thread errors can still surface as dialogs.
- Pipe AutoHotkey's output when running from PowerShell (for example, `AutoHotkey.exe /ErrorStdOut tests\RabbitTestMain.ahk | Write-Output`) and check `$LASTEXITCODE`. When testing alongside a running Rabbit instance, use separate mutexes, IPC endpoints, and a test user data directory.
- If a run hangs or ends with an unclear status, suspect an invisible dialog first and re-run through the wrapper below.

Copy this wrapper around a test or non-exempt top-level entry point — a `main()` call or the script's inline startup statements:

```ahk
try {
    main() ; or the script's actual top-level statements
} catch as err {
    FileAppend "Uncaught exception: " err.Message "`n  at " err.What "`n  " err.Line "`nStack:`n" err.Stack "`n", "*"
    ExitApp 1
}
```

`FileAppend ..., "*"` writes the details to stdout, and `ExitApp 1` yields a non-zero exit status, so the failure is visible to the agent. When a runner already provides this boundary (for example `RunTest` in the unit tests), prefer it over hand-rolling the wrapper.

### Preserve release tag signatures

Release tags are part of the repository's release identity and must not be silently weakened for convenience. Therefore:

- When creating or recreating a release tag, preserve the signing policy and signing method used by the existing release tags.
- MUST NOT replace a signed tag with an unsigned tag, or downgrade to another signing method, merely because signing fails.
- If signing fails or the signing key is unavailable, stop before creating or pushing the tag, report the failure, and request explicit user approval before using any fallback.
- Do not delete, force-update, or recreate a tag that has already been pushed without explicit user approval, even if the replacement points to the same commit.

## Project Structure & Module Organization

Rabbit is an AutoHotkey v2 Rime frontend for Windows 10 and later. `Rabbit.ahk` is the public entry point. Its normal
mode owns input, the tray, and maintenance coordination. The frontend launches `RabbitSettings.ahk` on demand in a
separate process that owns the settings window and exits when it closes. The compiled executable embeds both scripts.
The `--deployer` mode provides standalone maintenance entry points.
The internal `--deployer-worker` mode performs isolated maintenance requested by the
resident frontend. First-party modules live in `Lib/` and use the `Rabbit*.ahk` naming pattern. `schemas/rabbit.yaml`
defines the bundled Rime schema, while `assets/` contains source SVG icons. `Docs/` contains the MkDocs site, with
implementation plans and historical design records under `Docs/design/`. `Data/` and `Rime/` are generated or runtime
data and are intentionally ignored.

Two directories are Git submodules: `Lib/librime-ahk` and `Lib/RimeDepot`. Avoid mixing upstream submodule
changes with application changes. `Lib/Direct2D` and `Lib/GetCaretPosEx` are Rabbit-maintained copies of third-party
modules; their README files record the upstream baseline and license.

Keep entry scripts readable as startup outlines: directives, direct includes, top-level state, the main workflow, and shutdown handling belong there. Move input processing, runtime state, dialogs, settings models, and other implementation details into cohesive `Lib/Rabbit*.ahk` modules. Give each substantial independent class its own file; keep small helpers with the feature they exclusively support. Every module must declare its direct `#Include` dependencies rather than relying on an entry script's include order.

## Build, Test, and Development Commands

The [architecture map and decision log](Docs/design/architecture-governance.md) identifies owners for parallel changes.
Run `python scripts/check_architecture.py` from the repository root after changing module boundaries.
Use `--dot` to inspect the current include graph.
The [performance guide](Docs/design/performance-governance.md) documents the private-desktop probes in
`scripts/measure_performance.py` and the limits of each measurement.

Run commands from PowerShell on Windows:

```powershell
git submodule update --init --recursive
AutoHotkey.exe Rabbit.ahk
AutoHotkey.exe Rabbit.ahk --deployer deploy
AutoHotkey.exe Rabbit.ahk --deployer sync
```

The first command obtains required dependencies. The latter commands launch the frontend, request a full deployment,
and request user-data synchronization directly from source with AutoHotkey v2.0.36, the version pinned by CI. Open the
modern settings window from the running frontend's tray menu. Use `--deployer deploy` or `--deployer sync` for external
maintenance requests. `--deployer-worker` is an internal protocol and must not be invoked manually.

During local development, reuse the existing icons. Regenerate them only when the change involves icons.

For a distributable executable, use Ahk2Exe as described in `README.md`; GitHub Actions generates icons with ImageMagick, prepares x86/x64 Rime DLLs, and packages releases. Treat `.github/workflows/ci.yaml` as the authoritative release recipe.

## Coding Style & Naming Conventions

Use four-space indentation without tabs and a soft 120-character line limit. Indent continuation lines by one additional level; retain deliberate alignment in large mapping tables when it improves scanning. Place opening braces on the declaration or control-flow line, and use braces for every control-flow body, including single statements. Do not wrap an entire `if` or `while` condition in redundant parentheses.

Use `PascalCase` for classes, functions, and methods; `snake_case` for parameters, locals, mutable globals, instance properties, and class properties; and `UPPER_SNAKE_CASE` for constants. Preserve the spelling of AutoHotkey built-ins, Windows APIs, third-party interfaces, and existing dynamically accessed methods or properties. Declare function-local variables explicitly with `local`, except when a nested function intentionally captures an enclosing local; make global access similarly evident where it is not already super-global. Prefix repository modules and shared types with `Rabbit`.

Use `!`, `&&`, and `||` for logical operations. Parenthesize assignments used as conditions, for example `if (status := GetStatus())` and `if !(config := OpenConfig())`. Do not normalize `=` with `==`, or `!=` with `!==`; these operators have different case-sensitivity semantics in AutoHotkey. Likewise, do not mechanically replace `0`, `1`, or `!!value` with booleans when the existing form conveys API or coercion semantics.

Use double-quoted strings by default, allowing single quotes when they avoid substantial escaping. Use the explicit `.` operator for string concatenation, with spaces on both sides. Do not invert branches, introduce guard clauses, merge conditions, or otherwise reshape control flow as part of a style-only change.

Write first-party source comments in English and focus on rationale, platform constraints, and non-obvious behavior. Preserve TODOs, warnings, and source links unless they can be conclusively updated. Keep Chinese user-facing text unchanged. Preserve GPL headers and use `2023 - <current year>` for Xuesong Peng's copyright range in files modified during that year.

For a dark-themed ListView, use the established replacement-header pattern: hide the native header with -Hdr, add aligned Text headers with the surface theme role, and account for the replacement header height in dynamic layout. Keep the native header only in light mode. Add a focused regression test for the replacement header's presence, theme role, and alignment.

Match surrounding YAML indentation and comments. No formatter or linter is currently configured; do not introduce one without a separate project decision.

## Testing Guidelines

There is no CI-enforced coverage threshold. Run focused tests directly or use the unit test runner. Always use `/ErrorStdOut` for startup and load diagnostics, but do not treat it as an exception boundary: each test body must run through `RunTest`, which catches callback exceptions and prints the test name, error, location, and stack to standard output. Test scripts use explicit relative includes and must remain runnable without a root-level test launcher.

Build the documentation in a repository-local virtual environment rather than relying on globally installed Python
packages. Create and prepare the environment from the repository root, then run the strict build through its Python
interpreter:

```powershell
python -m venv .venv
.venv\Scripts\python.exe -m pip install --requirement requirements-docs.txt
.venv\Scripts\python.exe -m mkdocs build --strict
```

Reuse the existing `.venv` when it is already prepared. The directory is ignored by Git and must not be committed.

AutoHotkey exceptions are not guaranteed to appear on stdout or stderr; runtime failures, including destructor errors, may be shown directly in a dialog. Agent tests must run through the top-level `try/catch` boundary required by Agent Operating Rules above (use a separate harness for the exempt application entry script); `/ErrorStdOut` only covers startup and load diagnostics and is not a substitute for that boundary.

```powershell
AutoHotkey.exe /ErrorStdOut tests\RabbitTestMain.ahk | Write-Output
```

`tests\RabbitTestMain.ahk` discovers tests by suite and launches each file in an isolated AutoHotkey process. It defaults to the unit suite; use `--suite component`, `--suite integration`, or a focused `--filter` as appropriate. `tests\unit\RabbitTests.ahk` remains only as a compatibility aggregate and does not need to be updated when adding tests.

Before submitting, launch `Rabbit.ahk` in the affected normal and/or `--deployer` modes and manually exercise affected input, tray, candidate-window, configuration, and deployment paths on Windows. For binding-level changes, run:

```powershell
AutoHotkey.exe /ErrorStdOut Lib/librime-ahk/tests/rime_test_main.ahk
```

Ensure the matching `rime.dll` and test data are available. Add focused regression tests to the closest test directory when practical.

Testing must not leave temporary safety overrides in the diff or active user configuration. In particular, if caret-hook use is forced off for local antivirus compatibility, restore the prior `use_caret_hook` value in the active `rabbit.custom.yaml` before staging or committing.

## Commit & Pull Request Guidelines

Recent history follows Conventional Commits, usually `fix(scope): summary`, `feat: summary`, or `chore(dep): summary`. Keep subjects imperative and concise; reference issues in the body (for example, `Fixes #37`). Pull requests should explain behavior changes, testing performed, and Windows versions affected. Link relevant issues and include screenshots for candidate box, theme, tray, or other visual changes. Do not commit generated binaries, DLLs, icons, runtime data, or unrelated submodule pointer updates.
