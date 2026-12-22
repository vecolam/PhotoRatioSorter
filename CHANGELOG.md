# Changelog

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
