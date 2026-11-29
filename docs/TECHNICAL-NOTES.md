# Technical notes: how the bugs were found

This is evidence for anyone verifying the fix or reporting it to ASUS. All paths are Armoury Crate defaults.

## Architecture (as observed)

```
Ryujin page (WebView, http://127.0.0.1:1042, View\<pageId>\index.js)
   │  HTTP API / WebSocket (role=devicePage)
ASUS Framework (asus_framework.exe, listens 127.0.0.1:1042) ── modules\aio\index.js
   │  forks an SDK child process via ac_node_addon.node
ArmouryAIOSDK.dll (AIOFan SDK 3.00.36) ── AacAIOFanHal (HAL 1.5.10.0) ── USB (WinUSB/HID) ── cooler
   └─ progress callback ──► https://127.0.0.1:1043/alert?msg=<cmd 31 XML>   ← nothing listens here
```

## Bug 1: missing media folder

- The page bundle declares `saveImageFilePath:"externalFiles\\aio\\RYUJIN_III_EXTREME"`. The AIO module resolves it to `<ArmouryDevice>\view\externalFiles\aio\RYUJIN_III_EXTREME`.
- Process Monitor showed the media step failing on that path. Creating it and giving the user Modify rights fixed import immediately.

## Bug 2: 2-second stall per progress callback

Evidence:
- Strings in `ArmouryAIOSDK.dll` include `https://127.0.0.1:1043/alert?msg=` and `"><cmd>31</cmd><progress>`. The DLL embeds libcurl.
- `modules\aio\index.js` contains `ports:{http:"1042",https:"1043"}`.
- The Framework log only ever records `[Server] listening on port 1042`.
- `Get-NetTCPConnection -LocalPort 1043 -State Listen` returns nothing. A TcpClient connect to 127.0.0.1:1043 fails after **2,033–2,059 ms** (the normal Windows retry behaviour for a refused connection).

HAL log (`ARMOURY CRATE Diagnosis\AacAIOFanSetup\<date>.log`), per 4 KB chunk (`WriteMediaFileToDevice In → Out`):

| | USB write | Idle before next chunk |
|---|---|---|
| no listener on 1043 | ~62 ms | **~2,230 ms** after every progress report |
| shim answering 1043 | ~62 ms | 6–52 ms |

The SDK log line `[TransProgressEvent][<pid>] N / total (P%)` is written right before the callback. The stall follows it every time.

## Bug 3: overlay stuck at 0%

- The page's `xmlEventHandler` handles `cmd 31` (`AIO_UPLOADIMAGE_PROGRESS`) as URI-encoded XML on the `devicePage` socket and calls `setAppMask({type:"loading", content:"N%"})`.
- Because the callback never reaches the Framework, no `cmd 31` is ever relayed. The Framework logs every socket relay (`X -> Y, cmd N`), and none appear during uploads.
- The device service's `handleSDKEvent` is an empty function in this build.
- The `[object WebSocket] broadcast target not fount` message is the page's own `GET_INIT_STATUS` broadcast (`WEBSOCKET_TARGET_NOT_FOUND`, cmd 20000) and is unrelated.

## Things that were ruled out

- **Calling `setProgressNotification` (function 31) before `mediaTransfer`.** The SDK accepts the call and does nothing. `MediaTransfer` registers its HAL notify function internally on every transfer.
- **USB topology.** Direct chipset root hub port; data interface on WinUSB, HID interface on HidUsb.

## Media format measurements (same 40 frames)

| Uploaded as | Converted MJPEG AVI | Per frame |
|---|---|---|
| GIF 320×240 | 4,533,944 B | 113 KB |
| GIF 640×480, no dither | 4,590,954 B | 115 KB |
| MP4 640×480 H.264 | 1,461,598 B | 37 KB |

ASUS's GIF path (`RotateResizeGIF` → `_tmp.gif` → `ConvertGIFtoAVI`) adds full-resolution dither noise that inflates every JPEG frame. The MP4 path doesn't.

## Log locations

- SDK: `C:\ProgramData\ASUS\ARMOURY CRATE Diagnosis\AIOFanSDK\<date>.log`
- HAL: `...\AacAIOFanSetup\<date>.log`
- Framework / page: `...\Framework\<hash>\Framework.05.<date>.log`, `View.05.<date>.log`
- Framework start-up: `Framework.00.<date>.log`
