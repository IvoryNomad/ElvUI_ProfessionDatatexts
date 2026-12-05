# AGENTS.md

Guidance for AI coding agents (and humans) working on **ElvUI_ProfessionDatatexts**.
Read this before changing code. If something here conflicts with what the maintainer says in an issue or PR, follow the maintainer.

## What this is
An ElvUI plugin that adds datatexts for the player's professions, and the **data provider** for the companion plugin [ElvUI_ProfessionBars](https://github.com/IvoryNomad/ElvUI_ProfessionBars).

## Target client
- **WoW Forever** (Blizzard's "World of Warcraft: Forever"): classic-era content on a modern client.
- Use the **retail-style API** (e.g. `GetProfessions`, `GetProfessionInfo`, `C_TradeSkillUI`, `C_SkillInfo`). ElvUI flags this client as `E.Forever`, and `E.Modern` is true on it.
- TOC `## Interface:` lists `16001` (Forever) first. `11509` and `120107` are listed too so the addon isn't marked out of date elsewhere, but Forever is the only tested client.
- Guard any API that may be missing (`local X = _G.X`, then check for nil) and fall back gracefully. Never assume a retail-only feature (specializations, crafting orders) exists.

## Licensing and ElvUI code
- This repo is MIT licensed (see `LICENSE`).
- ElvUI is a separate project with its own restrictive license, including limits on AI tools using its source. **Do not copy, paste or closely paraphrase ElvUI source code into this repo**, and don't feed ElvUI's repository content to AI tools. Use ElvUI only through its public plugin API at runtime (`E`, `L`, `V`, `P`, `G`, `E:NewModule`, `E.Libs.EP`, `E.Libs.ACH`, `E:GetModule('DataTexts')`, ...).

## Conventions
- Lua 5.1 (WoW). Tabs for indentation, single-quoted strings, upvalue locals for globals at the top of each file.
- Plugins must register with `E.Libs.EP:RegisterPlugin` or they won't show under ElvUI > Plugins.
- Profile settings live in `P.<key>` (copied to `E.db.<key>`); account-wide settings in `G.<key>` (`E.global.<key>`).
- **Debug mode is required and must stay toggleable.** Each plugin has `<Module>:IsDebug()` and `<Module>:Debug(fmt, ...)`, which only prints when `E.global.<key>.debug` is on. The slash command with no argument prints a status report (version, client, data source); `debug` toggles debug output. The same toggle is in the options panel. Add `Debug` calls when adding behaviour that could fail silently.
- The maintainer is learning addon development: keep code readable, comment *why* rather than *what*, and explain changes in plain language in PR descriptions.
- Keep `README.md` in sync with user-visible changes (commands, options, datatext names).

## Versioning and releases
- Semantic versioning. The version lives in the TOC (`## Version:`) and the README heading; bump both together.
- Tag releases `vX.Y.Z` on `main`.
- Release zips are named `<AddonName>_<semver>.zip` (e.g. `ElvUI_ProfessionDatatexts_1.2.3.zip`). Inside the zip, the folder is **unversioned** (`ElvUI_ProfessionDatatexts/`) so it unzips straight into `Interface/AddOns/`. The folder name must match the `.toc` file name.
- Build a zip with: `git archive --format=zip --prefix=ElvUI_ProfessionDatatexts/ -o ElvUI_ProfessionDatatexts_X.Y.Z.zip vX.Y.Z` (files marked `export-ignore` in `.gitattributes` are left out).
- Attach the zip to a GitHub Release for the tag. Zips are never committed.
- Step-by-step guide: [docs/RELEASING.md](docs/RELEASING.md).

## Workflow
- The repo root is the addon folder: it can be cloned directly into `Interface/AddOns/ElvUI_ProfessionDatatexts`.
- Changes go through pull requests against `main`; don't push to `main` directly.
- There is no automated test suite. Verify in game: `/reload`, check for Lua errors (BugSack/BugGrabber or `/console scriptErrors 1`), and use the slash command's status report and debug output.

## Files
- `ElvUI_ProfessionDatatexts.toc`: load order and metadata.
- `Core.lua`: profession scanning and cache, the public API, and the slash command `/pdt`.
- `Datatexts.lua`: registers the ElvUI datatexts (category "Professions").
- `Options.lua`: the ElvUI options page.

## Public API (a contract with other plugins)
- Exposed as `_G.ElvUI_ProfessionDatatexts` (also `E:GetModule('ProfessionDatatexts', true)`), documented in the comment block at the top of `Core.lua`. `API_VERSION` is currently 1.
- **ElvUI_ProfessionBars consumes this API and these datatexts.** Treat them as stable:
  - Datatext names `Professions` and `Profession_<key>` (keys in `PDT.KEYS`) are saved in users' profiles; renaming one breaks their layouts.
  - Adding fields, keys or functions is fine. Removing or changing the meaning of existing ones requires bumping `API_VERSION`, a major/minor version bump, and a matching change in ElvUI_ProfessionBars.
  - Callbacks registered with `RegisterCallback(owner, func)` are called as `func(owner, professions)` after every update.
- Update the API comment block in `Core.lua` whenever the API changes.

## Debug
- `/pdt` prints a status report; `/pdt debug` toggles debug output (`E.global.professionDatatexts.debug`).
