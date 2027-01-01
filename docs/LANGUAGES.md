# Other languages

The game is written in English. Roblox translates it: it has a list of our texts online (the localization table), makes
the translations by itself and swaps the texts on the screen of a player whose Roblox is set to another language.
It is free. We only keep the list complete.

## How a text gets translated

- Roblox looks up the **whole** text of a label, button or prompt. Capitals count: `JOB BOARD` and `Job Board` are two entries.
- A value inside is `{1}`, `{2}`: the entry `Drive to {1}.` covers every destination. A value that is itself in the list is
  translated too (`Bought the {1}!` with "City Van").
- Lines joined from several texts and the big titles (drawn letter by letter) are never in the list as a whole. The game
  translates their pieces itself: `src/client/UI/Language.luau`.
- Not translated on purpose: names of players, companies, employees, streets and buildings, the billboards, the game's name.
  Words inside pictures stay English too (the "DELIVERED" stamp).

## The list

`tools/language/texts.csv`, about 840 texts and 20,000 letters. Make it again after changing texts:

1. Only if a catalog in `Shared/Config` changed: run `tools/language/dump.luau` in Studio's command bar in a copy of the
   current code and save what it prints as `tools/language/config.json`.
2. `node tools/language/list.js`. One-word labels and texts from the place file stand in `WORDS` and `PHRASES` there.

## What the owner does on Roblox

Publish the version of the game with `Language.luau` first.

1. **Upload the list.** Open the live game in Studio. Window > Localization > Localization Tools. Under "Cloud Localization
   Table" press **Update**, choose `tools/language/texts.csv`, press **Confirm**.
2. **Check the source language.** create.roblox.com > Creations > Moving Empire > Audience > Localization > Languages. The source
   language must be English.
3. **Add languages.** On the same page add a few first. Roblox counts letters for each language against a quota that is
   shown at the top of that page: about 20,000 for each language we add.
4. **Switch on automatic translation** for each of them, both "Experience Information" (name and description on the store
   page) and "Experience Strings & Products" (the texts in the game).
5. **Settings tab:** switch **Use Translated Content** on. Leave **Capture text from experience UI while users play** off:
   our list is complete, and capturing would also collect half-translated lines.

If texts stay empty after a day: Roblox locks texts that were added by hand (ours are) against automatic updates.
Unlock them under Localization > Translate. This step is from Roblox's guide and not tried yet.

To look at it: set your own Roblox account to one of the languages and join the game. To correct a translation: Localization >
Translate > Strings, change it and save. Roblox leaves a corrected text alone while it is locked.

These are machine translations. Let somebody who speaks the language play the first job once. Words to look at first because
they have two meanings: Pickup (of a truck: how fast it speeds up), Crew, Yard, Permit, Dolly, Mover, Use, Let go.

## Testing without Roblox's list

In a copy of the place, put a `LocalizationTable` in `LocalizationService` with a source language other than English and the made-up
words under `en-us`. Studio then shows them, and `Language.luau` reads that table as well. Make the words a third longer than the
English ones: what does not fit shows up at once.
