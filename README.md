# Custom screen saver app for macOS

I got bored of Apple’s default videos, so I made a little app that replaces one with a video of your choice. Once you’ve swapped it, quit the app. macOS handles playback.

**[Download v0.1.2 Beta](https://github.com/0xmsd/ScreenSaverVideoReplacer/releases/download/v0.1.2-beta/ScreenSaverVideoReplacer.zip)** · [Full demo (28s)](https://github.com/0xmsd/ScreenSaverVideoReplacer/raw/refs/heads/main/docs/demo.mp4) · macOS 14+ · Intel & Apple silicon

[![Need for Speed and DarkOrbit playing as macOS screen savers](docs/demo.gif)](https://github.com/0xmsd/ScreenSaverVideoReplacer/raw/refs/heads/main/docs/demo.mp4)

> ⚠️ May cause procrastination. Once the second video in the demo starts, I can’t bring myself to move the mouse.

## Try it

1. Drop in a landscape `.mov` file (H.264 or HEVC).
2. Pick a downloaded Apple Aerial, click **Replace Screen Saver** and approve the admin prompt.
3. Select that scene in **System Settings → Screen Saver**.

Changed your mind? The app backs up the current video first. Go to **Backups → Restore** to bring it back.

The swap affects everyone using that scene on your Mac. This beta isn’t notarized, so macOS may block it.

[App screenshot](docs/main-window.png) · [Video tips, backups & build instructions](docs/guide.md) · [MIT license](LICENSE)
