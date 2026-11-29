<p align="center">
  <img src="docs/images/banner.png" alt="Ryujin III Armoury Crate LCD upload fix: uploads work again, up to 20x faster, real upload progress" width="100%">
</p>

# ROG Ryujin III + Armoury Crate: fix for failed LCD uploads, slow transfers, and the stuck "0%"

<p align="center">
  <a href="https://github.com/COVADigital/RyujinIII-ArmouryCrate-Fix/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/COVADigital/RyujinIII-ArmouryCrate-Fix?color=ff2840&label=release"></a>
  <img alt="Windows 10/11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0b0c10?logo=windows&logoColor=white">
  <img alt="PowerShell 5.1+" src="https://img.shields.io/badge/PowerShell-5.1%2B-0b0c10?logo=powershell&logoColor=white">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-0b0c10"></a>
  <img alt="Unofficial, not affiliated with ASUS" src="https://img.shields.io/badge/unofficial-not%20affiliated%20with%20ASUS-555">
</p>

**Unofficial community workaround. Not made, tested or endorsed by ASUS.** It changes only what's described below. All changes are logged and reversible with the included uninstaller. Please read the scripts before running them. They're plain PowerShell and short.

## Do you have these problems?

- Uploading a JPG, GIF or GIPHY image to the Ryujin III LCD fails immediately (error `-1`).
- Uploads crawl. A small 50 KB picture takes ~30 seconds, and an animation can take many minutes.
- The upload overlay sits at **0%** the whole time, even though the upload is progressing.

Run **`1-Check.cmd`** first. It's read-only, changes nothing, needs no admin, and tells you which of these issues your PC has.

## Tested on

| Component | Version |
|---|---|
| Armoury Crate | 6.7.6.0 |
| ASUS Framework Service (`ArmouryDevice`) | 4.2.6.0 |
| AIOFan SDK / AIO HAL | 3.00.36 / 1.5.10.0 |
| Ryujin III page | 4.03.27 (page id `7115`) |
| Cooler | ROG RYUJIN III EXTREME (USB `VID_0B05&PID_1BCB`) |
| OS | Windows 11, Windows PowerShell 5.1 |

Other Ryujin III models are detected automatically (any device page named `ROG RYUJIN…`), but only the EXTREME was tested. The installer checks what it finds and skips anything that doesn't look as expected.

## What's broken, and why

![How the bug and the fix work](docs/images/how-it-works.png)

### Bug 1: uploads fail instantly (error -1 at `[cropImage]`)

The Ryujin page tells the AIO module to save converted media into a model-specific folder:

```
C:\Program Files (x86)\ASUS\ArmouryDevice\view\externalFiles\aio\RYUJIN_III_EXTREME
```

On affected PCs that folder doesn't exist, and the media step can't create or write to it under `Program Files` without admin rights. The resize/convert step then fails and the page reports error `-1`. Creating the folder and giving the user Modify rights on it was confirmed to fix the import. Process Monitor and the bundled JavaScript (`saveImageFilePath:"externalFiles\\aio\\RYUJIN_III_EXTREME"`) confirm the exact path.

### Bug 2: every upload stalls about 2 seconds per progress update

The cooler's SDK (`ArmouryAIOSDK.dll`) reports upload progress itself. For each step it makes an HTTPS request to:

```
https://127.0.0.1:1043/alert?msg=<root><device_type key="5"><device key="7115"><cmd>31</cmd><progress>N</progress>…
```

ASUS's own AIO module declares ports `{http: "1042", https: "1043"}`. But on affected installs the framework only ever listens on 1042; its log says `listening on port 1042` and never mentions 1043. Nothing answers on 1043.

On Windows, connecting to a localhost port with nothing listening isn't instant: it takes about **2 seconds** to fail, because Windows retries a refused connection. The progress report runs inside the transfer loop, so **the upload waits about 2 seconds after every report**:

- Small files report every 4 KB. A 48 KB JPG makes 12 reports, so about 25 s of waiting for about 1 s of real transfer.
- Large files report about once per 1%, so about 100 reports and roughly 4 extra minutes.

Measured on a real system:

| | Before | With the fix |
|---|---|---|
| USB write of one 4 KB chunk | ~62 ms | ~62 ms (unchanged) |
| Pause after each progress report | **~2,230 ms** | 6–52 ms |
| 48,796-byte JPG, data transfer | ~25.5 s | **1.15 s** |
| Refused connect to 127.0.0.1:1043 | 2,033–2,059 ms | n/a (answered) |

![Measured upload times before and after the fix](docs/images/speed-comparison.png)

### Bug 3: the overlay stays at 0%

Same root cause. Because nothing receives those reports, nothing ever passes them to the page. The page does have a handler for "upload progress" (`cmd 31`), but it never gets a message. The real percentages exist only in `C:\ProgramData\ASUS\ARMOURY CRATE Diagnosis\AIOFanSDK\<date>.log`, in lines like `[TransProgressEvent][7115] 4096 / 48796 (8%)`.

### What is *not* the cause

- USB cable, port or hub. The tested cooler was on a direct chipset port using WinUSB.
- The cooler being slow. It accepts a 4 KB chunk in ~60 ms; real uploads run at about **38–46 KB/s** once the stall is gone.
- Media conversion. A 15 MB GIF converted in about 30 s.
- Firmware.
- The log message `broadcast target not fount`. That's the page's own startup message failing and is unrelated.

## What the fix does

`2-Install.cmd` asks for administrator rights once, then does the following. You can skip any part with `-SkipMediaFolder`, `-SkipShim` or `-SkipOverlay`.

0. **Backs up your cooler configs first** and checks the copies' hashes. The folders are `ProgramData\ASUS\Framework\aioFan` and `ProgramData\ASUS\ArmourySDK\AIOFan`. The fix never edits them; the backup is just a safety net. It **refuses to run while an upload is in progress**.
1. **Media folder (Bug 1).** Creates the exact folder the page asks for, if it's missing. It gives **your account only** Modify rights on **that one folder**, nothing above it.
2. **Callback shim (Bugs 2 and 3).** Installs `RyujinProgressShim.ps1` to `C:\ProgramData\RyujinFix\bin`. That folder is writable by administrators only. A scheduled task named **"RyujinFix progress shim"** starts it with **no window** (Windows' headless console), as you (not elevated), at sign-in, and checks on it **every 5 minutes**: if it ever stopped, it's restarted; if it's running, nothing happens. You never need to start it yourself, and it doesn't matter when Armoury Crate starts or restarts. It:
   - listens on `127.0.0.1:1043`, accepts each progress report and closes it immediately, so the SDK's request fails in milliseconds instead of about 2 seconds;
   - follows the AIOFanSDK log (read-only) and offers the real progress as JSON at `http://127.0.0.1:1044/progress`, readable only by the Armoury Crate page (`127.0.0.1:1042`);
   - binds to loopback only, so it's never reachable from the network, and refuses to start if 1043 or 1044 is already in use;
   - **is locked to the Armoury Crate builds it was installed on.** The installer records the exact `asus_framework.exe` and `ArmouryAIOSDK.dll` builds (version, size, date). After any Armoury Crate update the shim won't start, and if it's already running it steps aside within about a minute (never mid-upload), so it can never hold port 1043 if ASUS fixes the bug by listening there themselves. Run `1-Check.cmd` after an update: if the bugs are back, re-run `2-Install.cmd` to re-approve; if they're gone, ASUS fixed it, so run `3-Uninstall.cmd`.
3. **Overlay (Bug 3).** Copies `RyujinProgressOverlay.js` into the Ryujin page folder and adds **one `<script>` tag** to that page's `index.html`. The original is backed up first.
   - While the upload mask shows "NN%", the script replaces that one number with the real percentage from the shim.
   - It changes nothing else, puts the original text back afterwards, and does nothing if the shim isn't running.

**Not touched:** fan/pump curves and profiles, firmware, drivers, ASUS services or DLLs, antivirus, Windows Firewall, or any other ASUS page.

After installing, **close Armoury Crate completely and open it again** (tray icon → Exit, then reopen). The overlay only loads when Armoury Crate starts; switching to Dashboard and back to the cooler is not enough. The uploads get faster right away either way.

## Install

1. Download the repository as a zip (**Code → Download ZIP**, or from Releases), then right-click the zip → **Properties** → tick **Unblock**, before extracting.
2. Run `1-Check.cmd` and read the result.
3. Run `2-Install.cmd`, approve the admin prompt, and read the summary. A log is saved in `C:\ProgramData\RyujinFix`.
4. **Close Armoury Crate completely and open it again**, go to the Ryujin page and upload **`samples\ryujin-test.jpg`** (Upload file → browse to the extracted folder). The overlay should count up and the upload should finish in about 3 seconds; without the fix it sits at 0% for around 30 seconds.

## Uninstall

Run `3-Uninstall.cmd`. A copy is also kept at `C:\ProgramData\RyujinFix\Uninstall-RyujinFix.ps1`. It:

- removes the scheduled task and stops the shim;
- removes the overlay tag and script (only its own tag, so it's safe even if ASUS has updated the page);
- deletes the program files;
- keeps the media folder, because uploads need it. Add `-RemoveMediaPermission` to also remove the folder permission, which brings Bug 1 back;
- keeps your config backups. Add `-RemoveBackups` to delete them.

## After an Armoury Crate update

Updates can undo parts of this fix, and the shim **deliberately switches itself off** after any update (see the version lock above). Nothing breaks; at worst you're back to the original bugs. Do this after every Armoury Crate, AIO plugin or ASUS framework update:

1. **Let the update finish** and restart the PC if Armoury Crate asks. Don't do this during a media upload.
2. **Run `1-Check.cmd`** (read-only) and read its last lines:

| `1-Check` says | Meaning | What to do |
|---|---|---|
| All `[OK]`, version lock matches | The update didn't touch anything relevant | Nothing |
| `version lock: … changed` **and** nothing on 1043 / a refused connect of ~2,000 ms | ASUS updated but the bug is still there | **Re-run `2-Install.cmd`** |
| `version lock: … changed` but **1043 answered by an ASUS program** | ASUS now handles progress themselves, so this fix is probably no longer needed | Upload a small JPG to confirm the overlay counts up and it's fast, then **run `3-Uninstall.cmd`** |
| `media folder MISSING` | The update reset the media folder (error -1 is back) | **Re-run `2-Install.cmd`** |
| `overlay installed : False` | The update replaced the Ryujin page (overlay back to 0%) | **Re-run `2-Install.cmd`** |

3. **If you re-ran the installer:** close Armoury Crate completely, open it again, and upload `samples\ryujin-test.jpg`. The overlay should count up, and the upload should take a few seconds.

Re-running `2-Install.cmd` is always safe. It's built to be run again:

- it backs up your cooler configs again (a new dated folder) before changing anything;
- it re-creates only what's missing: the folder and permission, the page hook (after checking the new page still has the expected layout; if not, it skips the overlay and tells you), and the shim task;
- it records the new ASUS builds as approved, so the shim starts again;
- it never touches fan/pump settings.

You don't need to uninstall first. If the installer says the page layout is unexpected, the overlay is skipped but the speed fix still works; please report your Armoury Crate version so the package can be updated.

## Making uploads faster

Even with the fix, the cooler itself limits uploads to roughly **38–46 KB/s** in practice (4 KB per USB command, ~60 ms each, plus processing overhead), so the only remaining lever is **smaller files**.

**Upload MP4, not GIF.** Armoury Crate converts everything into an MJPEG AVI at 640×480 (each frame a separate JPEG; max 2,000 frames). Its GIF conversion adds heavy pixel noise that roughly triples every frame's size. Measured with the **same 40 frames**:

| Uploaded as | Converted size | Per frame | Upload time |
|---|---|---|---|
| GIF 320×240 | 4.53 MB | 113 KB | 143 s |
| GIF 640×480, no dither | 4.59 MB | 115 KB | 99 s |
| **MP4 640×480 (H.264)** | **1.46 MB** | **37 KB** | **35 s** |

Pre-sizing or de-dithering a GIF doesn't help; converting it to MP4 does. Real example, same 15-second animation:

| Uploaded as | Converted size | Upload time |
|---|---|---|
| Original GIF, 20 fps (before the fix) | 33.5 MB | 14 min 47 s |
| MP4, 12 fps (with the fix) | 6.85 MB | **3 min 0 s** |

Convert a GIF with [ffmpeg](https://ffmpeg.org) (or any video converter that outputs H.264 MP4):

```
ffmpeg -i input.gif -vf "fps=12,scale=640:480:flags=lanczos,format=yuv420p" -c:v libx264 -crf 16 -preset slow -an output.mp4
```

Drop `fps=12,` to keep the original frame rate. Use 640×480 (4:3) so the crop box covers the whole clip.

Other tips:
- **Fewer frames is the next biggest win.** Trim to a short loop; 12–15 fps usually looks fine on the LCD.
- **Built-in animations upload instantly** because they're already stored on the cooler. Only custom media goes through the slow path.
- Don't switch pages or close Armoury Crate while an upload runs, and don't kill ASUS services mid-upload: the transfer restarts from zero.

## FAQ

**Is this safe?** It's small, local and reversible, but it does change files under `Program Files` (one `index.html` tag, one new JS file, one folder permission). Read the scripts. If an ASUS update replaces the page, the overlay simply disappears; re-run the installer if you want it back.

**My antivirus complains.** These are unsigned PowerShell scripts that create a scheduled task and listen on localhost, which some tools flag generically. **Don't disable your antivirus or add exclusions for this.** Review the code instead, or don't use it.

**Do I have to run anything before each upload?** No. The helper runs in the background from sign-in, and the keep-alive restarts it within 5 minutes if it ever stops. If the overlay stays at 0% and uploads are slow again, run `1-Check.cmd`: it tells you whether the helper is running and how to start it right away (`schtasks /run /tn "RyujinFix progress shim"`). On v1.0.0, re-run `2-Install.cmd` to get the keep-alive.

**I see a PowerShell or Terminal window for the helper.** That's v1.0.0/1.0.1 on a PC where Windows Terminal is the default terminal. Minimize it (closing it stops the helper) and re-run `2-Install.cmd` from v1.0.2 or later; the helper then runs with no window at all.

**Uploads are fast now, but the counter still says 0%.** Armoury Crate was already open when you installed. Close it completely (tray icon → Exit) and open it again. Switching pages inside Armoury Crate doesn't reload the Ryujin page. `1-Check.cmd` warns about this too.

**Does it work without the overlay?** Yes. The shim alone removes the stall. Progress also appears in `%LOCALAPPDATA%\RyujinFix\logs`.

**What happens when Armoury Crate updates?** The shim switches itself off (version lock, see above). An update may also replace the Ryujin page, which removes the overlay hook (harmless: you just see 0% again), or reset the media folder. Run `1-Check.cmd`: it shows exactly what's still in place. Re-run `2-Install.cmd` if the bugs are still there, or `3-Uninstall.cmd` if ASUS fixed them.

## Reporting it to ASUS

Suggested summary for ASUS support:

> Armoury Crate 6.7.6.0 / ASUS Framework 4.2.6.0 / AIOFanSDK 3.00.36 with ROG Ryujin III Extreme:
> (1) `view\externalFiles\aio\RYUJIN_III_EXTREME` is not created, so media import fails with -1 at cropImage;
> (2) ArmouryAIOSDK.dll posts progress to `https://127.0.0.1:1043/alert`, but the framework only listens on 1042, so each progress callback blocks ~2 s on a refused connection (small-file transfers about 20× slower) and `cmd 31` never reaches the device page (overlay stuck at 0%).

## Files

| File | Purpose |
|---|---|
| `1-Check.cmd` / `Test-RyujinIssue.ps1` | Read-only diagnosis |
| `2-Install.cmd` / `Install-RyujinFix.ps1` | Installer (self-elevating) |
| `3-Uninstall.cmd` / `Uninstall-RyujinFix.ps1` | Uninstaller |
| `files/RyujinProgressShim.ps1` | Local callback listener and progress feed |
| `files/RyujinProgressOverlay.js` | Page script that shows real progress |
| `samples/ryujin-test.jpg` | 640×480 test image (57 KB) for checking the fix. Original artwork, MIT-licensed like the rest of the repo |
| `samples/ryujin-test-loop.mp4` | 4-second 640×480 / 15 fps test clip, an example of the video format that uploads fastest |
| `docs/TECHNICAL-NOTES.md` | How the bugs were found (evidence, log locations) |
| `SECURITY.md` | Exactly what the package changes and why |

Use at your own risk; no warranty. Armoury Crate, ROG and Ryujin are trademarks of ASUSTeK Computer Inc.; this project is not affiliated with ASUS.
