# Changelog

## 2.5.1

- Fixed: in the drop-down lists only the first choice was readable, the others were blank.

## 2.5.0 – new name: Sort My Shots

- **Photo Ratio Sorter is now Sort My Shots**, because it has long sorted by more than the ratio. The installer replaces the old version and keeps your settings, presets and the Undo history; the right-click entry changes to *Open in Sort My Shots*. Portable version: copy `app\data` from the old folder.
- **New look:** presets as tabs on top, own headline font, larger headline and counts, every ratio rule with an outline of its real shape. The app no longer uses the Windows accent color.
- **Long lists of folders** are grouped by year (or by the first level) and can be expanded. When most folders would hold a single file, the app offers months instead of days, or years.
- **Own icon and name on the taskbar** instead of those of PowerShell, also when the window is pinned.
- **Shorter guide** in five tabs.
- **Videos** (MP4, MOV, M4V, 3GP, AVI) are sorted together with photos: by aspect ratio, date, orientation and file type. No codec is needed. Turn them off with *Choose types* if you want photos only.
- **Presets:** *Separate videos*, *By year*, *By month*, *By orientation* and *By aspect ratio* set the sorting in one click. Change them, rename them, reorder them, or save your own.
- New level *Kind*: a `Photos` and a `Videos` folder.
- **The task in one sentence** above the result, e.g. *Copy 30 photos from Holiday into the same folder, sorted by date taken*. Click an underlined word to change it.
- The date of a video comes from its name first (`VID_20260712_…`), then from the video itself, with the UTC time of phones converted to your local time.
- The window no longer freezes while a big file is copied, and the time left is estimated from the amount of data.
- A warning before the start when the target drive does not have enough free space.

## 2.4.0

- **Installer** (`PhotoRatioSorter-2.4.0-setup.exe`): no administrator rights, Start menu entry, optional right-click menu and desktop icon, updates over an older version and a proper uninstall in Windows Settings. The portable ZIP stays available.
- When no aspect ratio is ticked, the rules are always shown instead of an empty list, even when sorting by date or orientation first.
- The notice about left out photos has a link to the fix: to the rules, to turn on the missing ratios, or to the codec check for unreadable photos. Rules that are off show how many photos they would take.

## 2.3.0

- Sort by **date taken**, **orientation** or **file type**, not only by aspect ratio, with up to four folder levels (e.g. `2026-07\Panorama`).
- When sorting by orientation, the app asks where square photos should go.
- New default rules: *Up to 16:10*, *Wide* (over 16:10 to 20:9, so 16:9 too) and *Panorama* (over 20:9). Saved rules from older versions stay as they are; 'Reset built-in' switches to the new ones.
- Date from EXIF (JPG, TIFF, HEIC, WebP, RAW) or from the file name; photos without a date go to `No_date`.
- New main window in two columns: settings on the left, the result on the right. Options that do not apply are hidden.
- Photos with the same name from different subfolders are numbered (`_1`, `_2`) without asking. The app asks only about files that already exist in the target.
- Changing the language also changes the default folder names (`Siroke` → `Wide`), except for folders that already exist in the target.
- **Folder preview** with photo counts and an example path of a real photo.
- `.xmp` edit files are copied, moved, renamed and undone together with their photo.
- Folders that are already sorted the same way are skipped and the number of skipped photos is shown.

## 2.2.0 – first public release

- `PhotoRatioSorter.exe` launcher: starts the app without a console window (replaces the old VBScript launcher).
- New icon.
- Photo count per rule and in the main button, merged folders highlighted, warnings for gaps and overlaps.
- Folder actions (new, rename, remove unused) in each rule's folder list.
- Drag & drop and recent folders, resizable window, remaining time while sorting.
- Formatted confirmation and help.
- Undo keeps files replaced with *Overwrite* in a hidden backup folder (`.PhotoRatioSorter_overwritten`).
- English and Slovak texts.
