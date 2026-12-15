# CS2 External

A Windows x64 external ESP with player boxes, names, health bars, distance labels, optional teammates, and optional snaplines. It uses a separate click-through window and standard read-only process access. There are no packages to restore.

## Run

1. Open PowerShell in this directory and run `powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1`. The script compiles the application and runs the tests. Check: `PASS` and `Built ...\bin\Cs2External.exe` appear, with no compiler warnings.
2. For a rendering check, run `.\bin\Cs2External.exe --demo`. A synthetic scene opens with two opponent boxes. F6 adds the teammate. F7 adds snaplines. This mode does not open CS2.
3. For the game reader, set CS2 to **Fullscreen Windowed** or **Windowed**, load a map, and join a team. Run `.\bin\Cs2External.exe`. The HUD displays the checked game build, detected entity stride, and number of boxes drawn. The overlay follows the game client area and hides when another application has focus.
4. Press **End** or use **Exit** from the tray menu to close the application. Check: the tray icon disappears and `Cs2External.exe` exits.

The compiled application needs 64-bit Windows 10/11 with .NET Framework 4.8 or newer. The build uses the C# 5 compiler included with Windows at `%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe`; no .NET SDK is needed.

## Controls

| Control | Action |
| --- | --- |
| Insert | Toggle boxes and player labels |
| F6 | Toggle teammates |
| F7 | Toggle snaplines |
| End | Exit |
| Tray icon, right click | Toggle names, health, distance, and the other display options |

Hotkeys are registered globally while the application runs. If another application already owns a key, a tray notification names the conflict; all controls remain available in the tray menu. Display settings apply to the current run.

## Offsets and game updates

The bundled snapshot is for **build 14201**, dumped **2026-12-08**, from [a2x/cs2-dumper commit 1ad41d1](https://github.com/a2x/cs2-dumper/tree/1ad41d1083489663dfba419a0ca06cb2f9e27e96/output). This snapshot has not been checked against a local running CS2 process.

1. Exit the overlay.
2. Run `powershell -NoProfile -ExecutionPolicy Bypass -File .\update-offsets.ps1`. The updater resolves one commit, reads all three JSON files from that commit, validates required integer fields, and replaces each installed copy atomically. Each replaced file has an `offsets.previous.json` backup beside it. Check: the command prints the build and commit.
3. Restart `.\bin\Cs2External.exe`. A matching build is required before entities are sampled. If the upstream dump is older than the game, the HUD continues to report a mismatch.

For a dump produced locally with a2x/cs2-dumper, place its `offsets.json`, `client_dll.json`, and `info.json` in a separate directory, then run `powershell -NoProfile -ExecutionPolicy Bypass -File .\update-offsets.ps1 -DumpDirectory 'C:\path\to\dump'`. The same validation and backups apply. `-Ref COMMIT_HASH` pins an online update to a particular revision.

FILL: live compatibility — run CS2, compare the HUD build to the game, and check player alignment on a loaded map. No running CS2 process was available during development.

## Behavior and limits

- Sampling happens on one worker thread; rendering uses immutable frame snapshots. Frames older than 250 ms draw no players. Failed reads and invalid positions are omitted. The worker is stopped before its process handle is released.
- The reader requires the configured build number to match `engine2.dll` and verifies that module-relative offsets fit their modules. It validates the entity stride, either `0x70` or `0x78`, by matching both the local controller and its pawn. A layout that fails these checks produces a status message and no boxes.
- At most 64 controller slots are sampled. Only living, non-dormant players with valid positions, team values, and view offsets are displayed. Data unavailable in the game client cannot be displayed.
- Box height uses scene origin plus view-offset height and 8 game units. These are approximate standing/crouching boxes, rather than hitboxes or a bone skeleton. Distances use 0.0254 metres per game unit.
- Exclusive fullscreen can cover ordinary desktop windows. Use Windowed or Fullscreen Windowed for the overlay.
- Access failures are shown as status messages. Unexpected failures are written to `bin\cs2-external.log`. If the HUD remains on a build mismatch after an update, the source dump needs to be regenerated for that game build.

## Verification

`build.ps1` compiles with warnings as errors and runs tests for projection, invalid input, offset validation, actual native reads from the test process, synthetic entity lists with both supported strides, stale-frame clearing, team filtering, pause behavior, and layered/click-through window styles. It writes `bin\demo-preview.png` for inspection. Tests do not attach to CS2. `-SkipTests` compiles without running them.

## Source layout

`src/Game.cs` owns attachment, entity traversal, and sampling. `src/Memory.cs` owns the read-only Windows handle. `src/Core.cs` owns frame data and projection. `src/Renderer.cs` draws player information. `src/OverlayWindow.cs` owns the transparent window, tray controls, and hotkeys. `src/Demo.cs` provides the synthetic scene. `update-offsets.ps1` imports JSON data only.

API references: [ReadProcessMemory](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-readprocessmemory), [layered windows](https://learn.microsoft.com/en-us/windows/win32/winmsg/window-features#layered-windows), and [RegisterHotKey](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-registerhotkey).
