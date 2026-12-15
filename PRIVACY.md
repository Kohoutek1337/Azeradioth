# Privacy Policy

*Azeradioth (WoW addon and Azeradioth Helper for Windows). Last updated: 15 December 2026.*

**Short version: Azeradioth collects no personal data. Nothing about you or your music is sent to us or to anyone else.** There are no accounts, no analytics, no telemetry, no ads and no servers of ours.

## What stays on your computer

**The addon** saves its settings (layout, theme, position and so on) in WoW's usual `SavedVariables` file on your computer, like every addon.

**The helper** works only on your computer:

- It reads the song currently playing from Windows' media controls (title, artist, cover, position) and the volume of the music app, and writes them into the addon's folder (`Interface\AddOns\Azeradioth\Live`) so the addon can show them.
- While WoW is the active window, it reads a small strip of pixels in the bottom-left corner that the addon draws itself, to receive commands such as play or pause. It does not take screenshots, records nothing and keeps nothing of what it reads.
- It keeps a small log, its settings (chosen music app, update and autostart choices) and a copy of itself in `%LOCALAPPDATA%\Azeradioth`. The log contains technical events (for example "music app: Spotify", "command 1"), never song titles.
- It adds one autostart entry to Windows (you can switch it off in the tray menu).

Uninstalling the helper (tray icon > More > Uninstall helper) deletes all of this.

## Network connections

The addon makes no network connections (WoW addons cannot).

The helper connects to the internet for **one purpose only: checking for and downloading its own updates**, at most once a day and only while WoW is not running:

- it asks GitHub (`api.github.com`) for the list of Azeradioth releases, and
- when there is a newer version, downloads it from GitHub (`github.com` and GitHub's download servers) and checks it against the published SHA-256 checksum before installing it.

These requests contain no information about you, your music or your game, only what any web request contains (your IP address and a program name, "AzeradiothHelper"). GitHub's own handling of such requests is described in the [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement). You can switch automatic updates off in the tray menu (More > Update automatically).

## Sharing what you listen to

The addon only writes the current song into the game chat when you ask it to (`/azr np`, or the optional chat announcements you switch on yourself). Those messages are ordinary chat messages that other players see.

## Children

Azeradioth does not collect data from anyone, including children.

## Changes and contact

Changes to this policy are published in this file, with its history on GitHub. Questions: open an issue at [github.com/Kohoutek1337/Azeradioth/issues](https://github.com/Kohoutek1337/Azeradioth/issues).
