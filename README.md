# SkipBar

SkipBar is a small macOS menu bar app that presses **Skip** on YouTube as soon as the button becomes available. Ads without a Skip button play normally.

Your support helps ♥️: [https://skipbar.netlify.app/](https://skipbar.netlify.app/#support)

[**Download SkipBar.dmg**](https://github.com/roykeyframe/SkipBar/releases/latest/download/SkipBar.dmg) · [SHA-256 checksum](https://github.com/roykeyframe/SkipBar/releases/latest/download/SkipBar.dmg.sha256) · [Release notes](https://github.com/roykeyframe/SkipBar/releases/latest)

**macOS 13 or later** · Apple Silicon and Intel · Native Swift · No browser extension or third-party dependencies

## Install

1. Download `SkipBar.dmg` and `SkipBar.dmg.sha256` from the same release. To verify the download, run the following in Terminal.

   ```sh
   cd ~/Downloads
   shasum -a 256 -c SkipBar.dmg.sha256
   ```

   Expect `SkipBar.dmg: OK`. If the check fails, stop and download both files again.
2. Open the disk image, drag **SkipBar** to **Applications**, then eject the disk image.
3. Launch **SkipBar** from Applications. Look for the skip icon in the menu bar. There is no Dock icon or main window.
4. Open **System Settings → Privacy & Security → Accessibility** and allow **SkipBar**. On some macOS versions the panel is called **Device Control and Data Access**. If SkipBar is missing, use **+** to select it in Applications. The menu bar item stays available while permission is pending and includes an **Open Accessibility Settings…** shortcut.

### macOS security warnings

SkipBar uses a local ad hoc signature. It has no Apple Developer ID signature or Apple notarization. macOS may warn that it cannot verify the developer or check the app for malicious software. The checksum verifies that your download matches the release file. It does not establish the publisher’s identity.

If you trust the source and macOS blocks the first launch because it cannot verify the developer, try opening the app once, then go to **System Settings → Privacy & Security**. Under **Security**, choose **Open Anyway** for SkipBar and confirm. Leave Gatekeeper enabled. If macOS reports malware or a damaged file, stop. See [Apple’s guide to opening downloaded apps](https://support.apple.com/en-us/102445).

Accessibility is a broad permission that allows control of other apps. You can revoke it in the same settings panel. If the menu still shows **Accessibility Required** after an update even though the switch is on, remove the stale SkipBar entry with **−** and add the current copy with **+**.

## Browser compatibility

Manual tests with real skippable ads on desktop YouTube produced these results. Untested modes are experimental.

| Browser | Foreground | Background |
| --- | --- | --- |
| Google Chrome | Confirmed | Confirmed |
| Safari | Confirmed | Confirmed |
| Firefox | Confirmed | Untested |
| Microsoft Edge | Untested | Untested |

## Using SkipBar

Open a YouTube video in your browser and leave that tab selected. The menu shows **Watching YouTube**, **Waiting for a YouTube tab**, **Paused** or **Accessibility Required** and counts confirmed skips for the current session. Use **Reconnect** to recheck browser access if tracking stalls. Select the YouTube tab first if SkipBar is waiting for it. The menu also lets you pause, resume or quit. Turn on **Launch at Login** to start SkipBar automatically when you sign in. If macOS asks for approval, allow SkipBar under **System Settings → General → Login Items**.

**Background skipping requires the YouTube tab to stay selected.** Start the video with the browser in front, then switch to another app. If you select a different tab in the same browser window, SkipBar waits until you return to the YouTube tab. To keep watching while working, leave YouTube selected in a separate browser window and switch to another app. Keep the YouTube window visible and unminimized.

SkipBar recognizes supported YouTube watch, live and embed URLs. Shorts and YouTube players embedded on third-party sites are outside its scope. Hidden controls, unfamiliar translations and changes to YouTube or browser accessibility data can prevent detection.

## How it works

Every 320 ms, SkipBar checks the selected document through macOS Accessibility. Only one scan runs at a time. It looks for a single enabled Skip button inside the YouTube player, checks for other signs of an ad and rechecks the window, document, player and button before sending `AXPress`. It sends no mouse, keyboard or window activation events.

The **Ads skipped** count increases once the ad and Skip button disappear and the video timeline advances within four seconds. A press can succeed without being counted if the controls disappear too quickly to verify playback.

## Privacy

SkipBar makes no network requests. Diagnostics are off by default. For local troubleshooting, place an empty `Diagnostics.enabled` file beside the app and remove it when finished. If that folder is writable, `Verification.log` records status changes, timestamps, browser and mode, press results and whether focus or cursor position changed at sample times. It excludes page titles, URLs and pointer coordinates.

## Build from source

Install Apple Command Line Tools, then run the following commands.

```sh
git clone https://github.com/roykeyframe/SkipBar.git
cd SkipBar
zsh tests/run.sh
zsh build.sh
```

The build script produces an ad hoc signed universal `SkipBar.app` and checks the deployment target of both architectures. On Apple Silicon with Rosetta, use `ARCH=x86_64 zsh tests/run.sh` to run the detection tests as Intel code. Testing on physical Intel hardware and macOS 13 is still pending.

## License

[MIT](LICENSE)
