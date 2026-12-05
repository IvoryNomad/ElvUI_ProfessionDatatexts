# How to tag and release ElvUI_ProfessionDatatexts

A step-by-step guide for making a release of this addon. It's written for someone still learning git and GitHub, so it explains each idea before using it.
The worked example is version **0.4.0**, the first release.

## 1. The ideas

**Commit.** A saved snapshot of every file in the repo. Each commit has a long ID (a "SHA", like `09c7ef3...`) and points to the commit before it. `main` is a *branch*: a name that moves forward to the newest commit every time something is added.

**Tag.** A name that is stuck to one commit forever, like `v0.4.0`. Unlike a branch, it never moves. That's why tags are used for versions: "v0.4.0" will always mean exactly this code, even after `main` moves on.
- We use **annotated tags**. They store who made the tag, when, and a message. Plain "lightweight" tags are just a name with nothing else attached.
- Tag names start with `v` and use semantic versioning: `vMAJOR.MINOR.PATCH`.
  - PATCH (0.4.**2**): bug fixes only.
  - MINOR (0.**5**.0): new features that don't break anything.
  - MAJOR (**1**.0.0): breaking changes, such as renamed datatexts or a changed API.

**Release.** A GitHub feature built *on top of* a tag. It adds a title, release notes and downloadable files ("assets"). For us, the asset is the zip that players install. GitHub also adds "Source code" downloads automatically. Players should ignore those, because their folder name has the version in it (`ElvUI_ProfessionDatatexts-0.4.0/`), and WoW won't load the addon from a folder with the wrong name.

**Release zip.** Named `ElvUI_ProfessionDatatexts_0.4.0.zip`. Inside it, the folder is just `ElvUI_ProfessionDatatexts/`, with no version, so players can unzip it straight into `Interface/AddOns/`.

## 2. Before every release (checklist)

1. All the changes for this version are merged into `main` through pull requests.
2. The version number is bumped in **both** places, in the same PR:
   - `ElvUI_ProfessionDatatexts.toc`: `## Version: 0.4.0`
   - `README.md`: the heading `(v0.4.0)`
3. You tested it in game: `/reload`, no Lua errors, and `/pdt` shows the new version.

## 3. Option A: all in the browser (easiest)

GitHub can create the tag for you while you create the release.

1. **Get the zip.** For this first release, Claude built it. Later, build it yourself with Option B, step 4.
2. Open https://github.com/IvoryNomad/ElvUI_ProfessionDatatexts and click **Releases** (right-hand side), then **Draft a new release**.
3. Click **Choose a tag**, type `v0.4.0` and click **Create new tag: v0.4.0 on publish**.
   Leave **Target** set to `main`. This means "stick the tag on the newest commit of main."
4. **Release title:** `ElvUI_ProfessionDatatexts 0.4.0`.
5. **Description:** what changed, written for players. For example:
   ```
   First public release.
   Download ElvUI_ProfessionDatatexts_0.4.0.zip below and unzip it into World of Warcraft/_forever_/Interface/AddOns/. Requires ElvUI.
   ```
   The **Generate release notes** button lists the merged PRs since the last release, which is handy later on.
6. Drag the zip into the **Attach binaries** box and wait for it to finish uploading.
7. Leave **Set as the latest release** ticked. Click **Publish release**.

Done. The tag now shows up under **Tags**, and the release shows up under **Releases** with your zip.

## 4. Option B: from the command line

This option gives you more control: you build the zip yourself from the exact tagged code. Run these commands in a terminal (Git Bash on Windows) inside your local copy of the repo.

**Step 1: get the latest `main`.**
```sh
git switch main          # go to the main branch
git pull                 # download the commits that were merged on GitHub
git log --oneline -3     # look at the newest commits and make sure the one you want is on top
```

**Step 2: create the tag.**
```sh
git tag -a v0.4.0 -m "ElvUI_ProfessionDatatexts 0.4.0"
```
- `-a` makes an annotated tag. `-m` is its message.
- With no commit named, git tags the commit you're on now (the newest one on `main`).
- Run `git show v0.4.0` to check it.

**Step 3: send the tag to GitHub.** A plain `git push` does **not** send tags, so you have to push it by name:
```sh
git push origin v0.4.0
```

**Step 4: build the zip from the tag.**
```sh
git archive --format=zip --prefix=ElvUI_ProfessionDatatexts/ -o ElvUI_ProfessionDatatexts_0.4.0.zip v0.4.0
```
- `git archive` packs the files exactly as they are in the tag. Anything you haven't committed is left out.
- `--prefix=ElvUI_ProfessionDatatexts/` puts everything inside the unversioned `ElvUI_ProfessionDatatexts/` folder.
- Files listed as `export-ignore` in `.gitattributes` (`AGENTS.md`, `docs/`, ...) are skipped, so players only get the addon.
- `.gitignore` already ignores `*.zip`, so the zip can't be committed by accident.
- To check what's inside: `unzip -l ElvUI_ProfessionDatatexts_0.4.0.zip`.

**Step 5: create the release.** Use the browser steps in Option A, but at step 3 pick the **existing** tag `v0.4.0` instead of creating one.
(If you install the GitHub CLI, `gh`, this one command does the same thing: `gh release create v0.4.0 ElvUI_ProfessionDatatexts_0.4.0.zip --title "ElvUI_ProfessionDatatexts 0.4.0" --notes "..."`.)

## 5. Fixing mistakes

- **Wrong tag, not pushed yet:** `git tag -d v0.4.0`, then tag again.
- **Wrong tag, already pushed, no one has downloaded it yet:** delete it in both places, then tag again:
  ```sh
  git tag -d v0.4.0
  git push origin --delete v0.4.0
  ```
  If a release used that tag, delete the release on GitHub too.
- **Players may already have it:** don't move the tag. Fix the problem in a PR and release the next patch version instead. A released version should always mean the same code.
- **Wrong zip attached:** edit the release on GitHub, delete the asset and upload the right one. The tag doesn't change.

## 6. Quick reference

| What | Command |
|---|---|
| List tags | `git tag` |
| Show a tag | `git show vX.Y.Z` |
| Create a tag | `git tag -a vX.Y.Z -m "ElvUI_ProfessionDatatexts X.Y.Z"` |
| Push a tag | `git push origin vX.Y.Z` |
| Build the zip | `git archive --format=zip --prefix=ElvUI_ProfessionDatatexts/ -o ElvUI_ProfessionDatatexts_X.Y.Z.zip vX.Y.Z` |
| Delete a tag (locally / on GitHub) | `git tag -d vX.Y.Z` / `git push origin --delete vX.Y.Z` |
