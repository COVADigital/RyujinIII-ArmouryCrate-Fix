<div align="center">

<img src="docs/images/banner.png" alt="Ryujin III Armoury Crate LCD upload fix: uploads work again, up to 20x faster, real upload progress" width="100%">

# ROG Ryujin III + Armoury Crate: LCD upload fix

**Cooler screen uploads stuck at 0% and crawling? This small, reversible fix makes a picture upload in about 3 seconds instead of 30, with a counter that actually counts.**

<a href="https://github.com/COVADigital/RyujinIII-ArmouryCrate-Fix/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/COVADigital/RyujinIII-ArmouryCrate-Fix?color=ff2840&label=release"></a>
<img alt="Windows 10/11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0b0c10?logo=windows&logoColor=white">
<img alt="PowerShell 5.1+" src="https://img.shields.io/badge/PowerShell-5.1%2B-0b0c10?logo=powershell&logoColor=white">
<a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-0b0c10"></a>
<img alt="Unofficial, not affiliated with ASUS" src="https://img.shields.io/badge/unofficial-not%20affiliated%20with%20ASUS-555">

[▶ Watch the explainer](docs/media/explainer.mp4) · [Do I have this problem?](#do-you-have-this-problem) · [Fix it in 5 steps](#fix-it-in-5-steps) · [What's going on](#whats-going-on) · [Is it safe?](#is-it-safe) · [After an update](#after-an-armoury-crate-update) · [Something not right?](#something-not-right) · [FAQ](#faq) · [Uninstall](#uninstall)

<br>

<img src="docs/media/hero-before-after.gif" alt="Before: the Armoury Crate upload overlay sits at 0%. After: the same test picture uploads and the counter climbs to 100% in about 3 seconds." width="640">

<sub>Same test picture, same PC. The "before" clip is cut short: the real wait was about 30 seconds.</sub>

<br><br>

<a href="docs/media/explainer.mp4"><img src="docs/images/explainer-poster.jpg" alt="Watch the 1 minute 41 second narrated explainer: what the bug is, why it happens, what the fix changes, how to install it and who it's for" width="640"></a>

<sub>New here? The narrated explainer covers the bug, the cause, the fix, installing and safety in under two minutes. Captions included.</sub>

</div>

<br>

> [!NOTE]
> **Unofficial community workaround. Not made, tested or endorsed by ASUS.** It changes only what's listed under [What the fix changes](#what-the-fix-changes-and-doesnt). Every change is logged and can be undone with the included uninstaller. The scripts are short, plain PowerShell: please read them before running.

---

## Do you have this problem?

You probably do if your ROG Ryujin III's LCD screen upload in Armoury Crate does any of this:

- **The counter never moves.** The upload overlay shows **0%** the whole time, even though the upload is running.
- **Uploads crawl.** A small 50 KB picture takes about 30 seconds. An animation can take many minutes.
- **The upload fails straight away** with error `-1`. Some users see this; it depends on a missing folder (see [Bug 1](docs/TECHNICAL-NOTES.md#bug-1-uploads-fail-instantly-error--1-at-cropimage)).

**Not sure?** Run `1-Check.cmd` from the download. It only *reads* your system, needs no admin rights, and tells you which of these problems your PC has.

<details>
<summary><b>Tested on</b></summary>

| Component | Version |
|---|---|
| Cooler | ROG RYUJIN III EXTREME (USB `VID_0B05&PID_1BCB`) |
| Armoury Crate | 6.7.6.0 |
| ASUS Framework Service (`ArmouryDevice`) | 4.2.6.0 |
| AIOFan SDK / AIO HAL | 3.00.36 / 1.5.10.0 |
| Ryujin III page | 4.03.27 (page id `7115`) |
| OS | Windows 11, Windows PowerShell 5.1 |

Other Ryujin III models are detected automatically (any device page named `ROG RYUJIN…`), but only the EXTREME has been tested. The installer checks what it finds and skips anything that doesn't look as expected. Results from other models are welcome: [report yours](https://github.com/COVADigital/RyujinIII-ArmouryCrate-Fix/issues/new?template=model-report.md).

</details>

---

## Fix it in 5 steps

Every step has a short screen recording. Click a step to open it. Prefer one long page with bigger videos? See the **[full walkthrough](docs/WALKTHROUGH.md)**.

**Step 1. Download, unblock and extract.** Download the zip from the [latest release](https://github.com/COVADigital/RyujinIII-ArmouryCrate-Fix/releases/latest). Before you extract it, right-click the zip → **Properties** → tick **Unblock** → **OK**. Then right-click → **Extract All**.

<details>
<summary>Watch step 1</summary>
<br>
<img src="docs/media/extract-download.gif" alt="Extracting the release zip in File Explorer, then running 1-Check.cmd" width="960">

This recording skips the Unblock step, so Windows shows an **Open File – Security Warning** when the script starts. If you skipped Unblock too, click **Run**.
</details>

**Step 2. Run `1-Check.cmd`.** Double-click it. It's a read-only check that confirms you have the bug. Look for a yellow `[ISSUE]` line saying nothing listens on `127.0.0.1:1043` and that a refused connection took about 2,000 ms.

<details>
<summary>Watch step 2</summary>
<br>
<img src="docs/media/run-initial-check-script.gif" alt="1-Check.cmd reporting: nothing listens on 127.0.0.1:1043; a refused connect took 2028 ms" width="960">

If you skipped Unblock, Windows asks you to click **Run** first.
</details>

**Step 3. Run `2-Install.cmd`.** Approve the administrator prompt. The installer backs up your cooler settings, applies the fix, prints a summary, and closes by itself after 10 seconds.

<details>
<summary>Watch step 3</summary>
<br>
<img src="docs/media/install-script.gif" alt="2-Install.cmd running in an administrator PowerShell window: config backup, media folder, overlay and callback helper, then listening on 127.0.0.1:1043 and 1044" width="960">

This recording shows v1.0.3. Since v1.0.5 the installer ends with a highlighted reminder to restart Armoury Crate (step 5).
</details>

**Step 4. Run `1-Check.cmd` again.** Everything should now be green `[OK]`, including *"1043 is answered by this package's shim"* and *"background helper is running"*.

<details>
<summary>Watch step 4</summary>
<br>
<img src="docs/media/verify-after-install.gif" alt="1-Check.cmd after installing: all checks OK, helper running, keep-alive on" width="960">
</details>

> [!IMPORTANT]
> **Step 5. Close Armoury Crate completely and open it again.** Right-click its tray icon → **Exit**, then start it again. Switching to Dashboard and back is **not** enough. Uploads are fast either way, but the counter only appears after a full restart.

### Check that it worked

Open the Ryujin page, click **Upload file** and pick **`samples\ryujin-test.jpg`** from the folder you extracted. It should finish in **about 3 seconds**, with the counter climbing. Without the fix it sits at 0% for about 30 seconds.

<img src="docs/media/load-image-faster.gif" alt="With the fix: uploading ryujin-test.jpg, the counter climbs from 0% to 100% in about 3 seconds" width="800">

<details>
<summary><b>More results:</b> video and GIPHY uploads</summary>
<br>

**Videos show real progress** and upload faster than GIFs (see [Tips](#tips-for-faster-uploads)). With the fix, the 4-second `samples\ryujin-test-loop.mp4` took about 41–50 seconds in testing, with the counter climbing. Without the fix: several minutes at 0%. *The recording is shortened.*

<img src="docs/media/load-video-with-progress.gif" alt="With the fix: uploading ryujin-test-loop.mp4, the counter climbs 0%, 21%, 90%, then done" width="800">

**GIPHY imports show real progress too.** About 55 seconds in testing, with the counter climbing. *The recording is shortened.*

<img src="docs/media/load-giphy-with-progress.gif" alt="With the fix: adding a GIF from GIPHY, the counter climbs from 0% to 92% and the upload completes" width="800">

</details>

---

## What's going on

Here's the short version. While Armoury Crate sends your picture to the cooler, the cooler's software reports each step ("8% done", "16% done"…) to an address on your own PC: **`127.0.0.1:1043`**. (`127.0.0.1`, also called *loopback* or *localhost*, is your PC talking to itself. Nothing goes over the network.)

On affected installs **nothing is listening at that address**. When Windows can't connect to a local address, it doesn't give up straight away: it retries for about **2 seconds**. The upload waits for that every time, so it **stalls about 2 seconds after every step**. The reports also never reach the Armoury Crate page, so the counter **never leaves 0%**.

The fix adds a tiny helper that answers at that address in milliseconds, and passes the real percentage to the page.

```mermaid
sequenceDiagram
    participant SDK as Cooler software (AIO SDK)
    participant Port as Port 1043 on your PC
    participant Page as Armoury Crate page
    participant LCD as Ryujin III LCD
    alt Without the fix
        SDK->>LCD: Send 4 KB of the picture (about 60 ms)
        SDK-xPort: Report progress
        Note over SDK,Port: Nothing listens. Windows retries for about 2 s
        Note over Page: Counter stays at 0%
        SDK->>LCD: Next 4 KB, only after the wait
    else With the fix
        SDK->>LCD: Send 4 KB of the picture (about 60 ms)
        SDK->>Port: Report progress
        Port-->>SDK: The helper answers in milliseconds
        Port-->>Page: The helper passes on the real percentage (port 1044)
        SDK->>LCD: Next 4 KB, right away
    end
```

**Measured on a real system:**

| | Before | With the fix |
|---|---|---|
| Pause after each progress report | **about 2,230 ms** | 6–52 ms |
| 48 KB test JPG, data transfer | about 25.5 s | **1.15 s** |
| Test JPG, start to finish | about 30 s at 0% | **about 3 s**, counter climbing |
| Writing one 4 KB piece over USB | about 62 ms | about 62 ms (unchanged) |

<img src="docs/images/speed-comparison.png" alt="Measured upload times: 48 KB JPG 25.5 s before, 1.2 s with the fix; 15-second animation 14 min 47 s as a GIF without the fix, 3 min 0 s as a 12 fps MP4 with the fix" width="100%">

The fix removes the extra wait. It can't make the cooler itself faster: the cooler takes about 60 ms per 4 KB, which works out to roughly **40 KB/s**. Big files are still slow, so [smaller files](#tips-for-faster-uploads) are the remaining lever.

Want the evidence (logs, ports, DLL strings, Process Monitor results)? See **[Technical notes](docs/TECHNICAL-NOTES.md)**.

---

## What the fix changes (and doesn't)

<img src="docs/images/fix-map.png" alt="Map of what the fix changes: ASUS's Ryujin page, Framework and AIO SDK stay as shipped except one script tag on the page; the fix adds a loopback helper on ports 1043 and 1044 and creates the media folder" width="100%">

`2-Install.cmd` asks for administrator rights once. It first **backs up your cooler settings** and checks each copy's fingerprint (a SHA-256 hash). It **refuses to run while an upload is in progress**. Then it makes three changes. You can skip any of them with `-SkipMediaFolder`, `-SkipShim` or `-SkipOverlay`:

| | Change | Fixes |
|---|---|---|
| 1 | **Media folder.** Creates the folder Armoury Crate saves converted media into, if it's missing, and gives **your account only** permission to write to **that one folder**. | Error `-1` |
| 2 | **Callback helper.** A small background program (`RyujinProgressShim.ps1`, the "shim") that answers the progress reports on `127.0.0.1:1043` and offers the real percentage on `127.0.0.1:1044`. | The ~2 s stall per step |
| 3 | **Progress overlay.** Adds **one `<script>` tag** and one small JavaScript file to the Ryujin page, so the "NN%" shows the real number. It puts the original text back afterwards and does nothing if the helper isn't running. | Counter stuck at 0% |

**Not touched:** fan and pump curves or profiles, firmware, drivers, ASUS services or DLLs, antivirus, Windows Firewall, or any other Armoury Crate page.

The full list of files, folders and settings, with how each one is undone, is in **[SECURITY.md](SECURITY.md)**.

---

## Is it safe?

It's small, local and reversible, but it does change a few things under `Program Files`, so here's exactly how it behaves:

- **No window.** The helper runs hidden in Windows' *headless console*, a console with no window at all. You never need to start it.
- **Starts by itself.** A scheduled task named **"RyujinFix progress shim"** starts it at sign-in, as you (not as administrator), and checks on it **every 5 minutes**. If the helper stopped, it starts again. If it's running, nothing happens.
- **Loopback only.** It listens only on `127.0.0.1`, so it's never reachable from the network. The progress feed on port 1044 can only be read by the Armoury Crate page. It refuses to start if port 1043 or 1044 is already in use.
- **Version-locked.** The installer records the exact ASUS builds it was installed on. After any Armoury Crate update the helper **steps aside** (within about a minute, never mid-upload). That way it can never get in the way if ASUS fixes the bug themselves.
- **Backed up.** Cooler settings are copied and hash-checked before anything changes. The original Ryujin page file is backed up too.
- **Fully reversible.** `3-Uninstall.cmd` removes everything the installer added. See [Uninstall](#uninstall).

What `2-Install.cmd` checks before each change:

```mermaid
flowchart TD
    A["Run 2-Install.cmd"] --> B{"Armoury Crate and a Ryujin page found, no upload running?"}
    B -->|No| X["Stops. Nothing changed"]
    B -->|Yes| C["Back up cooler settings and check every copy's SHA-256"]
    C -->|"A copy doesn't match"| X
    C --> D["Media folder: create it if missing, give you Modify on that one folder"]
    D --> E{"Ryujin page laid out as expected?"}
    E -->|No| F["Overlay skipped, page left as is"]
    E -->|Yes| G["Back up index.html, add one script tag, check it. If the check fails, the backup is put back"]
    F --> H{"Ports 1043 and 1044 free?"}
    G --> H
    H -->|No| Y["Stops. Helper not installed, the folder and overlay stay"]
    H -->|Yes| I["Record the approved ASUS builds (version lock)"]
    I --> J["Create the task: at sign-in plus keep-alive, runs as you"]
    J --> K["Start the helper and check it listens"]
    K --> L["Done. Restart Armoury Crate"]
    classDef stop fill:#3a0d12,stroke:#ff2840,color:#ffffff
    class X,Y stop
```

How the helper behaves over time:

```mermaid
stateDiagram-v2
    state "Waiting for sign-in" as Waiting
    state "Checking builds" as Checking
    state "Running (no window)" as Running
    state "Stopped" as Stopped
    state "Stepped aside" as Aside
    [*] --> Waiting
    Waiting --> Checking: you sign in
    Checking --> Running: ASUS builds match
    Checking --> Aside: Armoury Crate was updated
    Running --> Aside: update detected (never mid-upload)
    Running --> Stopped: closed or crashed
    Checking --> Stopped: port 1043 or 1044 in use
    Stopped --> Checking: keep-alive, every 5 min
    Aside --> Checking: you re-run 2-Install.cmd
```

> [!TIP]
> **Antivirus warning?** These are unsigned PowerShell scripts that create a scheduled task and listen on localhost, which some tools flag generically. **Don't disable your antivirus or add exclusions for this.** Read the code instead, or don't use it.

---

## After an Armoury Crate update

Updates can undo parts of the fix, and the helper **deliberately switches itself off** after any update (see *Version-locked* above). Nothing breaks: at worst you're back to the original bugs. After every Armoury Crate, AIO plugin or ASUS framework update:

```mermaid
flowchart TD
    A["Armoury Crate updated"] --> B["Let it finish and restart the PC if asked"]
    B --> C["Run 1-Check.cmd"]
    C --> D{"What does it say?"}
    D -->|"All OK, version lock matches"| E["Nothing to do"]
    D -->|"Builds changed, 1043 refused after about 2,000 ms"| F["Re-run 2-Install.cmd"]
    D -->|"Media folder MISSING or overlay installed: False"| F
    D -->|"1043 answered by an ASUS program"| G["ASUS fixed it: test a JPG, then run 3-Uninstall.cmd"]
    F --> H["Restart Armoury Crate and upload the test JPG"]
```

<details>
<summary><b>What each <code>1-Check</code> result means</b></summary>

| `1-Check` says | Meaning | What to do |
|---|---|---|
| All `[OK]`, version lock matches | The update didn't touch anything relevant | Nothing |
| `version lock: … changed` **and** nothing on 1043 / a refused connect of ~2,000 ms | ASUS updated but the bug is still there | **Re-run `2-Install.cmd`** |
| `version lock: … changed` but **1043 answered by an ASUS program** | ASUS now handles progress themselves, so this fix is probably no longer needed | Upload a small JPG to confirm the counter climbs and it's fast, then **run `3-Uninstall.cmd`** |
| `media folder MISSING` | The update reset the media folder (error -1 is back) | **Re-run `2-Install.cmd`** |
| `overlay installed : False` | The update replaced the Ryujin page (counter back to 0%) | **Re-run `2-Install.cmd`** |

</details>

**Re-running `2-Install.cmd` is always safe.** You don't need to uninstall first. It:

- backs up your cooler settings again (in a new dated folder) before changing anything;
- re-creates only what's missing: the folder and permission, the page hook, and the helper task. Before hooking the page it checks that the new page still has the expected layout; if not, it skips the overlay and tells you;
- records the new ASUS builds as approved, so the helper starts again;
- never touches fan or pump settings.

If the installer says the page layout is unexpected, the counter is skipped but the speed fix still works. Please [report your Armoury Crate version](https://github.com/COVADigital/RyujinIII-ArmouryCrate-Fix/issues/new?template=bug_report.md) so the package can be updated.

---

## Tips for faster uploads

Even with the fix, the cooler itself manages about **38–46 KB/s** in practice. So the only remaining lever is **smaller files**.

**Upload a video (MP4), not a GIF.** Armoury Crate converts everything into a 640×480 video made of separate JPEG frames (MJPEG AVI, at most 2,000 frames). Its GIF conversion adds heavy pixel noise that roughly triples every frame's size. Measured with the **same 40 frames**:

| Uploaded as | Converted size | Per frame | Upload time |
|---|---|---|---|
| GIF 320×240 | 4.53 MB | 113 KB | 143 s |
| GIF 640×480, no dither | 4.59 MB | 115 KB | 99 s |
| **MP4 640×480 (H.264)** | **1.46 MB** | **37 KB** | **35 s** |

Shrinking or cleaning up a GIF doesn't help; converting it to MP4 does. A real example, the same 15-second animation:

| Uploaded as | Converted size | Upload time |
|---|---|---|
| Original GIF, 20 fps (before the fix) | 33.5 MB | 14 min 47 s |
| MP4, 12 fps (with the fix) | 6.85 MB | **3 min 0 s** |

Convert a GIF with [ffmpeg](https://ffmpeg.org) (or any video converter that outputs H.264 MP4):

```
ffmpeg -i input.gif -vf "fps=12,scale=640:480:flags=lanczos,format=yuv420p" -c:v libx264 -crf 16 -preset slow -an output.mp4
```

Drop `fps=12,` to keep the original frame rate. Use 640×480 (4:3) so the crop box covers the whole clip.

- **Fewer frames is the next biggest win.** Trim to a short loop; 12–15 fps usually looks fine on the LCD.
- **Built-in animations upload instantly**, because they're already stored on the cooler. Only your own media goes through the slow path.
- **Try the samples:** `samples\ryujin-test.jpg` (640×480 picture) and `samples\ryujin-test-loop.mp4` (4-second 640×480 clip at 15 fps, the format that uploads fastest).
- **Don't interrupt an upload.** Don't switch pages, close Armoury Crate, or stop ASUS services while it runs: the transfer starts again from zero.

---

## Something not right?

Start from what you see. `1-Check.cmd` names the exact problem in a yellow `[ISSUE]` line.

```mermaid
flowchart TD
    S{"What do you see?"}
    S -->|"Upload fails straight away, error -1"| M["1-Check: media folder MISSING"]
    M --> R["Re-run 2-Install.cmd"]
    S -->|"Uploads are fast, counter stays at 0%"| A["Close Armoury Crate completely (tray icon, Exit) and open it again"]
    A -->|"Still 0%"| O["1-Check: overlay installed : False"]
    O --> R
    S -->|"Slow again and stuck at 0%"| C["Run 1-Check.cmd"]
    C -->|"background helper is NOT running"| T["Wait up to 5 min for the keep-alive, or run schtasks /run /tn #quot;RyujinFix progress shim#quot;"]
    C -->|"version lock: builds changed"| U["Armoury Crate was updated: see After an Armoury Crate update"]
    C -->|"no keep-alive"| R
    S -->|"A PowerShell or Terminal window for the helper"| W["Installed before v1.0.2: minimize it, don't close it"]
    W --> R
    R --> D["Restart Armoury Crate and upload samples\ryujin-test.jpg"]
```

Still stuck? [Open an issue](https://github.com/COVADigital/RyujinIII-ArmouryCrate-Fix/issues/new?template=bug_report.md) and attach the `check-report-*.txt` that `1-Check.cmd` saved. It contains your PC name, user name and local paths, so look it over first.

---

## FAQ

<details>
<summary><b>Is this safe?</b></summary>

It's small, local and reversible, but it does change files under `Program Files`: one `index.html` tag, one new JS file and one folder permission. Read the scripts. If an ASUS update replaces the page, the overlay simply disappears; re-run the installer if you want it back. See [Is it safe?](#is-it-safe) and [SECURITY.md](SECURITY.md).
</details>

<details>
<summary><b>My antivirus complains.</b></summary>

These are unsigned PowerShell scripts that create a scheduled task and listen on localhost, which some tools flag generically. **Don't disable your antivirus or add exclusions for this.** Review the code instead, or don't use it.
</details>

<details>
<summary><b>Do I have to run anything before each upload?</b></summary>

No. The helper runs in the background from sign-in, and the keep-alive restarts it within 5 minutes if it ever stops. If the counter stays at 0% and uploads are slow again, run `1-Check.cmd`: it tells you whether the helper is running and how to start it right away (`schtasks /run /tn "RyujinFix progress shim"`). On v1.0.0, re-run `2-Install.cmd` to get the keep-alive.
</details>

<details>
<summary><b>Uploads are fast now, but the counter still says 0%.</b></summary>

Armoury Crate was already open when you installed. Close it completely (tray icon → **Exit**) and open it again. Switching pages inside Armoury Crate doesn't reload the Ryujin page. `1-Check.cmd` warns about this too.
</details>

<details>
<summary><b>I see a PowerShell or Terminal window for the helper.</b></summary>

That's v1.0.0 or v1.0.1 on a PC where Windows Terminal is the default terminal. Minimize it (closing it stops the helper) and re-run `2-Install.cmd` from v1.0.2 or later; the helper then runs with no window at all.
</details>

<details>
<summary><b>Does it work without the overlay?</b></summary>

Yes. The helper alone removes the stall. Progress is also written to `%LOCALAPPDATA%\RyujinFix\logs`.
</details>

<details>
<summary><b>What happens when Armoury Crate updates?</b></summary>

The helper switches itself off (version lock). An update may also replace the Ryujin page, which removes the overlay hook (harmless: you just see 0% again), or reset the media folder. Run `1-Check.cmd`: it shows exactly what's still in place. Re-run `2-Install.cmd` if the bugs are still there, or `3-Uninstall.cmd` if ASUS fixed them. See [After an Armoury Crate update](#after-an-armoury-crate-update).
</details>

---

## Uninstall

Run `3-Uninstall.cmd`. A copy is also kept at `C:\ProgramData\RyujinFix\Uninstall-RyujinFix.ps1`. It:

- removes the scheduled task and stops the helper;
- removes the overlay tag and script. It removes only its own tag, so it's safe even if ASUS has updated the page;
- deletes the program files;
- keeps the media folder, because uploads need it. Add `-RemoveMediaPermission` to also remove the folder permission, which brings back error `-1`;
- keeps your settings backups. Add `-RemoveBackups` to delete them.

Then close Armoury Crate completely and open it again.

---

## Reporting it to ASUS

Suggested summary for ASUS support:

> Armoury Crate 6.7.6.0 / ASUS Framework 4.2.6.0 / AIOFanSDK 3.00.36 with ROG Ryujin III Extreme:
> (1) `view\externalFiles\aio\RYUJIN_III_EXTREME` is not created, so media import fails with -1 at cropImage;
> (2) ArmouryAIOSDK.dll posts progress to `https://127.0.0.1:1043/alert`, but the framework only listens on 1042, so each progress callback blocks ~2 s on a refused connection (small-file transfers about 20× slower) and `cmd 31` never reaches the device page (overlay stuck at 0%).

---

## Files

| File | Purpose |
|---|---|
| `1-Check.cmd` / `Test-RyujinIssue.ps1` | Read-only check |
| `2-Install.cmd` / `Install-RyujinFix.ps1` | Installer (asks for admin rights itself) |
| `3-Uninstall.cmd` / `Uninstall-RyujinFix.ps1` | Uninstaller |
| `files/RyujinProgressShim.ps1` | The helper: local callback listener and progress feed |
| `files/RyujinProgressOverlay.js` | Page script that shows real progress |
| `samples/ryujin-test.jpg` | 640×480 test image (57 KB) for checking the fix. Original artwork, MIT-licensed like the rest of the repo |
| `samples/ryujin-test-loop.mp4` | 4-second 640×480 / 15 fps test clip, an example of the video format that uploads fastest |
| `docs/WALKTHROUGH.md` | The 5 steps on one page, with bigger recordings |
| `docs/TECHNICAL-NOTES.md` | How the bugs were found (evidence, log locations) |
| `SECURITY.md` | Every change the package makes, why, and how it's undone |

`docs/media/`, `docs/images/` and `docs/diagrams/` hold the recordings and pictures for this page. They're left out of release zips.

<br>

<sub>Use at your own risk; no warranty. Armoury Crate, ROG and Ryujin are trademarks of ASUSTeK Computer Inc.; this project is not affiliated with ASUS.</sub>
