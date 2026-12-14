# Azeradioth Changelog

## 0.4.0 - Azeradioth: the new engine

CozyTunes is now **Azeradioth**. Delete the old `CozyTunes` addon folder; the new helper retires the old one by itself.

### Added
- **Cover art** next to the song.
- **Progress bar**: click it to jump anywhere in the song. Optional time display.
- **Shuffle** and **volume** buttons (volume: click for a slider, or use the mouse wheel on the speaker).
- **Repeat** via `/azr repeat` and key bindings for shuffle and volume up/down.
- **Real text**: titles and artists are now proper WoW text, in WoW's own fonts (Friz Quadrata, Arial Narrow, Morpheus, Skurri) and any size.
- **Share what you listen to**: `/azr np` posts "Now playing: Title - Artist" to your group, raid, guild or say.
- **Long titles scroll** instead of being cut off.
- **Animated "playing" bars** drawn in game.
- **Class color** theme.
- **Hide while nothing plays** option.
- New macros: Shuffle and Share the song.

### Changed
- **No more freezing**: a new connection between helper and addon (each file is used once per session), so the player keeps updating however long you play.
- The helper is rewritten in Rust and reads your music app through Windows' media controls: it works with Spotify and, for play/pause/skip, with most other players.
- WoW Forever's window is found directly (no more guessing by title).
- Chat announcements are now real chat text.
- Slash command is now `/azr` (or `/azeradioth`).

### Notes
- The helper creates its connection files the first time WoW starts with it; if the player says so, type `/reload` once.

---

*Versions below were released as CozyTunes.*

## 0.3.1

### Changed
- The pixel mark in the bottom-left corner is now almost invisible:
  - It only appears for a split second after you press a button, and is gone the rest of the time.
  - It uses very dark grays instead of bright colors, and is smaller (18x3 pixels).
  - It always sits in the exact bottom-left corner of the game image, at every resolution, UI scale and window size.
- Button presses are recognized reliably even with changed brightness or gamma settings (the mark carries its own reference shades).

## 0.3.0 - Chat integration

### Added
- **Chat tab bar layout**: Previous, Play/Pause and Next plus the current song sit right next to your chat tabs, with no extra window. Fades together with the chat tabs (optional).
- **Song announcements in chat** (experimental): `[CozyTunes] Now playing: Title - Artist` whenever a new song starts. The song is drawn in WoW's chat font (Arial Narrow) with a chat-style shadow, so it looks like normal chat text.
  - Choose the chat window and the song color (white, gold, theme title, theme accent).
  - `/ctunes announce` toggles it, "Test announcement" in the settings shows a sample.
- New font option "WoW chat (Arial Narrow)" for every layout. Falls back to a condensed Arial when Arial Narrow is not installed.
- `/ctunes debug` shows what the addon receives from the helper (useful for bug reports).

### Changed
- The settings page scrolls (mouse wheel) to make room for the new chat options.

### Known limitations
- Song names in chat are images: they can't be copied or linked to other players.
- Older chat lines may change after 20 further songs (the images are reused).

## 0.2.0 - The polish update

### Added
- **Three layouts**: *Card* (compact, two lines), *Bar* (one slim line) and *Text only* (just the song, no frame, fits right into your UI).
- **11 themes**: Cozy, Azeroth (WoW tooltip look), Parchment, Midnight Glass, Catppuccin Mocha, Rose Pine, Tokyo Night, Dracula, Nord, Elwynn and Minimal.
- **Custom theme**: pick your own background, border, title, artist and accent colors.
- **Border styles**: thin line, WoW tooltip or none.
- **Fonts**: Segoe UI, Bahnschrift, Georgia, Palatino, Trebuchet or Consolas (applies after /reload).
- **Settings in the game menu**: Options > AddOns > CozyTunes, the AddOns button on the minimap, `/ctunes config` or right-click the player.
- **Action bar macros**: drag Play/Pause, Previous, Next and Show/Hide straight from the settings onto your bars (`/ctunes macros` creates them all).
- Scale, width per layout, background opacity.
- Buttons only on mouseover, fade out until mouseover (with adjustable idle opacity), hide in combat.
- Left-click the player to play/pause, mouse wheel to skip tracks, right-click for settings.
- Animated "now playing" icon, text shadow, soft fade for long titles.
- New slash commands: `/ctunes config`, `/ctunes layout card|bar|text`, `/ctunes theme <name>`, `/ctunes macros`.

### Changed
- The player is much smaller by default.
- The helper now sends white text and icons, so all colors, sizes and layouts change instantly in-game.
- The helper only writes an image when something changed, which means far less disk activity.
- Helper is now 92 KB (was 350 KB).

## 0.1.2

### Fixed
- Card no longer flickers every second (the previous image stays visible while the next one loads).
- Spotify Desktop was not detected on newer Spotify versions, so the card showed "Spotify is not running" and the buttons fell back to Windows media keys. Detection no longer depends on Spotify's window type.

### Changed
- The helper log now lists Spotify's windows when Spotify cannot be found.

## 0.1.1

### Fixed
- Helper did not detect the WoW Forever window on some systems, so the card stayed on "waiting for the Helper".
  - Detects the game window in more ways (window class and title).
  - Remembers the addon folder when you start the Helper from `Interface\AddOns\CozyTunes\Helper`, so it works even when Windows does not reveal the game's install path.

### Added
- Helper log file at `%LOCALAPPDATA%\CozyTunes\helper.log` for troubleshooting.
- The chat hint for a missing Helper now points to the log file.

## 0.1.0 (first release)

### Added
- Now-playing card in-game: track title, artist and play/pause state from Spotify Desktop, updated every second.
- Playback controls on the card: Previous, Play/Pause, Next.
- Key bindings (Options > Key Bindings > AddOns > CozyTunes): Play/Pause, Next, Previous, Show/Hide card.
- Slash commands: `/ctunes` (toggle), `lock`, `unlock`, `scale <0.5-2>`, `reset`, `play`, `next`, `prev`, `status`, `help`.
- Movable, lockable and scalable card; position is saved per account.
- CozyTunes Helper for Windows (separate download):
  - Installs itself on first start and then starts with Windows automatically.
  - Sleeps until WoW Forever runs with CozyTunes enabled, uses almost no resources.
  - Updates itself when a newer helper ships with the addon.
  - `CozyTunesHelper.exe --uninstall` removes it again.
- Login hint in chat when the Helper is missing or not running.

### Known limitations
- Windows only, Spotify Desktop only (no web player).
- No cover art and no progress bar yet (Spotify's window title only shows artist and title).
- Controls only work while WoW is the active window, in windowed or borderless fullscreen mode.
- A tiny 16x4 pixel mark sits in the bottom-left corner of the screen; the Helper reads it to receive button presses.
