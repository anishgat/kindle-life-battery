# Kindle Life Battery

Turn a jailbroken Kindle into an offline reminder of time passing. Life Battery shows the percentage of a reference lifespan you have lived, a handwritten battery that fills from left to right as that percentage increases, and today's date. It redraws each day at **00:01 Singapore time (UTC+8)**. No server, Wi-Fi connection, subscription, or account is needed to run the display.

<p align="center">
  <img src="docs/life-battery-pw1.png" alt="Life Battery on a Kindle Paperwhite 1, showing 26.01% lived and 30 December 2026" width="440">
</p>

**Tested on a Kindle Paperwhite first generation (PW1 / B024), firmware 5.6.1.1, with a 758 × 1024 screen.** The daily controller completed six user-observed daily updates on that device. The photo shows the finished handwritten design; those six daily updates preceded the design change. Other Kindle models and firmware versions have not been tested. Screen size and framebuffer checks deliberately reject incompatible devices; this is not a universal Paperwhite package. Long-term reliability and battery life have not been established.

The number is **life lived**, not the Kindle's battery charge. For example, 26.01% means roughly the left quarter is shaded. The reference lifespan is a fixed comparison, not a prediction of how long you will live. The date changes daily; the percentage usually changes about every three days.

## Prerequisites

This guide assumes your Kindle is already jailbroken. Jailbreaking instructions and third-party installers are not included.

| Requirement | Details |
| --- | --- |
| Compatible Kindle | Tested PW1, firmware 5.6.1.1, portrait 758 × 1024, 8-bit framebuffer with 768-byte row stride. |
| Working jailbreak and its required hotfix | Keep your existing jailbreak setup intact. The test device had the universal hotfix installed. |
| **KUAL** (Kindle Unified Application Launcher) | Must already open successfully. Tested with **KUAL Booklet 2.7.37**, the standard non-coplate booklet on this PW1. Choose packages explicitly compatible with your model and firmware. |
| **MRPI** (MobileRead Package Installer) | Used to install the tested KUAL booklet. Tested with **1.7.N r19303**. It is a prerequisite setup tool, not something Life Battery runs each day. |
| **FBInk** | A PW1/K5-compatible native binary with image support, installed at **`/mnt/us/libkh/bin/fbink`**. Tested with **1.25.0**. A binary for a computer, Kobo, Kindle 4, or newer incompatible Kindle will not work. |
| Native Kindle tools | Stock shell/awk, `lipc-get-prop`, `lipc-set-prop`, `lipc-wait-event`, `status`, and ordinary file utilities. The first-run check checks required executables. The normal Kindle interface and power service must be running. |
| Correct clock | Correct current instant and native **UTC+8** timezone. Supported calendar range: **2026–2037**, with the final next-day target also inside that range. The app does not set the system clock. |
| Storage and charge | At least **20 MiB free at runtime**; leave **32 MiB or more** before copying. At least **50% charge** to start; the app stops at a scheduled wake below 20%. |
| Computer and USB data cable | macOS, Windows, or Linux, an archive extractor, and a plain-text editor if personalizing the display. |

For third-party prerequisites, use [NiLuJe's package snapshots](https://www.mobileread.com/forums/showthread.php?t=225030) and their package instructions. PW1 belongs to the **K5 / firmware 5.x** family, not the Kindle 4 family. KUAL and MRPI guidance is available in the [Kindle Modding guide](https://kindlemodding.org/jailbreaking/Legacy/post-jailbreak/installing-kual-mrpi/); check its model-specific guidance against the tested PW1 versions above. You do not need to reinstall prerequisites that already work.

[FBInk's upstream instructions](https://github.com/NiLuJe/FBInk#how-do-i-install-this) link to the [Kindle binary distribution thread](https://www.mobileread.com/forums/showthread.php?t=299620). Obtain the PW1-compatible binary there, extract it on your computer, and place the executable named `fbink` inside `libkh/bin` at the Kindle USB root if it is not already installed. Preserve any existing compatible `libkh` installation. On a filesystem that requires it, give the binary execute permission. The first-run check will confirm it can run and read the screen information.

**Not required:** Python on the Kindle, runtime fonts, USBNetwork/SSH, KOReader, a screensaver hack, a web server, or an internet connection on the Kindle. Fonts and artwork are already rasterized in `assets.dat`.

## 1. Download and personalize

1. On this repository's GitHub page, choose **Code → Download ZIP**.
2. Extract the ZIP on your computer. Open the extracted `kindle-life-battery-main` folder (the suffix can vary by branch).
3. Open **`kindle/life-battery/math.awk`** in a plain-text editor. The supplied example uses **21 September 2005** and **81.8 years**. To use your own birth date, change only the numbers in this expression:

   ```awk
   ordinal(2005,9,21)
   ```

   The order is **year, month, day**. For 15 March 1990, use `ordinal(1990,3,15)`. Use a real date and omit leading zeros.

4. Optionally change `81.8` in `81.8*365.2425` to a positive reference lifespan in years. Keep `365.2425` as the days-per-year conversion. Save the file as plain text, keeping its `.awk` extension and Unix/LF line endings.

The percentage is calculated as:

```text
actual Singapore calendar days since birth ÷ (reference years × 365.2425) × 100
```

Leap days count. The fill uses the displayed two-decimal percentage, clamped to 0–100%. The app and first-run check are configured for Singapore time. Changing the refresh timezone requires coordinated code changes and has not been tested; changing your birth date does not require changing the timezone.

## 2. Copy the files to the Kindle

1. Back up the Kindle's visible USB storage to your computer. If you already have Life Battery installed, preserve both its folders and generated `state` folders before replacing anything. Exit the running display first with one brief power-button press.
2. Connect the Kindle by USB. Open its drive in Finder, File Explorer, or your Linux file manager. The **USB root** is the top level containing `documents`; internally, the Kindle calls it `/mnt/us`.
3. Open the downloaded repository's **`kindle`** folder. Copy its **`life-battery`** folder to the Kindle's USB root.
4. Open the downloaded **`kindle/extensions`** folder. Copy **`life-battery-daily`** into the Kindle's existing **`extensions`** folder. Create `extensions` at the USB root if it is absent. Merge directories carefully; do not replace or delete other extensions.
5. Check that the resulting layout is exactly:

   ```text
   Kindle USB root/
   ├── documents/                       (already on your Kindle)
   ├── extensions/
   │   └── life-battery-daily/
   │       ├── calendar.awk
   │       ├── config.xml
   │       ├── launch.sh
   │       ├── menu.json
   │       └── run.sh
   ├── libkh/
   │   └── bin/
   │       └── fbink                    (separately installed prerequisite)
   └── life-battery/
       ├── assets.dat
       ├── check.sh
       ├── common.sh
       ├── math.awk
       └── render.awk
   ```

   Copy the contents of `kindle`, not the `kindle` folder itself. Do not place these files inside `documents`, `mrpackages`, or an extra repository-named folder. Keep the filenames unchanged. No Life Battery `.bin` package needs installing through MRPI.

6. Wait for copying to finish. Safely eject the Kindle in your computer's file manager, then unplug **all** cables.

Only the ten files inside `kindle/` are transferred. This README and the photo stay on your computer. Preserve your existing firmware, jailbreak, KUAL, MRPI, FBInk, and update protection.

## 3. Check the device once

1. Keep the Kindle awake on its normal interface. Enable Airplane Mode, set the frontlight low or off, and wait **30 seconds after unplugging**.
2. Open **KUAL → Life Battery Daily → Check device and clock first**. This checks the required tools, screen, renderer, and basic clock readiness. It writes a local check log and, if successful, a readiness file; it does not change clock, display, or power settings.
3. Wait about 30 seconds for the check to finish, then reconnect by USB and open **`life-battery/state/preflight.log`** on your computer. Confirm the ending says **`Inspection complete. Failures: 0`** and that **`life-battery/state/preflight.ok`** exists.
4. Compare the log's **UTC** and **App Singapore view** times against a trusted clock, allowing for time spent reconnecting. The native offset must be **`+0800`**. A plausible year alone does not establish the correct time. If anything is wrong, resolve it using the appropriate clock setup for your device before continuing; do not create `preflight.ok` yourself.
5. Safely eject and unplug again. Wait **30 seconds awake**.

The app needs this successful check on a fresh installation. Repeat it after relevant device or clock changes. The check's fixed-date calendar test uses a separate reference, so you can personalize `math.awk` without editing the check.

## 4. Start the display

1. Charge to at least **50%** beforehand. Leave **all cables unplugged**, Airplane Mode on, and the normal Kindle interface awake with the frontlight low/off. Close other apps that interfere with sleep or draw on the screen.
2. Start well before **23:50 Singapore time**, or after **00:01**. The app refuses to start less than five minutes before its next scheduled update.
3. Open **KUAL → Life Battery Daily → Start daily display (00:01 Singapore)** **once**.
4. Let the Kindle enter its native screensaver. The Life Battery page should appear over it; allow up to **three minutes** and avoid pressing power again during startup.
5. Leave it unplugged. Check the displayed date the next two mornings **before touching the Kindle** to confirm daily updates on your own device. The visible change is the date; the rounded percentage may stay unchanged for several days.

The normal Kindle interface stays running underneath. A brief scheduled wake redraws the page around 00:01; native wake and rendering can add a few seconds. The app then waits for native sleep and schedules the next day. It does not install a startup hook.

## Stop, charge, and restart

Briefly press and release the power button once to return to the Kindle interface and end the display app. Connecting a cable also ends it. After charging, manual wake, reboot, or an error, unplug, wait 30 seconds awake, and start it again from KUAL. It does not restart automatically. An already accepted alarm may still wake the stock Kindle once after exit.

To remove Life Battery, exit it, back up any logs you want, then delete only `extensions/life-battery-daily` and `life-battery` from USB storage. Leave shared prerequisites in place.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| No Life Battery Daily menu | Confirm KUAL opens and the files are directly inside `extensions/life-battery-daily`, without extra nested folders. Close and reopen KUAL. |
| Starts then returns without a page | Preserve the logs below before retrying. Check the successful preflight, battery ≥50%, unplugged state, free storage, correct clock, start window, and native interface. |
| Check fails on FBInk or geometry | Confirm `/mnt/us/libkh/bin/fbink` exists and is an executable PW1/K5 build with image support. Different screen geometry needs a port; do not remove the checks. |
| Date is wrong or does not advance | Check the current clock and native UTC+8 offset, and inspect logs. A manual wake or cable connection ends the app and requires a relaunch. A retained e-ink image alone does not show the app is still running. |
| Percentage is wrong | Check the birth date and reference years in `life-battery/math.awk`. The shading means life lived. |
| A failure repeats | Stop and collect logs rather than repeatedly launching. Do not force suspend, restart power services, clear global alarms, or bypass readiness checks. |

After a problem, copy these generated folders to your computer **before relaunching**:

- `life-battery/state/` — first-run check log and readiness file.
- `extensions/life-battery-daily/state/` — `startup.log`, `status.txt`, and the `current` / `previous` cycle folders.

Only the latest two cycle caches are kept; relaunch can replace older evidence. Review logs before sharing them. If the device does not return normally to its interface, stop troubleshooting and use your device's established normal restart procedure if needed; do not factory-reset it.

## Repository contents and credits

`kindle/` contains the complete Life Battery runtime and KUAL menu. `docs/` contains only the finished-product photo. Development tools, tests, device logs, backups, retired experiments, prerequisite installers, and font files are intentionally excluded.

The display uses pre-rendered artwork and Noteworthy lettering. No font installation is needed. FBInk is a separate project by NiLuJe, distributed under its [upstream license](https://github.com/NiLuJe/FBInk/blob/master/LICENSE); its binary is not redistributed here. KUAL and MRPI are separate MobileRead community tools obtained from their maintainers.
