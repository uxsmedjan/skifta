<p align="center"><img src="docs/icon.png" width="120" height="120" alt="Fönsterskift app icon"></p>

# Fönsterskift

Switch between individual windows with Command–Tab. Three windows from one browser get three rows, each with its own title.

**macOS 14+ · English and Swedish · No third-party packages · MIT**

## Build from source

Use a Mac with full Xcode 26 or newer for Icon Composer support. The build targets the architecture of the local Mac. The local development build uses an ad hoc signature.

1. Open a terminal in this project folder.
2. Run the tests and build.

   ```sh
   swift test
   ./build.sh
   ```

3. Copy `build/Fönsterskift.app` to Applications.
4. Open the app. It runs in the menu bar without a Dock icon.

## First use

If you use AltTab Local, quit it normally and check that native Command–Tab works. Fönsterskift waits while AltTab Local runs.

1. Open Fönsterskift and choose **Open Accessibility**.
2. In System Settings → Privacy & Security → Accessibility, allow Fönsterskift.
3. Return to Fönsterskift and enable **Switch windows with ⌘Tab**.
4. Open three separate windows in one app. Hold Command and press Tab to see the individual titles.

<img src="docs/window-list.png" alt="A list with separate rows for several windows from one app" width="410">

The example uses synthetic titles and sample icons.

| Action | Result |
| --- | --- |
| Tap Command–Tab | Select the previous eligible window. |
| Hold Command and press Tab | Show the list after about 100 ms and move forward. |
| Hold Command and press Shift–Tab | Move backward. |
| Release Command | Focus the highlighted window. |
| Press Q while the list is visible | Quit the highlighted app, including all its windows. Finder keeps running. |
| Press W while the list is visible | Close the highlighted window. |
| Press Escape before releasing Command | Cancel without changing focus. |

Fönsterskift follows the system appearance. The list opens on the focused window’s display when macOS reports its position. Duplicate titles get numbers. Apps without accessible windows have no entries.

The menu icon hides by default while switching is active. Open the app again in Finder or Spotlight for settings, permission status and Quit. Use **Always show menu bar icon** to keep a visible pause control.

## Access and limits

The app uses Accessibility to read window names, bounds and focus. A session event tap handles the switcher chord while you enable the feature. Fönsterskift does not write system shortcut settings. Pausing or quitting releases its event tap. The app does not log keys, save window titles, take screenshots or upload usage. It keeps recent window references in memory and stores preferences locally.

The app combines focused-window observations with visible window stacking order. It reads window metadata without capturing pixel data. It attempts to restore minimized windows and unhide apps. macOS and the target app determine which windows Accessibility exposes and whether a focus request succeeds. Windows on other Spaces, full-screen surfaces, apps that respond slowly and windows with unusual Accessibility implementations need extra testing. Some keyboard utilities or secure input modes may intercept the shortcut first.

## Implementation

This is a new Swift implementation. It uses public AppKit, Core Graphics and Accessibility interfaces. This repository contains no AltTab sources, translations, images, fonts or shortcut-recording library. The unit tests cover navigation, duplicate titles and keyboard event decisions with synthetic input. They do not take over Command–Tab.

## Updates and removal

Choose **Open at Login** if you want the app to start when you sign in. The app has no automatic updater, telemetry, account or network service.

To update, quit the app, build a new copy and replace the old one. macOS may ask you to grant permissions again after a locally signed rebuild.

1. Turn off **Open at Login**.
2. Quit Fönsterskift.
3. Move the app to the Trash.
4. Remove its Accessibility entry in System Settings if you granted access.

## License

See the [MIT license](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md). The build copies both files into the app bundle.
