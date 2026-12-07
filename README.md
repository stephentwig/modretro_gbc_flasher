# Chromatic Flasher for macOS

A native SwiftUI desktop app for checking a connected ModRetro Chromatic, choosing a `.gb` or `.gbc` ROM, backing up the cartridge save, and flashing a compatible cartridge.

![Chromatic Flasher showing a connected device and a verified ROM write](Screenshots/chromatic-flasher.png)

## Build the app

Requirements: macOS 13 or newer and Xcode Command Line Tools.

```sh
./Scripts/build-app.sh
```

This creates `build/Chromatic Flasher.app`. Open it from Finder or copy it to Applications.

## Hardware setup

Install the prerequisites once:

```sh
brew install uv openfpgaloader
uv tool install git+https://github.com/kingbootoshi/chromatic-cli
```

Use ModRetro's official Updater to download the Cart Clinic FPGA image. On launch, the app finds the image in macOS's temporary folder and saves a persistent copy in `~/Library/Application Support/ChromaticFlasher`. If it cannot find the image, choose the `.fs` file in the app's **Setup** panel. The panel shows whether the utility, `openFPGALoader`, and image are ready. **Detect device** runs the non-writing `chromatic loopback` check.

Choose a ROM and click **Flash to cartridge** to review a confirmation before writing. The app then runs `chromatic write-rom` with the selected ROM. That operation backs up save data, erases the cartridge flash, writes the ROM, and checks the result. The progress bar is an elapsed-time estimate; completion is reported only after the command exits successfully and its read-back verification passes. Save backups are kept in `~/Library/Application Support/ChromaticFlasher/saves`.

The upstream CLI currently documents support for an ISSI IS29GL032 (4 MiB) cartridge and an MBC5-style mapper. Flashing can make a cartridge temporarily unbootable if interrupted, and save data can be affected. This project is independent and is not affiliated with ModRetro.
