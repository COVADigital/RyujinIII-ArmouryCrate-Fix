# Changelog

## Unreleased – Checker

- **Checker:** no longer prints a red `Sort-Object … "StartTime": "Access is denied"` error when run without admin rights while Armoury Crate runs elevated. In that case it skips the "started after the overlay" check quietly, as intended.
- Only `Test-RyujinIssue.ps1` changed; no reinstall needed.

## Unreleased – Docs

- **README redesign** for non-technical readers: before/after hero, symptom checklist, "Fix it in 5 steps" with a screen recording per step, plain-language explanation, safety summary, and an after-update decision tree. Diagrams: Mermaid (upload sequence, helper lifecycle, after-update flow) and two diagram-design figures (what the fix changes; upload path as observed).
- **Explainer video:** a narrated, captioned 1:41 overview (`docs/media/explainer.mp4`, 1080p, about 6 MB), linked from the README by a poster image under the hero clip.
- **New `docs/WALKTHROUGH.md`:** the full recorded walkthrough on one page.
- **`docs/TECHNICAL-NOTES.md`** restructured with the architecture diagram and an evidence chain; now also holds the per-bug detail that moved out of the README.
- **`SECURITY.md`:** a table of every change (path, what, why, how it's undone).
- **Two new README diagrams:** what `2-Install.cmd` checks before each change (in "Is it safe?"), and a "Something not right?" troubleshooting chart that maps each symptom to the `1-Check.cmd` line and the fix.
- **Media:** optimized recordings in `docs/media/` (each under 4 MB, personal details blurred). `docs/media/`, `docs/images/` and `docs/diagrams/` are excluded from release zips via `.gitattributes`. The unedited recordings (`Assets/`) were removed from the repository and its history.
- No change to the scripts; no reinstall needed.

## 1.0.5 — 2026-11-29

- **"Restart Armoury Crate" after installing.** Armoury Crate keeps the Ryujin page loaded in memory, so switching to Dashboard and back doesn't load the overlay. The installer now ends with a highlighted reminder to close and reopen Armoury Crate (window stays up 20 s), and the README steps say the same.
- **Checker:** warns when Armoury Crate has been running since before the overlay was installed (the cause of "fast uploads but still 0%").
- Uninstaller message updated the same way.

## 1.0.4 — 2026-11-29

- **Test samples:** `samples/ryujin-test.jpg` (640×480, 57 KB) and `samples/ryujin-test-loop.mp4` (4 s, 640×480, 15 fps). The install steps now use the JPG as the standard check: about 3 seconds with the counter climbing when the fix is active, versus about 30 seconds stuck at 0% without it.
- No change to the scripts; no reinstall needed.

## 1.0.3 — 2026-11-29

- Installer and uninstaller windows now **close by themselves after 10 seconds**, with a visible countdown. Press Enter to close sooner. Before, they waited for Enter indefinitely.

## 1.0.2 — 2026-11-29

- **No window, ever.** The helper now starts inside Windows' headless console host (`conhost.exe --headless`). Before, on Windows 11 with Windows Terminal as the default terminal, `-WindowStyle Hidden` was ignored and a PowerShell window stayed open (closing it stopped the helper until the keep-alive restarted it). Older Windows builds fall back to the previous hidden-window launch.
- **Checker:** reports whether the helper starts windowless, and marks the status line "last known" when that process is no longer running (for example after it was force-closed).
- **Upgrade:** re-run `2-Install.cmd`. Settings, backups, overlay and approved builds are kept.

## 1.0.1 — 2026-11-29

Self-healing background helper. Found during demo recording: the shim stopped after Armoury Crate was restarted, and stayed off until the next sign-in. Uploads went back to being slow and stuck at 0%.

- **Keep-alive:** the scheduled task now also runs every 5 minutes. If the shim is running, nothing happens (single instance + `IgnoreNew`). If it stopped for any reason, it's back within 5 minutes, with no need to sign out or reboot.
- **Single instance:** the shim holds a per-user named mutex, so extra starts exit immediately.
- **Survives errors:** an unexpected error in one pass of the main loop is logged and skipped; only 50 in a row stop it. Any stop is logged with its reason (`Stopped: …` / `CRASHED: …`).
- **Status file:** `%LOCALAPPDATA%\RyujinFix\logs\shim-status.txt` always holds the latest state (RUNNING / STOPPED / OFF (version lock)), and keep-alive retries don't create new log files.
- **Checker:** `1-Check.cmd` now asks the helper directly whether it's running, shows whether the keep-alive is installed, and prints the status and last log line, with the one-line command to start it.
- **Upgrade:** re-run `2-Install.cmd`. Your approved Armoury Crate builds, backups, overlay and media folder are kept.

## 1.0.0 — 2026-11-28

First public version. Tested on ROG RYUJIN III EXTREME with Armoury Crate 6.7.6.0, ASUS Framework 4.2.6.0, AIOFan SDK 3.00.36 / HAL 1.5.10.0, Windows 11.

- Media folder fix for import error -1 at `[cropImage]`.
- Callback shim on 127.0.0.1:1043 that removes the ~2 s stall per progress report (small-file uploads ~20× faster).
- Progress overlay for the stuck "0%" (shim feed on 127.0.0.1:1044, readable only by the Armoury Crate page).
- Version lock: the shim only runs on the ASUS builds it was installed on, and steps aside after updates.
- Read-only checker, self-elevating installer with config backup, and a state-based uninstaller.
- README: measured GIF vs MP4 results, and steps for after an Armoury Crate update.
