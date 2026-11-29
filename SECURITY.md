# Security notes

What this package changes, why, and how each change is undone. The scripts are short and plain text on purpose, so you can check every line below against them.

## At a glance

- **Admin rights once.** `2-Install.cmd` asks for administrator rights once, for the three changes under `Program Files` and the scheduled task. The helper itself runs as you, **not elevated**.
- **Loopback only.** Two listeners, both bound to **127.0.0.1**: never reachable from the network.
- **One ASUS file edited, by one line.** The only existing ASUS file that changes is the Ryujin page's `index.html` (one `<script>` tag). No ASUS services, DLLs, drivers or firmware, no fan/pump profiles, no antivirus or firewall settings.
- **Backed up first.** Cooler configs are copied and SHA-256-verified before any change; the installer stops if a copy doesn't match.
- **Unsigned scripts.** They're plain PowerShell, short enough to review before running.

## Every change

| Path or item | What | Why | How it's undone |
|---|---|---|---|
| `C:\Program Files (x86)\ASUS\ArmouryDevice\view\externalFiles\aio\<model>` | Created if missing. Your account gets **Modify on this one folder only** (nothing above it). The installer skips any path outside `view\externalFiles\aio`. | Armoury Crate saves converted media here; without it, uploads fail with error `-1`. | Folder is **kept** (it may hold your uploaded media). `3-Uninstall.cmd -RemoveMediaPermission` removes the permission the installer added. |
| `…\ArmouryDevice\View\<pageId>\index.html` (the Ryujin page) | **One** `<script src="RyujinProgressOverlay.js">` tag added. Original backed up and hash-checked first; skipped entirely if the page layout isn't the expected one. | Loads the overlay that shows the real upload percentage. | Uninstaller removes only its own tag from the current file (safe even if ASUS updated the page). Original copy stays in the backup folder. |
| `…\ArmouryDevice\View\<pageId>\RyujinProgressOverlay.js` | New file. Replaces the "NN%" text while an upload runs, puts it back afterwards, does nothing if the helper isn't running. | Fixes the counter stuck at 0%. | Deleted by the uninstaller. |
| `C:\ProgramData\RyujinFix\bin\` | `RyujinProgressShim.ps1` and a copy of the overlay script. Folder permissions: Administrators and SYSTEM full control, Users read/execute only. | So the helper that runs as you can't be modified by non-admin programs. | Deleted by the uninstaller. |
| Scheduled task **"RyujinFix progress shim"** | Runs the helper as the signed-in user, not elevated, in Windows' headless console (no window). Triggers: at sign-in, plus every 5 minutes as a keep-alive. Single instance. | Keeps the helper running without you starting it. | Stopped and removed by the uninstaller (also removes the legacy task name "Ryujin 1043 progress shim" if present). |
| Listener on `127.0.0.1:1043` | Accepts each progress report from the AIO SDK and closes it immediately. Reads and discards the request. | The SDK waits ~2 s per report when nothing answers here. | Gone when the task is removed. |
| Listener on `127.0.0.1:1044` | Serves a small JSON progress object at `/progress`, read from the AIOFanSDK log (read-only). CORS limited to the Armoury Crate page origin (`http://127.0.0.1:1042` / `http://localhost:1042`). | Gives the overlay the real percentage. | Gone when the task is removed. |
| `C:\ProgramData\RyujinFix\approved-versions.json`, `install-state.json` | The exact ASUS builds the fix was approved for (version, size, date), and a record of what was changed. | Version lock: the helper steps aside after any Armoury Crate update. The uninstaller uses the record. | Deleted by the uninstaller. |
| `C:\ProgramData\RyujinFix\backup\<date>\` | Copies of `ProgramData\ASUS\Framework\aioFan` and `ProgramData\ASUS\ArmourySDK\AIOFan`, a `manifest-sha256.txt`, and the original page `index.html`. | Safety net. The fix never edits these configs. | **Kept** by default. `3-Uninstall.cmd -RemoveBackups` deletes them. |
| `C:\ProgramData\RyujinFix\install-log-*.txt`, `Uninstall-RyujinFix.ps1` | Install summary, and a copy of the uninstaller. | Troubleshooting; lets you uninstall without the download. | Kept; delete the `C:\ProgramData\RyujinFix` folder by hand if you want. |
| `%LOCALAPPDATA%\RyujinFix\logs\` | Helper logs and `shim-status.txt` (latest state: RUNNING / STOPPED / OFF (version lock)). | Lets `1-Check.cmd` and you see what the helper is doing. | Kept; delete by hand if you want. |

## Never changed

Antivirus or Windows Firewall settings · ASUS services, DLLs, drivers or firmware · fan and pump curves or profiles · any other Armoury Crate page · anything outside the paths above.

## Reporting a security problem

Please open a GitHub issue **without exploit details**, or contact the maintainer privately.
