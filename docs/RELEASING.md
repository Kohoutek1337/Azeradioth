# Releasing (maintainer notes)

Every build and every release first checks the addon's `## Interface` line against the WoW Forever
version that Blizzard's patch servers announce for the live game (`tools/game_versions.py --check`).
A missing live version stops the build; a missing test-realm (PTR) version only warns. Keep both in
the TOC while a patch is on the PTR, e.g. `## Interface: 16001, 16002`. Actions > *Game versions*
shows what's live and on test right now.

1. Put the new version into `VERSION` and add a `## X.Y.Z` section at the top of `CHANGELOG.md`.
2. Commit and push to `main`. **Build** tests the addon and the helper and packages everything (download it from the run).
3. **Actions > Release > Run workflow**, choose *beta*, *alpha* or *release*. It builds the helper, creates the GitHub release `vX.Y.Z` with both ZIPs, the helper, checksums and provenance, and uploads `v.X.Y.Z-Azeradioth.zip` (without the .exe) to CurseForge.

4. A version that is already on GitHub can be sent to CurseForge on its own: **Actions > CurseForge upload > Run workflow** (empty version = the newest).

## CurseForge setup (once)

**Settings > Secrets and variables > Actions**

| Kind | Name | Value |
|---|---|---|
| Secret | `CF_API_TOKEN` | token from https://authors.curseforge.com/account/api-tokens |
| Variable | `CF_PROJECT_ID` | `1874586` |
| Variable (optional) | `CF_GAME_VERSIONS` | game version ids; without it the newest WoW Forever version is used (type 88568; 1.60.1 = 17053) |
| Variable (optional) | `CF_RELEASE_TYPE` | `beta` (default), `alpha` or `release` for tag pushes |

**Actions > CurseForge game versions** lists all ids.
