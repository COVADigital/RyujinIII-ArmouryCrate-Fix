# Changelog

## 1.0.0 — 2026-11-28

First public version. Tested on ROG RYUJIN III EXTREME with Armoury Crate 6.7.6.0, ASUS Framework 4.2.6.0, AIOFan SDK 3.00.36 / HAL 1.5.10.0, Windows 11.

- Media folder fix for import error -1 at `[cropImage]`.
- Callback shim on 127.0.0.1:1043 that removes the ~2 s stall per progress report (small-file uploads ~20× faster).
- Progress overlay for the stuck "0%" (shim feed on 127.0.0.1:1044, readable only by the Armoury Crate page).
- Version lock: the shim only runs on the ASUS builds it was installed on, and steps aside after updates.
- Read-only checker, self-elevating installer with config backup, and a state-based uninstaller.
- README: measured GIF vs MP4 results, and steps for after an Armoury Crate update.
