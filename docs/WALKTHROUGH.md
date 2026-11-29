# Walkthrough: fix the Ryujin III upload in 5 steps

Every step of the fix, recorded on a real PC (ROG RYUJIN III EXTREME, Armoury Crate 6.7.6.0, Windows 11). Back to the [README](../README.md).

You'll need the cooler connected and Armoury Crate installed. You don't need to know PowerShell: you'll only double-click three files.

[The problem](#the-problem) · [1. Download](#step-1-download-unblock-and-extract) · [2. Check](#step-2-run-1-checkcmd) · [3. Install](#step-3-run-2-installcmd) · [4. Check again](#step-4-run-1-checkcmd-again) · [5. Restart Armoury Crate](#step-5-close-armoury-crate-completely-and-reopen-it) · [Results](#results)

---

## The problem

**The upload crawls and the counter never moves from 0%.**

<img src="media/zero-percent-issue.gif" alt="Without the fix: uploading ryujin-test.jpg in Armoury Crate, the overlay sits at 0%" width="100%">

This is Armoury Crate *without* the fix, uploading the small test picture from the `samples` folder. The overlay spins at 0% and never changes. The real upload takes about 30 seconds; the recording is cut short.

---

## Step 1. Download, unblock and extract

**Download the latest release, unblock the zip, then Extract All.**

<img src="media/extract-download.gif" alt="Extracting the release zip in File Explorer, then starting 1-Check.cmd" width="100%">

1. Download the zip from the [latest release](https://github.com/COVADigital/RyujinIII-ArmouryCrate-Fix/releases/latest).
2. Right-click the zip → **Properties** → tick **Unblock** → **OK**. This tells Windows you trust the download, so it doesn't warn you every time a script starts.
3. Right-click the zip → **Extract All** → **Extract**.

This recording skips the Unblock step (it goes straight to Extract All and then opens `1-Check.cmd`). That's why Windows shows **Open File – Security Warning**. If you skipped Unblock, Windows asks you to click **Run**.

---

## Step 2. Run `1-Check.cmd`

**A read-only check that confirms you have the bug.**

<img src="media/run-initial-check-script.gif" alt="1-Check.cmd before installing: versions, media folder OK, and an ISSUE line saying nothing listens on 127.0.0.1:1043 and a refused connect took 2028 ms" width="100%">

Double-click `1-Check.cmd` in the extracted folder. It changes nothing and needs no admin rights. It lists your Armoury Crate versions, then checks each part of the problem. In this recording:

- `[OK] media folder exists`: this PC doesn't have the error `-1` problem.
- `[ISSUE] nothing listens on 127.0.0.1:1043; a refused connect took 2028 ms`: this PC **does** have the slow-upload / 0% bug. Every upload step waits about that long.
- `Fix installed: no`.

The check also saves a report next to the scripts. If you skipped Unblock, Windows asks you to click **Run** first.

---

## Step 3. Run `2-Install.cmd`

**Approve the admin prompt; the window closes by itself.**

<img src="media/install-script.gif" alt="2-Install.cmd in an administrator PowerShell window: config backup verified, media folder, page hooked, helper approved and listening on 127.0.0.1:1043 and 1044" width="100%">

Double-click `2-Install.cmd` and click **Yes** when Windows asks for administrator rights. The installer:

1. backs up your cooler settings and checks each copy (`config backup (hash-verified)`);
2. checks the media folder (Fix 1);
3. hooks the progress overlay into the Ryujin page, after backing it up (Fix 3);
4. records your exact ASUS builds and starts the background helper, which then listens on `127.0.0.1:1043` and `127.0.0.1:1044` (Fix 2);
5. saves a log in `C:\ProgramData\RyujinFix` and closes after 10 seconds (press Enter to close sooner).

This recording shows v1.0.3. Since v1.0.5 the last line is a highlighted reminder to **restart Armoury Crate** (step 5), and the window stays up for 20 seconds.

---

## Step 4. Run `1-Check.cmd` again

**Everything should be green.**

<img src="media/verify-after-install.gif" alt="1-Check.cmd after installing: overlay installed True, 1043 answered by this package's shim, builds match, helper running, no window, keep-alive on" width="100%">

Run the check once more. Look for:

- `overlay installed : True`
- `[OK] 1043 is answered by this package's shim`
- `[OK] Armoury Crate builds match the ones the fix was approved for`
- `[OK] background helper is running`, `helper starts without a window (headless console)`, `keep-alive is on`

If anything is yellow or red, the check says what to do.

---

## Step 5. Close Armoury Crate completely and reopen it

> [!IMPORTANT]
> **Close Armoury Crate completely and open it again, so the progress counter loads.**
>
> Right-click the Armoury Crate icon in the system tray (bottom-right, by the clock) → **Exit**. Then start Armoury Crate again.
>
> Switching to Dashboard and back to the cooler is **not** enough: Armoury Crate keeps the Ryujin page in memory. Uploads are fast either way; only the counter needs this restart.

There's no recording for this step.

---

## Results

### Pictures upload in seconds, and the counter climbs

<img src="media/load-image-faster.gif" alt="With the fix: uploading ryujin-test.jpg, the counter climbs 0%, 27%, 82%, then the picture is set" width="100%">

Upload `samples\ryujin-test.jpg` again (Upload file → browse to the extracted folder → `samples`). It now finishes in **about 3 seconds**, and the counter counts up instead of sitting at 0%.

### Videos show real progress, and upload faster than GIFs

<img src="media/load-video-with-progress.gif" alt="With the fix: uploading ryujin-test-loop.mp4, the counter climbs 0%, 21%, 90%, then done" width="100%">

The 4-second `samples\ryujin-test-loop.mp4` took **about 41–50 seconds** in testing with the fix, with the counter climbing. Without the fix: several minutes at 0%. The recording is shortened.

Videos still take longer than pictures because the cooler itself only takes about 40 KB per second. Prefer MP4 over GIF: Armoury Crate converts GIFs into files about 3× larger. See [Tips for faster uploads](../README.md#tips-for-faster-uploads).

### GIPHY imports show real progress too

<img src="media/load-giphy-with-progress.gif" alt="With the fix: searching GIPHY for glowing circle, saving it, and the counter climbing to 92% before the upload completes" width="100%">

Click **GIPHY**, search, pick an animation and **Save**. With the fix, this one took **about 55 seconds** in testing, with the counter climbing. The recording is shortened.

---

**Something not right?** Run `1-Check.cmd` and read its last lines, then see the [FAQ](../README.md#faq). To undo everything, run `3-Uninstall.cmd` ([details](../README.md#uninstall)).
