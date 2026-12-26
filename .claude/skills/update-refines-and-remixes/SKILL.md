---
name: update-refines-and-remixes
description: Update db/updates.json (weapon refines, new character-specific weapons and remixed skills of each FEH version, with the units concerned) from the "What's in Store for the X.Y.0 Update" notifications, on the official site for the recent versions or on the Fandom wiki. Use when asked to add/check the refines or remixes of a version (e.g. "do 11.1"), or after a new version update.
---

# Refines & remixes of the version updates

Each version update ("What's in Store for the X.Y.0 Update") lists the weapons that got a refine, the new
character-specific weapons and the skills added to Legendary/Mythic/Emblem Heroes (remixes), with the Heroes
concerned. They are kept in `db/updates.json`, one entry per version, sorted by version:

```json
{
  "version": "10.10",
  "date": "2026-10-06",
  "refines": [
    { "unit": "Mist: Helpful Sister", "weapon": "Elena's Staff", "new": true },
    { "unit": "Ike: Of Radiance", "weapon": "Emblem Ragnell" }
  ],
  "remixes": [{ "unit": "Ike: Of Radiance", "skills": ["Great Aether E", "Patience"] }]
}
```

- `refines`: every character-specific weapon (PRF) of the update, one entry per weapon and unit: the refined
  weapons and the new character-specific weapons ("can now learn these new character-specific weapon skills").
  `"new": true` marks the new character-specific weapons: the weapon itself gets the date of the update in the export,
  not only its refines. The key is left out for the refined weapons, which already existed.
  The inheritable weapons of these lists (`SKIP` lines) are left out.
- `remixes`: the skills other than weapons added to the Legendary/Mythic/Emblem Heroes of the "New skills have been
  added for …" (or "are being added for …") sections: **all** the skills listed for each Hero, not only the brand new ones (flagged as new on the
  page), since the Hero did not have them before.
- `inheritables`: only in 2.0, `[{ "skill": "Recover+", "new": true }, { "skill": "Ridersbane+" }]`, without unit. The
  inheritable skills added by the update (`"new": true`: the evolutions like "Slaying Edge+" and the staff skills like
  "Recover+"), and the inheritable weapons that only got refines. The next versions do not list them.
- Exceptions: skills added to a unit that the extraction does not find (announced in an unusual format) are listed
  in `EXCEPTIONS` (in `extract.rb`), merged into the remixes of their version. Only add one confirmed by the user or by a source, never
  deduce it from the game data (e.g. the skill slots of a unit do not tell when a skill was added):
  - 5.8: Mirror Stance 3 for Fjorm: Princess of Ice (in the 5.8 notification, but in a completely different format
    from the remixes, not parsed; her remix in 5.2 only added Ice Mirror II and Atk/Def Unity)
- The keys of the empty lists are left out. Versions without refine nor remix are kept with only `version` and
  `date` (their date is still useful).

`version` is `major.minor` (`"10.6"`, never `"10.6.0"`), `date` the date of the notification (`YYYY-MM-DD`),
`unit` the full name of the Hero (`Name: Title`), the names are the English ones of the game.

## Workflow

1. Run `ruby .claude/skills/update-refines-and-remixes/extract.rb <version|prefix>...` (e.g. `11.1`,
   `10.11 11.0`, or `6.` for 6.0 to 6.12). Add `--dry-run` to print without writing. For each version, it reads the
   notification on the official site if it still has it (10.0 and later), else on the wiki, prints what it found,
   and replaces the entries of those versions (the other versions are kept).
2. Read the `WARNING` lines and fix the files by hand:
   - `unknown unit`/`unknown skill`: the name is not in the English messages of feh-assets-json (clone next to this
     repo, or `FEH_ASSETS_JSON_PATH`). Usually a typo on the page (fix the wiki page if possible), or a name the
     wiki writes differently everywhere: add it to `NAME_FIXES` (in `extract.rb`), e.g. "Dark Spikes Τ" (Greek
     capital tau, U+03A4, on the wiki) for "Dark Spikes T" (Latin T in the game).
   - `no "Hero who can learn" line`: no Hero found for the weapons of a section, check its format on the page.
   - Rerunning a version overwrites its hand fixes: redo them, or rerun only the versions that need it.
3. Check `git diff`: only the entries of the versions run should change.

## Sources

- **Official site**: `https://fire-emblem-heroes.com/en/topics/` is filled from
  `https://fire-emblem-heroes.com/en/include/topics_detail.html` (articles `<div id="detail-…" class="article">`
  with `<span class="date">M/D/YYYY</span>` and `<p class="heading">What's in Store for the X.Y.0 Update</p>`).
  It only keeps the recent notifications. The remixed Heroes are named in the intro line ("… have gained new
  skills", highlighted names), then each one has a banner image before its skills. Each skill name follows a small
  icon (`<img … width="20">`), preceded by `exclamation.png` for the brand new ones.
- **Wiki**: wikitext through the API (direct page fetches and `action=raw` are blocked by Cloudflare):
  `https://feheroes.fandom.com/api.php?action=query&prop=revisions&rvprop=content&rvslots=main&format=json&formatversion=2&titles=<title>`
  - title: `What's in Store for the X.Y.0 Update (Notification)`, some with "In" (both are queried)
  - date: `{{News|date=YYYY-MM-DDT…}}`
  - weapons: `{{NewsIcon|Icon Class Red Sword.png}}[[Weapon]]` then `Hero who can learn this skill: [[Name: Title]]`
    (or "Heroes …: A, B and C"; titles can contain "and": "Ninian: Honest and Tough")
  - 2.x formats: "This skill can be learned by: A" (2.2), the Heroes on the lines after "Heroes who can learn this
    skill:" (2.2 to 2.6), "Weapon (from Name: Title)" (2.1). 2.0 only lists the weapons (`* Weapon`): the owners
    of each character-specific weapon come from the Person files of feh-assets-json (Heroes released before the
    version, `version_num`).
  - remixes: `[[File:Hero banner …|link=Name: Title]]` before the skills of each Hero, skills as
    `{{NewsIcon|Atk Def Unity.png}}[[Atk Def Unity|Atk/Def Unity]]`, brand new ones as
    `[[File:News icon new skill.png|20px]]{{NewsIcon|Atrocity II.png}}[[Atrocity|Atrocity II]]` (5.5:
    `{{NewsIcon|Icon new.png}}`; 5.7 & 5.11 link the base skill unpiped, only the icon keeps the " II"/"+"/" E")
- Evolutions (`X → Y` lines) are not refines and are skipped.
