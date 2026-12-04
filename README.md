<img src="docs/icon.png" width="72" alt="">

# Dimensionist

A menu bar app for choosing HiDPI resolutions on Apple silicon Macs. Search by width, preview a size on the selected screen, and click **Keep** within 15 seconds. The app restores your previous mode when the preview expires.

Dimensionist is in alpha development. [Build from source](#build-from-source) or [try the interactive scaling preview](https://bp-fln.github.io/dimensionist/).

[![Interactive desktop scaling preview](docs/scaling-preview.png)](https://bp-fln.github.io/dimensionist/)

## Build from source

Requires an Apple silicon Mac running macOS 14 or later and the Xcode Command Line Tools.

```sh
git clone https://github.com/bp-FLN/dimensionist.git
cd dimensionist
./build.sh
open build/Dimensionist.app
```

## Choosing a resolution

1. Open the monitor icon in the menu bar and choose a display.
2. Type a width such as `2560`. **HiDPI** shows Retina modes. **All modes** includes standard-density modes.
3. Pick a size. **Keep** saves the mode through macOS. **Revert** or the 15-second timeout returns to the previous size.

Each row shows the refresh rate Dimensionist will request. When several rates are available for the same size, it prefers the one closest to your current rate.

## What persists after quitting?

The display profile defines which sizes the monitor can offer. Core Graphics selects the active mode. For example, a 2560 × 1440 HiDPI desktop uses a 5120 × 2880 framebuffer, which macOS scales to the connected panel.

**Keep** uses `CGCompleteDisplayConfiguration` with `.permanently`. macOS can restore supported modes at the next login with the same displays attached. Apple documents a session-only fallback for modes the system cannot save permanently. Dimensionist runs when opened and installs no login item. [Apple’s display persistence documentation](https://developer.apple.com/documentation/coregraphics/cgconfigureoption/permanently)

## Extra sizes on external displays

Choose a display to see the modes macOS supports on its current connection. When macOS reports a usable vendor ID, product ID, and an unambiguous native pixel size for an external display, **Scaling profile → Install extra HiDPI sizes** can request additional modes.

Dimensionist generates the profile on your Mac from the selected display’s native dimensions and aspect ratio. The profile applies to displays of that model. Approve the administrator prompt and reconnect the display, or restart if macOS still shows the previous list. macOS decides which requested sizes become available.

Existing profiles are preserved. **Scaling profile → Show installed profile in Finder** reveals the model-specific file under `/Library/Displays/Contents/Resources/Overrides`. To undo a profile you installed with Dimensionist, move that file to the Trash, then reconnect or restart.
