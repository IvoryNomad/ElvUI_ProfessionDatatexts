# ElvUI Profession Datatexts (v0.4.1)

ElvUI datatexts for your professions, plus a shared profession API used by ElvUI Profession Bars.

## Install
Unzip so the folder is `Interface/AddOns/ElvUI_ProfessionDatatexts/` (the folder name must match the .toc name).
At character select, open AddOns and make sure it is ticked and not marked out of date. Then log in.

## Check it loaded
- ElvUI > Plugins lists "ElvUI Profession Datatexts", and there is a "Profession Datatexts" page.
- Type `/pdt` for a status report. Type `/pdt debug` to toggle debug messages in chat.
- Install BugGrabber + BugSack to capture Lua errors.

## Datatexts (ElvUI > DataTexts > Panels, category "Professions")
| Datatext (internal name) | Shows |
|---|---|
| Professions (`Professions`) | Both primary professions |
| Professions: Primary 1 / Primary 2 (`Profession_primary1`, `Profession_primary2`) | One primary profession |
| Professions: Cooking / Fishing / First Aid / Archaeology (`Profession_cooking`, ...) | One secondary profession |
| Professions: Comprehension (`Profession_comprehension`) | Mages only (Forever): only registered for mages |

Tooltip lists every profession with level/max. Left click opens the profession (again closes it),
right click opens the profession book, Shift+left click on the summary opens your second profession.

## Settings
ElvUI > Profession Datatexts: text format, summary format/separator, icons, bonus, value color, hide unlearned, debug.

## For other plugins
See the comment block at the top of `Core.lua` (`_G.ElvUI_ProfessionDatatexts`, API_VERSION 1).

## License
MIT. See [LICENSE](LICENSE). This plugin needs ElvUI, which is a separate project under its own license; no ElvUI code is included here.
