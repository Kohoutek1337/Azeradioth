<p align="center"><img src="brand/azeradioth-icon-400.png" width="140" alt="Azeradioth"></p>

# Azeradioth

Your music inside **WoW Forever**: what's playing, with cover, and play, pause, skip, jump and volume without leaving the game. Works with Spotify, Apple Music, Amazon Music, TIDAL, Deezer, YouTube Music in the browser and other players that use Windows' media controls.

## Download

<!-- download:start -->
### [⬇ Helper 0.5.1 for Windows (AzeradiothHelper.exe)](https://github.com/Kohoutek1337/Azeradioth/releases/download/v0.5.1/AzeradiothHelper.exe) · alpha test version

Got the addon from CurseForge? Then this is all you need: double-click it **once**, then type `/reload` in WoW.

**[⬇ Addon + helper 0.5.1 (ZIP)](https://github.com/Kohoutek1337/Azeradioth/releases/download/v0.5.1/v.0.5.1-Azeradioth-with-Helper.zip)**: everything in one, for installing without CurseForge.

[All versions and checksums](https://github.com/Kohoutek1337/Azeradioth/releases)
<!-- download:end -->

[Code signing policy](CODE_SIGNING.md) · [Privacy policy](PRIVACY.md) · Code signing: free code signing by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org) (applied for; releases are unsigned until then)

<p align="center"><img src="brand/radio_ingame.gif" width="520" alt="The optional Car Radio skin"></p>

## Install

**Addon from CurseForge:** download the **helper** above and double-click it **once** (if Windows warns you: *More info* → *Run anyway*). It installs itself and starts with Windows from then on. Then type `/reload` in WoW. When the addon gets a new version, it tells you in-game if the helper needs one too.

**With the ZIP:**

1. Close WoW and unzip into `World of Warcraft\_forever_\Interface\AddOns` (you should end up with `AddOns\Azeradioth\Azeradioth.toc`).
2. Double-click `AddOns\Azeradioth\Helper\AzeradiothHelper.exe` **once**. If Windows warns you: *More info* → *Run anyway* (see [Security and privacy](#security-and-privacy)).
3. Start your music app and WoW (windowed or borderless). If the player asks for it, type `/reload` once.

The helper lives in the **tray** (the icons next to the clock): hover it to see what it sees, right-click it to choose your music app, open the log or quit (restart and uninstall are under *More*).

**Updating** from an older version: close WoW completely before unzipping (new addon files are only picked up at a full start), then start WoW. The running helper updates itself.

Coming from CozyTunes? Delete the old `CozyTunes` folder first.

| Part | What it is | Where it comes from |
|---|---|---|
| **Addon** (`Azeradioth`) | The in-game player: layouts, themes, Car Radio, chat integration, macros | CurseForge or the GitHub release |
| **Helper** (`AzeradiothHelper.exe`) | A small Windows program (Rust) that connects WoW and your music app | GitHub release only (CurseForge does not allow programs) |

## Features

- **Layouts**: card, slim bar, text only, inside the chat tab bar, or the **Car Radio**.
- **Car Radio** (optional skin): a dot-matrix display with scrolling title, an RDS line that alternates between your music app and the zone you're in, RND/RPT/TA indicators, a volume knob with an LED ring (scroll or drag it), three slim transport buttons, six body colors (midnight, graphite, silver, crimson, emerald, royal), and an optional station row that lights up where you are (PvP, quest, dungeon, raid, city, inn).
  - Display animations: dolphin, dragon, fishing bobber, campfire, a random one per song, or **"What you're doing"**: a campfire while you rest, the bobber while you fish, the dragon in combat, a celebration when you level up.
- **TA (traffic announcement)**: the music turns down while the game talks to you, and comes back up afterwards. Works with [Spoken](https://www.curseforge.com/wow/addons/spoken) voice lines, WoW's text to speech, talking heads and cinematics. Level and sources are adjustable.
- **Any music app**: the helper follows the app that plays, or the one you choose (in the addon or the tray). Volume control works for every app with its own sound (like the Windows volume mixer).
- Cover, progress bar with seeking, shuffle, repeat, 13 themes, WoW fonts, chat announcements, `/azr np`, macros for the action bars, key bindings.

### For addon authors: TA

Any addon can turn the music down while it plays something:

```lua
if Azeradioth and Azeradioth.Duck then
    Azeradioth:Duck("MyAddon", true)   -- starts speaking
    -- ...
    Azeradioth:Duck("MyAddon", false)  -- done
end
```

## How it works

WoW addons run in a sandbox: no internet, no other programs, no files at runtime except their own. Azeradioth uses two one-way channels that need no access to the game itself. The full specification is in [docs/PROTOCOL.md](docs/PROTOCOL.md).

```
 Music app                    Azeradioth Helper                      WoW Forever + addon
 ---------                    -----------------                      -------------------
 Windows media   --reads-->  writes one-shot files    --files-->     Live\f*, r*, c*, cv*
 controls (GSMTC)            (numbers as picture sizes,              read once each:
                             text, cover)                            state, title, artist, cover

 play, pause,    <---------  reads a few dark pixels  <--screen--    tiny strip in the bottom-left
 skip, seek...               while WoW is active                     corner for 0.2 s per message
```

**Helper to addon: one-shot files.**
- WoW reads every file once and keeps it until `/reload`, so the helper keeps pools of placeholder files in `Interface\AddOns\Azeradioth\Live\` and fills each one just before the addon reads it, once.
- The addon can't read pixels, but it can read an image's size: an empty picture of `w x h` pixels carries a number. Text travels one character per file, the cover as a 128 x 128 picture.
- The addon reads a small "frame" file every 1.5 s (faster right after a click). A frame says how many state records exist; new records hold play state, position, length, volume, and where the title, artist and cover are.
- Records carry a checksum with a session number (new at every `/reload`), so leftovers from older sessions are ignored.

**Addon to helper: the pixel strip.**
- When you press a button, the addon shows a short row of 3 x 3 pixel cells in the exact bottom-left corner of the game image for 0.2 s. The cells are very dark grays; two of them are reference shades, so gamma and brightness settings don't matter.
- The message carries the command (play/pause, next, previous, seek, shuffle, volume, repeat, music app choice, TA), a session number and how far the addon has read, plus a checksum.
- The helper reads only this strip, only while WoW is the active window, and passes the command to the music app.

## Security and privacy

The helper:
- connects to the internet only to check GitHub for its own updates (see below), and needs no Spotify login,
- does not read or modify game memory, inject anything or send keys to WoW,
- does not automate anything in the game: it only reacts to clicks on Azeradioth's own buttons,
- reads the song from Windows' media controls, the volume of the music app (Windows' volume mixer), and the pixel strip,
- changes only the music app's volume (when you ask, or for TA), and puts it back when WoW closes,
- writes only inside `Interface\AddOns\Azeradioth` and `%LOCALAPPDATA%\Azeradioth`,
- checks GitHub for its own updates once a day, while WoW isn't running, and installs them after checking their SHA-256 checksum; nothing about you or your music is sent (tray menu > More > *Update automatically* switches this off),
- adds one autostart entry: `HKCU\Software\Microsoft\Windows\CurrentVersion\Run\AzeradiothHelper` (switch it off in the tray menu),
- shows an icon in the tray while it runs.

Every release is built by GitHub Actions from this repository. `SHA256SUMS.txt` lists the checksums, and the build provenance proves which commit a file came from:

```
gh attestation verify AzeradiothHelper.exe --repo Kohoutek1337/Azeradioth
```

**Blizzard's rules**: Blizzard has not approved third-party programs like this one. The helper reads screen pixels the addon draws itself and does not interact with the game, but use it at your own discretion.

## Install (details)

1. Install the addon (CurseForge, or unzip `v.X.Y.Z-Azeradioth-with-Helper.zip` into `_forever_\Interface\AddOns`).
2. Put `AzeradiothHelper.exe` into `Interface\AddOns\Azeradioth\Helper\` (already there in the *with-Helper* ZIP).
3. Double-click it **once**. It copies itself to `%LOCALAPPDATA%\Azeradioth`, starts with Windows and sleeps until WoW runs. Its icon sits in the tray.
4. Play something in your music app and start WoW (windowed or borderless fullscreen).

**Updates**: when the addon folder holds a newer helper (`Helper\version.txt`), the running helper hands over to it the next time WoW starts.
**Uninstall**: right-click the tray icon > *More* > *Uninstall helper…* (or run `AzeradiothHelper.exe --uninstall`), then delete the addon folder. This removes the helper, its autostart entry and its exchange files.
**Coming from CozyTunes**: delete the `CozyTunes` addon folder; the new helper stops and removes the old one.

## Troubleshooting

| Symptom | Check |
|---|---|
| "Helper not running" | Is `AzeradiothHelper.exe` running (Task Manager)? Run it once from the addon folder, then `/reload`. |
| "Helper is preparing its files" | First start after installing or updating: wait a moment, then `/reload`. |
| "No music app found" | Start your music app: it has to show up in Windows' media controls (the box that appears when you press a media key). |
| Spotify isn't found, other apps are | In Spotify: *Settings > Display > Show desktop overlay when using media keys* must be **on**. Without it Spotify doesn't tell Windows what it plays. |
| The wrong app is followed | Choose yours: Options > AddOns > Azeradioth > *Music app*, `/azr player spotify`, or the tray menu. |
| The volume knob does nothing / shows no level | The app needs to have played a moment (Windows only creates its volume entry then). Browsers: the volume of the whole browser changes. |
| New features don't show up after an update | Close WoW completely and start it again (`/reload` doesn't load new addon files). |
| Buttons don't react | WoW must be the active window and run windowed or borderless. |
| Anything else | `/azr debug`, `/azr status` and `%LOCALAPPDATA%\Azeradioth\helper.log` |

## Development

```
helper/                 the helper (Rust). `cargo test` runs the protocol tests on any OS;
                        the program itself builds on Windows (CI). On Linux it can be type-checked
                        for Windows with the std sources: RUSTC_BOOTSTRAP=1 cargo check
                        -Zbuild-std=std,panic_abort --target x86_64-pc-windows-msvc
addon/Azeradioth/       the addon (Lua): Link.lua = protocol, Azeradioth.lua = player + settings,
                        Radio.lua = Car Radio skin, Duck.lua = TA, RadioData.lua = generated
tools/test_addon.py     end-to-end test of the addon against a WoW stand-in and a simulated helper
tools/package.py        builds both ZIPs, checksums and release notes into dist/
tools/set_version.py    writes VERSION into every file that carries it
tools/curseforge_upload.py
docs/PROTOCOL.md        the link protocol
brand/                  icon, Car Radio textures, LCD font and display animations, and their
                        generators (python3 brand/lcdfont.py && python3 brand/radio_assets.py)
```

## Releasing

1. Put the new version into `VERSION` and add a `## X.Y.Z` section at the top of `CHANGELOG.md`.
2. Commit and push to `main`. **Build** tests the addon and the helper and packages everything (download it from the run).
3. **Actions > Release > Run workflow**, choose *beta*, *alpha* or *release*. It builds the helper, creates the GitHub release `vX.Y.Z` with both ZIPs, the helper, checksums and provenance, and uploads `v.X.Y.Z-Azeradioth.zip` (without the .exe) to CurseForge.

### CurseForge setup (once)

**Settings > Secrets and variables > Actions**

| Kind | Name | Value |
|---|---|---|
| Secret | `CF_API_TOKEN` | token from https://authors.curseforge.com/account/api-tokens |
| Variable | `CF_PROJECT_ID` | `1874586` |
| Variable (optional) | `CF_GAME_VERSIONS` | game version ids; without it the newest WoW Forever version is used (type 88568; 1.60.1 = 17053) |
| Variable (optional) | `CF_RELEASE_TYPE` | `beta` (default), `alpha` or `release` for tag pushes |

**Actions > CurseForge game versions** lists all ids.

## License

See also: [Code signing policy](CODE_SIGNING.md) · [Privacy policy](PRIVACY.md) · [Code of conduct](CODE_OF_CONDUCT.md)


MIT, see [LICENSE](LICENSE). Not affiliated with Spotify, Apple, Amazon, TIDAL, Deezer, Pioneer or Blizzard Entertainment. All artwork (icon, radio, display animations, LCD font) is original.
