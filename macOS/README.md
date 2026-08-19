# XColumn Mac prototype

A native macOS proof of concept for viewing several X timelines side by side.

## Current scope

- Multiple persistent `WKWebView` columns
- Shared, persistent X login and cookies
- Home, Notifications, and Explore defaults
- Add, remove, configure, and drag-handle reorder columns
- Per-column automatic soft refresh (15–300 seconds)
- Refresh postponement while typing, reading older posts, or while the app is hidden
- Automatic activation of X's queued “new posts” banner when available
- Immediate DOM monitoring for “N posts” banners while at the timeline top
- Automatic-update suspension while scrolling or reading older posts
- Double-click the top toolbar to zoom or restore the window
- Per-column back and start-page buttons
- Automatic restoration of each column's last visited URL after relaunch
- Lightweight X layout CSS for narrow columns

## Run

Requires macOS 14 or later and Xcode 16 or later.

```sh
cd macOS
./build-app.sh
open ".build/XColumn Mac.app"
```

Log into X in one column. The session is stored by WebKit and shared by all columns.

This prototype intentionally does not yet include Chrome extensions, profiles,
the Windows updater, or Win32 window snapping.
