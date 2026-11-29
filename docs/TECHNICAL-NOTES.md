# Technical notes: how the bugs were found

Evidence for anyone verifying the fix or reporting it to ASUS. All paths are Armoury Crate defaults. For the plain-language version, see the [README](../README.md#whats-going-on).

[Architecture](#architecture-as-observed) · [Bug 1](#bug-1-uploads-fail-instantly-error--1-at-cropimage) · [Bug 2](#bug-2-a-2-second-stall-per-progress-report) · [Bug 3](#bug-3-the-overlay-stays-at-0) · [Ruled out](#what-is-not-the-cause) · [How the fix works](#how-the-fix-works) · [Media formats](#media-format-measurements) · [Logs](#log-locations)

Tested on ROG RYUJIN III EXTREME (USB `VID_0B05&PID_1BCB`), Armoury Crate 6.7.6.0, ASUS Framework 4.2.6.0, AIOFan SDK 3.00.36 / HAL 1.5.10.0, Ryujin III page 4.03.27 (page id `7115`), Windows 11.

---

## Architecture (as observed)

<img src="images/architecture.png" alt="Upload path as observed: Ryujin page to ASUS Framework on port 1042, which starts the AIO SDK; the SDK drives the HAL and the cooler over USB, posts every progress step to 127.0.0.1:1043 where nothing listens (about 2 s refused), and writes the real percentage only to its own log" width="100%">

The same thing as text:

```
Ryujin page (WebView, http://127.0.0.1:1042, View\<pageId>\index.js)
   │  HTTP API / WebSocket (role=devicePage)
ASUS Framework (asus_framework.exe, listens 127.0.0.1:1042) ── modules\aio\index.js
   │  forks an SDK child process via ac_node_addon.node
ArmouryAIOSDK.dll (AIOFan SDK 3.00.36) ── AacAIOFanHal (HAL 1.5.10.0) ── USB (WinUSB/HID) ── cooler
   └─ progress callback ──► https://127.0.0.1:1043/alert?msg=<cmd 31 XML>   ← nothing listens here
```

---

## Bug 1: uploads fail instantly (error -1 at `[cropImage]`)

**Symptom.** Uploading a JPG, GIF or GIPHY image fails immediately with error `-1` at `[cropImage]`. Some users see this; others don't.

**Cause.** The Ryujin page tells the AIO module to save converted media into a model-specific folder:

```
C:\Program Files (x86)\ASUS\ArmouryDevice\view\externalFiles\aio\RYUJIN_III_EXTREME
```

- The page bundle declares `saveImageFilePath:"externalFiles\\aio\\RYUJIN_III_EXTREME"`. The AIO module resolves it to `<ArmouryDevice>\view\externalFiles\aio\RYUJIN_III_EXTREME`.
- On affected PCs that folder doesn't exist, and the media step can't create it or write to it under `Program Files` without admin rights. The resize/convert step then fails and the page reports error `-1`.
- Process Monitor showed the media step failing on that path. Creating the folder and giving the user Modify rights on it fixed the import immediately.

**Reproducibility.** On the test PC this can't be reproduced on demand any more, because ASUS software sometimes recreates the folder. There's no recording of it for that reason.

---

## Bug 2: a 2-second stall per progress report

**Symptom.** Every upload waits about 2 seconds after each progress update. A small 50 KB picture takes ~30 s; an animation can take many minutes.

The cooler's SDK (`ArmouryAIOSDK.dll`) reports upload progress itself. For each step it makes an HTTPS request to:

```
https://127.0.0.1:1043/alert?msg=<root><device_type key="5"><device key="7115"><cmd>31</cmd><progress>N</progress>…
```

ASUS's own AIO module declares ports `{http: "1042", https: "1043"}`, but on affected installs the Framework only ever listens on 1042. On Windows, connecting to a localhost port with nothing listening isn't instant: it takes about **2 seconds** to fail, because Windows retries a refused connection. The report is made inside the transfer loop, so **the upload waits about 2 seconds after every report**:

- Small files report every 4 KB. A 48 KB JPG makes 12 reports: about 25 s of waiting for about 1 s of real transfer.
- Large files report about once per 1%: about 100 reports, roughly 4 extra minutes.

### Evidence chain

```mermaid
flowchart TD
    A["Uploads stall about 2 s per step"] --> B["HAL log: about 62 ms USB write, then about 2,230 ms idle after each progress report"]
    B --> C["SDK log: TransProgressEvent line written right before every stall"]
    C --> D["ArmouryAIOSDK.dll strings: https://127.0.0.1:1043/alert?msg= and cmd 31"]
    D --> E["modules\aio\index.js declares http 1042 and https 1043"]
    E --> F["Framework log only says: listening on port 1042"]
    F --> G["Nothing listens on 1043. A test connect is refused after 2,033 to 2,059 ms"]
    G --> H["Test: answer 1043 locally. Idle drops to 6 to 52 ms"]
```

Details:

- Strings in `ArmouryAIOSDK.dll` include `https://127.0.0.1:1043/alert?msg=` and `"><cmd>31</cmd><progress>`. The DLL embeds libcurl.
- `modules\aio\index.js` contains `ports:{http:"1042",https:"1043"}`.
- The Framework log only ever records `[Server] listening on port 1042`, never 1043.
- `Get-NetTCPConnection -LocalPort 1043 -State Listen` returns nothing. A TcpClient connect to 127.0.0.1:1043 fails after **2,033–2,059 ms** (the normal Windows retry behaviour for a refused connection).
- The SDK log line `[TransProgressEvent][<pid>] N / total (P%)` is written right before the callback. The stall follows it every time.

HAL log (`ARMOURY CRATE Diagnosis\AacAIOFanSetup\<date>.log`), per 4 KB chunk (`WriteMediaFileToDevice In → Out`):

| | USB write | Idle before next chunk |
|---|---|---|
| no listener on 1043 | ~62 ms | **~2,230 ms** after every progress report |
| shim answering 1043 | ~62 ms | 6–52 ms |

### Measured results

| | Before | With the fix |
|---|---|---|
| USB write of one 4 KB chunk | ~62 ms | ~62 ms (unchanged) |
| Pause after each progress report | **~2,230 ms** | 6–52 ms |
| 48,796-byte JPG, data transfer | ~25.5 s (29.6 s total) | **1.15 s** (3.0 s total) |
| Refused connect to 127.0.0.1:1043 | 2,033–2,059 ms | n/a (answered) |
| `samples/ryujin-test.jpg`, start to finish | about 30 s at 0% | about 3 s, counter climbing |
| `samples/ryujin-test-loop.mp4` (4 s clip, about 1.6 MB after conversion) | several minutes at 0% | about 41–50 s, counter climbing |
| GIF added from GIPHY | — | about 55 s, counter climbing |

**Device limit.** With the stall gone, the cooler itself sets the pace: about 60 ms per 4 KB USB write (about 58 ms write plus 30–65 ms HAL overhead per chunk in the logs), which works out to roughly **38–46 KB/s** in practice. That's device/firmware-bound and can't be fixed locally.

---

## Bug 3: the overlay stays at 0%

Same root cause as Bug 2. Because nothing receives the reports, nothing passes them to the page.

- The page's `xmlEventHandler` handles `cmd 31` (`AIO_UPLOADIMAGE_PROGRESS`) as URI-encoded XML on the `devicePage` socket and calls `setAppMask({type:"loading", content:"N%"})`.
- Because the callback never reaches the Framework, no `cmd 31` is ever relayed. The Framework logs every socket relay (`X -> Y, cmd N`), and none appear during uploads.
- The device service's `handleSDKEvent` is an empty function in this build.
- The real percentages exist only in `C:\ProgramData\ASUS\ARMOURY CRATE Diagnosis\AIOFanSDK\<date>.log`, in lines like `[TransProgressEvent][7115] 4096 / 48796 (8%)`.
- The `[object WebSocket] broadcast target not fount` message is the page's own `GET_INIT_STATUS` broadcast (`WEBSOCKET_TARGET_NOT_FOUND`, cmd 20000) and is unrelated.

---

## What is *not* the cause

- **USB cable, port or hub.** The tested cooler was on a direct chipset root hub port; data interface on WinUSB, HID interface on HidUsb.
- **The cooler being slow.** It accepts a 4 KB chunk in ~60 ms; real uploads run at about 38–46 KB/s once the stall is gone.
- **Media conversion.** A 15 MB GIF converted in about 30 s.
- **Firmware.**
- **The log message `broadcast target not fount`.** That's the page's own startup message failing (see Bug 3).
- **Calling `setProgressNotification` (function 31) before `mediaTransfer`.** The SDK accepts the call and does nothing. `MediaTransfer` registers its HAL notify function internally on every transfer.

---

## How the fix works

<img src="images/how-it-works.png" alt="Before: each progress report waits about 2 s for a port nobody is listening on, and the page stays at 0%. With the fix: a local shim answers in milliseconds, and a progress feed on 127.0.0.1:1044 gives the page the real percentage read from the SDK log" width="100%">

- **Media folder (Bug 1):** created if missing, with Modify for the installing user on that one folder.
- **Callback shim (Bugs 2 and 3):** `RyujinProgressShim.ps1` listens on `127.0.0.1:1043`, accepts each progress report and closes it immediately, so the SDK's request fails in milliseconds instead of ~2 s. It follows the AIOFanSDK log (read-only) and serves the real progress as JSON at `http://127.0.0.1:1044/progress`, with CORS limited to the Armoury Crate page origin (`http://127.0.0.1:1042` / `http://localhost:1042`).
- **Overlay (Bug 3):** `RyujinProgressOverlay.js`, loaded by one `<script>` tag in the Ryujin page's `index.html`. While the upload mask shows "NN%", it replaces that number with the value from the shim, puts the original text back afterwards, and does nothing if the shim isn't running.
- **Version lock:** the installer records the exact `asus_framework.exe` and `ArmouryAIOSDK.dll` builds (version, size, date) in `approved-versions.json`. On any mismatch the shim won't start, or steps aside within about a minute if running (never mid-upload), so it can never hold port 1043 if ASUS starts listening there.
- **Lifecycle:** scheduled task "RyujinFix progress shim", at sign-in plus a 5-minute keep-alive, single instance (per-user named mutex), launched in the headless console host (`conhost.exe --headless`) so there's no window.

Every file and setting it touches is listed in [SECURITY.md](../SECURITY.md).

---

## Media format measurements

Same 40 frames, uploaded in different formats:

| Uploaded as | Converted MJPEG AVI | Per frame | Upload time |
|---|---|---|---|
| GIF 320×240 | 4,533,944 B | 113 KB | 143 s |
| GIF 640×480, no dither | 4,590,954 B | 115 KB | 99 s |
| MP4 640×480 H.264 | 1,461,598 B | 37 KB | 35 s |

ASUS's GIF path (`RotateResizeGIF` → `_tmp.gif` → `ConvertGIFtoAVI`) adds full-resolution dither noise that inflates every JPEG frame. The MP4 path doesn't. Armoury Crate converts everything to MJPEG AVI at 640×480 (max 2,000 frames).

Real example, the same 15-second animation: original GIF at 20 fps converted to 33.5 MB and took 14 min 47 s (before the fix, shim mostly down); a 12 fps MP4 converted to 6.85 MB and took 3 min 0 s with the full fix.

---

## Log locations

- SDK: `C:\ProgramData\ASUS\ARMOURY CRATE Diagnosis\AIOFanSDK\<date>.log`
- HAL: `...\AacAIOFanSetup\<date>.log`
- Framework / page: `...\Framework\<hash>\Framework.05.<date>.log`, `View.05.<date>.log`
- Framework start-up: `Framework.00.<date>.log`
- This fix: install logs in `C:\ProgramData\RyujinFix\install-log-*.txt`; helper logs and `shim-status.txt` in `%LOCALAPPDATA%\RyujinFix\logs`
