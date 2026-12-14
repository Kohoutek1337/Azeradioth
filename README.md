# CozyTunes

Spotify inside **WoW Forever**: see what's playing and play, pause or skip without leaving the game.

CozyTunes has two parts:

| Part | What it is | Where it comes from |
|---|---|---|
| **Addon** (`CozyTunes`) | The in-game player: layouts, themes, chat integration, macros | CurseForge or the GitHub release |
| **Helper** (`CozyTunesHelper.exe`) | A 95 KB Windows program that connects WoW and Spotify | GitHub release only (CurseForge does not allow programs) |

## How it works

WoW addons run in a sandbox: they cannot reach the internet, other programs or files at runtime. CozyTunes uses two channels that need no access to the game itself.

```
 Spotify Desktop                 CozyTunes Helper                    WoW Forever + addon
 ───────────────                 ────────────────                    ───────────────────
 window title     ──reads──▶    renders images        ──writes──▶   Media\np_XX.tga  ──▶ player shows them
 "Artist - Title"               (white text + icons)                 (one file per second, 60 slots)

 play / pause /   ◀──media──    reads 18x3 pixels     ◀──screen──   tiny dark mark in the bottom-left
 next / previous    command      while WoW is active                  corner, shown only after a click
```

**Spotify → WoW (images)**
- The helper reads the current song from Spotify's window title.
- Once per second it writes an image into the addon's `Media` folder. The image holds the title and artist as white text plus a few icons; the addon colors, crops and arranges them (themes, layouts).
- The addon shows the file that belongs to the current second (`np_<unix time % 60>.tga`). Rotating through 60 files keeps WoW's texture cache from showing old images. Files are only rewritten when their content changes.
- **Size channel**: the addon can't read pixels, but it can read an image's size. Two tiny empty images per second (`ia_XX`, `ib_XX`) encode the width of the song text and a track counter. That is how the addon notices a new song and can announce it in chat.
- **Chat lines**: for each new song the helper writes `chat_NN.tga`, the song in WoW's chat font with a chat-style shadow, which the addon embeds in a chat message.

**WoW → Spotify (pixel mark)**
- When you press a button, the addon shows a tiny mark (6 cells of 3x3 pixels, very dark grays) in the exact bottom-left corner of the game image for about a third of a second.
- Two cells are reference shades; the others carry the command, a sequence number and a checksum, one bit per color channel. Reading relative to the references makes it independent of gamma or brightness settings.
- The helper reads only these few pixels, and only while WoW is the active window. It then sends the command to Spotify (`WM_APPCOMMAND`), or presses the media keys if Spotify isn't found.

**Status**: the helper writes `HelperStatus.lua` (version, heartbeat). WoW reads it at login and `/reload`, so the addon knows whether the helper is installed.

## Security and privacy

The helper:
- never connects to the internet and needs no Spotify login,
- does not read or modify game memory and does not inject anything into WoW,
- does not automate anything in the game: it only reacts to clicks on the CozyTunes buttons,
- reads only Spotify's window title and an 18x3 pixel area in the corner of the WoW window,
- writes only inside `Interface\AddOns\CozyTunes` and `%LOCALAPPDATA%\CozyTunes` (copy of itself, `helper.log`, `addon_path.txt`),
- adds one autostart entry: `HKCU\Software\Microsoft\Windows\CurrentVersion\Run\CozyTunesHelper`.

Every release is built by GitHub Actions from the code in this repository. `SHA256SUMS.txt` lists the checksums, and the build provenance attestation proves which commit a file was built from:

```
gh attestation verify CozyTunesHelper.exe --repo Kohoutek1337/CozyTunes
```

**Blizzard's rules**: Blizzard has not approved third-party programs like this one. The helper reads screen pixels the addon draws itself and does not interact with the game, but use it at your own discretion.

## Install

1. Install the addon (CurseForge, or unzip `v.X.Y.Z-CozyTunes-with-Helper.zip` into `_forever_\Interface\AddOns`).
2. Put `CozyTunesHelper.exe` into `Interface\AddOns\CozyTunes\Helper\` (already there with the *with-Helper* ZIP).
3. Double-click it **once**. It copies itself to `%LOCALAPPDATA%\CozyTunes`, starts with Windows from now on and sleeps until WoW runs.
4. Play something in Spotify Desktop, start WoW (windowed or borderless fullscreen), `/reload`.

**Updates**: when the addon folder contains a newer helper (`Helper\version.txt`), the running helper hands over to it automatically the next time WoW starts.

**Uninstall**: `CozyTunesHelper.exe --uninstall`, then delete the addon.

## Troubleshooting

| Symptom | Check |
|---|---|
| "Waiting for the Helper" / "Helper not found" | Is `CozyTunesHelper.exe` running (Task Manager)? Run it once from the addon folder, then `/reload`. |
| "Spotify is not running" | Spotify **Desktop** must run (not the web player). |
| Buttons don't react | WoW must be the active window and run windowed or borderless. |
| No "Now playing" in chat | Turn it on (`/ctunes announce`) and send the output of `/ctunes debug`. |
| Anything else | `%LOCALAPPDATA%\CozyTunes\helper.log` |

## Development

```
tools/build.sh             build helper + both ZIPs into dist/ (needs mingw-w64, zip, python3)
tools/set_version.py X.Y.Z set the version everywhere (VERSION file is the source)
tools/placeholders.py      empty image slots (generated at build time)
tools/curseforge_upload.py CurseForge upload / --list-versions
```

Repository layout:

```
addon/CozyTunes/   addon source (Lua, TOC, bindings, static media)
helper/            helper source (C, Windows API, no dependencies)
tools/             build and release scripts
.github/workflows/ CI: build on every push, release on demand
CHANGELOG.md       English changelog, one "## X.Y.Z" section per version
DESCRIPTION.md     CurseForge project description
VERSION            the current version
```

## Releasing

1. Put the new version into `VERSION` and add a `## X.Y.Z` section at the top of `CHANGELOG.md`.
2. Commit and push to `main`. The **Build** workflow checks and builds it; the result is attached to the run as an artifact.
3. **Actions → Release → Run workflow**, choose *beta*, *alpha* or *release*.
   - Builds everything, creates the GitHub release `vX.Y.Z` with both ZIPs, the helper, checksums and provenance.
   - Uploads `v.X.Y.Z-CozyTunes.zip` (without the .exe) to CurseForge, if configured.

Pushing a tag `vX.Y.Z` does the same (release type from the `CF_RELEASE_TYPE` variable, default *beta*).

### CurseForge setup (once)

In the repository: **Settings → Secrets and variables → Actions**

| Kind | Name | Value |
|---|---|---|
| Secret | `CF_API_TOKEN` | token from https://authors.curseforge.com/account/api-tokens |
| Variable | `CF_PROJECT_ID` | the project id from the CurseForge project page |
| Variable (optional) | `CF_GAME_VERSIONS` | game version id(s), comma separated. Leave it out to use the newest WoW Forever version automatically (type 88568; 1.60.1 = id 17053) |
| Variable (optional) | `CF_RELEASE_TYPE` | `beta` (default), `alpha` or `release` for tag pushes |

**Actions → CurseForge game versions** lists all ids (after setting the token). Without `CF_API_TOKEN` the release still works, it just skips CurseForge.

## License

MIT, see [LICENSE](LICENSE).
