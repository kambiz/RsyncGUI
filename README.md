# RsyncGUI

A native **Apple Silicon macOS app** that gives `rsync` a clean graphical interface — no Terminal required.

Built with SwiftUI, targeting macOS 13 Ventura and later.

---

## What It Does

`rsync` is a powerful file synchronization tool built into every Mac, but it requires using the Terminal and remembering the right flags. RsyncGUI wraps it in a simple two-panel window: pick your folders, choose your options, click Sync.

It's useful for:
- Backing up folders to an external drive
- Mirroring a working directory to a second location
- Doing a safe **dry run** to preview what would change before committing
- Keeping two folders in sync over a network share

---

## Features

| Feature | Description |
|---|---|
| 📁 **Folder picker** | Native browse dialogs — no typing paths |
| 🗂️ **Archive mode** | Preserves permissions, timestamps, symlinks, and ownership |
| 📋 **Verbose output** | See every file being transferred in real time |
| 🗑️ **Delete extra files** | Optionally remove destination files that no longer exist in source |
| 🔍 **Dry run** | Simulate the sync without copying or deleting anything |
| 🗜️ **Compress** | Enable compression (useful for transfers over a network) |
| ✅ **Checksum** | Use file checksums instead of size/timestamp for comparison |
| 🙈 **Exclude hidden files** | Skip dot-files like `.DS_Store`, `.git`, etc. |
| ⚙️ **Custom flags** | Pass any additional `rsync` flags you need |
| 📺 **Live output** | Scrolling terminal output with Copy and Clear buttons |
| ⛔ **Cancel** | Terminate the sync at any time |
| 🟢 **Status indicator** | Header shows Running / Completed / Failed with exit code |

---

## Requirements

- **Mac with Apple Silicon** (M1, M2, M3, or later)
- **macOS 13 Ventura** or later
- **Xcode** (free on the Mac App Store) to build from source

> `rsync` is built into macOS — no additional tools needed at runtime.

---

## Getting Started

### 1. Install Xcode

Open the **Mac App Store**, search for **Xcode**, and install it (free, ~7 GB).  
Launch it once and accept the license agreement.

### 2. Open the Project

Double-click **`RsyncGUI.xcodeproj`**.  
Xcode will open the project automatically.

### 3. Build & Run

Press **⌘R** or click the **▶ Play button** in the top-left toolbar.  
The app will compile and launch — typically 10–15 seconds the first time.

---

## How to Use

1. **Choose a Source folder** — click the folder icon next to "Source" and browse to the folder whose contents you want to copy.
2. **Choose a Destination folder** — click the folder icon next to "Destination" and browse to where you want files copied to.
3. **Select options** as needed (see the table above). If you're unsure, the defaults (Archive + Verbose) are a safe starting point.
4. **Click Sync** (or press **⌘Return**).
5. Watch the live output on the right. A green **Completed** status means everything succeeded.

### Tip: Use Dry Run First

Enable **Dry run (-n)** before your first sync on any pair of folders. This simulates the operation and prints exactly what *would* happen — without touching any files. Once you're happy, uncheck it and sync for real.

### Warning: Delete Extra Files

The **Delete extra files** option removes files from the destination that don't exist in the source. This is useful for true mirroring but can result in data loss if your folders are wrong. Always do a dry run first when using this option.

---

## Exporting a Standalone .app

Once built in Xcode, you can export a shareable `.app` that runs without Xcode:

1. In Xcode: **Product → Archive**
2. In the Archive window: **Distribute App → Custom → Copy App → Next → Export**
3. Save the exported `RsyncGUI.app` and move it to `/Applications`

> **Note:** The app is unsigned (no paid Apple Developer certificate). The first time you open the exported `.app`, macOS Gatekeeper may block it.  
> To allow it: **right-click the app → Open → Open**.

---

## How It Works Internally

RsyncGUI shells out to `/usr/bin/rsync` (the system-installed version) with arguments built from your UI selections. The source path is passed with a trailing `/` so rsync copies the *contents* of the source folder into the destination — this is standard rsync behavior and avoids unwanted folder nesting.

Output is streamed in real time via `Pipe` and `readabilityHandler`, so you see progress as it happens rather than waiting for the process to complete.

---

## Project Structure

```
RsyncGUI/
├── RsyncGUI.xcodeproj/       # Xcode project file (open this)
│   └── project.pbxproj
└── RsyncGUI/
    ├── RsyncGUIApp.swift     # App entry point (@main)
    └── ContentView.swift     # All UI and rsync logic
```

---

## License

This project is released into the public domain. Use it however you like.
