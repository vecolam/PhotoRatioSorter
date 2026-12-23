# Sort My Shots

*(called Photo Ratio Sorter before version 2.5)*

A small Windows app that sorts photos and videos into folders by their **aspect ratio** (square, standard, wide, panorama, or any ranges you define), by the **date taken**, **orientation** or **file type** – or by several of them at once, e.g. `2026-07\Panorama`. It can also put the ratio in front of the file name (`1.50_IMG_4101.jpg`), so photos with the same shape line up next to each other, for example in Photoshop's Contact Sheet.

![Main window](docs/main.png)

## Features

- **Sort by aspect ratio, date taken, orientation or file type**, up to four folder levels deep.
- **Square photos** – when sorting by orientation, you choose whether they get their own folder, join the landscape or portrait ones, or stay where they are.
- **Date folders** the way you like them: `2026`, `2026\2026-07`, `2026-07`, `2026\2026-07-12` or `2026-07-12`. The date is read from the photo (EXIF, including RAW), otherwise from the file name (`IMG_20260712_…`, `IMG-20260712-WA0003`). Photos without any date go to `No_date`.
- **Presets** as tabs on top – *Separate videos*, *By year*, *By month*, *By orientation*, *By aspect ratio*; change them, reorder them or save your own.
- **The task in one sentence** – read what will happen and click an underlined word to change it.
- **Folder preview** – see every folder that will be created and how many photos it gets, before anything happens. Long lists are grouped by year, and when most folders would hold a single file, the app offers coarser sorting.
- **Rules by aspect ratio** – default bands *1x1 Square*, *Up to 16:10* (4:3, 3:2 and other common photo formats), *Wide* (over 16:10 to 20:9, so 16:9 too) and *Panorama*; add your own (`16:9`, `20x10` or a plain number). The ratio is always the long side divided by the short side, so portrait and landscape photos of the same shape go together.
- **Photo count per rule** before you start, and a check that warns about gaps or overlaps between rules.
- **Several rules into one folder** – merged folders are highlighted with the same color.
- **Edit files go along** – `.xmp` files next to a photo or video are copied, moved and renamed together with it.
- **Three modes** – *Copy*, *Move originals*, or *Rename only* (adds the ratio prefix without moving anything).
- **Three targets** – the working folder, each subfolder separately, or another folder.
- **Undo** of the last action. Files replaced with *Overwrite* are kept in a hidden backup folder until the next action.
- **Confirmation** with a breakdown per folder before anything is changed.
- **Right-click menu** in Explorer: *Open in Sort My Shots* on any folder (optional).
- Drag & drop of folders, recent folders, resizable window, light and dark theme.
- **English and Slovak** – chosen from the Windows language, can be changed in Settings.

## Requirements

- Windows 10 or 11
- Windows PowerShell 5.1 – already part of Windows, nothing to install
- **Videos:** MP4, MOV, M4V, 3GP and AVI, no codec needed. Their date comes from the file name first (an edited video carries the date of the export inside), then from the video itself.
- **Photos:** JPG, PNG, BMP, TIFF and GIF work out of the box. HEIC/HEIF, WebP, AVIF and RAW files (DNG, CR2, CR3, NEF, ARW, ORF, RW2, RAF, …) need the matching free extension from the Microsoft Store (*HEIF Image Extensions*, *WebP Image Extensions*, *Raw Image Extension*). **Settings → Check codecs** shows what is missing.

## Installation

Download from [Releases](../../releases) – pick one:

**Installer – `SortMyShots-x.y.z-setup.exe`** (recommended)

Run it and follow the steps. It installs for the current user only, needs no administrator rights and can add the right-click menu for folders. A newer version installs over the old one and keeps your settings. This also works over Photo Ratio Sorter 2.4: its shortcuts and right-click entry are replaced.

**Portable – `SortMyShots-x.y.z.zip`**

1. **Before extracting:** right-click the ZIP → *Properties* → tick **Unblock** → *OK*. This tells Windows the files are trusted and avoids security warnings.
2. Extract the folder anywhere, e.g. `Documents\SortMyShots`.
3. Start **`SortMyShots.exe`**.

Updating from an older portable version: copy its `app\data` folder into the new `app` folder to keep your settings.

The portable version writes nothing outside its folder, except the optional right-click menu entry (current user only).

> **"Windows protected your PC"?** The installer and the launcher are not code-signed (a certificate costs money every year), so SmartScreen may stop them the first time. Click *More info* → *Run anyway*. The launcher only starts `SortMyShots.ps1` from the same folder; its source code is in [`tools/launcher/Launcher.cs`](tools/launcher/Launcher.cs).

## How to use

1. **Working folder** – *Browse*, drag a folder onto the window, or right-click a folder in Explorer.
2. **Action** – start with **Copy** to see the result safely, then use *Move originals* when you are happy with it.
3. **Preset** – pick a tab, or set *sort by … then by …* yourself and save it with the **…** button. The line under the headline shows where a real photo from your folder will end up.
4. **Result** – the right side lists the folders and how many photos each one gets. When sorting by aspect ratio, tick the rules you want and pick a target folder for each.
5. Press the main button (e.g. *Copy 39 photos*) and confirm.

![Confirmation](docs/confirm.png)

**Undo** reverts the last action: deletes the copies, moves files back or restores the original names. Files that changed in the meantime are skipped.

![Folder preview](docs/preview.png)

**Lightroom users:** photos that are in a Lightroom catalog should be moved and renamed inside Lightroom, otherwise the catalog loses track of them.

**Tolerance at rule bounds** (Settings, default 0.005): a photo just next to a bound – e.g. a 16:9 photo cropped by a pixel – goes to the rule with the closed bound (≥ or ≤) instead of ending up in a different folder.

**Ratio prefix** – `1.60_` (dot) by default; a comma (`1,60_`) can be chosen in Settings. Already prefixed photos are recognized in both forms and never get a second prefix.

## Privacy

The app works offline. It does not connect to the internet and collects nothing. Settings, the Undo history and the error log are stored in `app\data` next to the app.

## Uninstall

**Installed version:** Windows *Settings → Apps → Installed apps → Sort My Shots → Uninstall*. It removes the app, its shortcuts and the right-click menu, and asks whether to delete your settings too. Your photos are never touched.

**Portable version:** *Settings → Remove from context menu* (if you added it), then delete the folder.

## Files

| Path | What it is |
|---|---|
| `SortMyShots.exe` | Launcher – starts the app without a console window |
| `SortMyShots.ps1` | The app (loads the parts in `app\lib`) |
| `app\lib\` | Program parts |
| `app\lang\` | Texts – `en.json`, `sk.json` |
| `app\fonts\` | Fonts of the window and their licenses |
| `app\data\` | Your settings, Undo history, error log (created on first start) |
| `app\SortMyShots debug.bat` | Starts the app with a visible console – shows errors if something goes wrong |
| `tools\` | Scripts to build the launcher, the icon, the installer and the release ZIP |

## Building from source

The repository does not contain the compiled launcher. To get it:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-launcher.ps1
```

It uses the C# compiler that comes with Windows (.NET Framework 4). Without the launcher the app can be started with `app\SortMyShots debug.bat`.

Other scripts: `tools\make-icon.ps1` draws the icon, `tools\build-release.ps1` builds the installer and the portable ZIP into `dist\` (the installer needs [Inno Setup 6](https://jrsoftware.org/isinfo.php)).

## Adding a language

Copy `app\lang\en.json` to e.g. `de.json`, change `Meta` (name, code, Windows cultures) and translate the texts. The app picks it up on the next start.

## License

[MIT](LICENSE). The bundled font Bricolage Grotesque is under the SIL Open Font License (`app\fonts\*-OFL.txt`).
