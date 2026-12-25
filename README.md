# FEH Scrapper

Extract data from the game, Fandom and Game8 and export it as JSON files.

## Sources

- `Scrappers::FehAssets`: the units & skills, from [feh-assets-json](https://github.com/matxx/feh-assets-json).
  It is read from `FEH_ASSETS_JSON_PATH` if set, else from the clone next to this repo if any, else it is cloned from
  GitHub in `data/`.
- `Scrappers::Updates`: the dates of the refines & remixes, from `db/updates.json`.
- `Scrappers::Fandom`: what the assets do not have
  - names of the pages (`fandom_id`) & images
  - units: gender, games (the assets merge some of them, ex: Three Houses & Three Hopes), release date, and the
    `brave`, `fallen`, `ghb`, `tempest` & `special` properties
  - availabilities: summoning pools, banners, distributions, divine codes
  - dates of the version updates
- `Scrappers::Game8`: ratings
- `Scrappers::Pages`: IDs of the official guide & FEH pass, last versions

## TODO

### Features

1. export BVIDs (https://feheroes.fandom.com/wiki/Special:CargoTables/HeroBVIDs)

1. automatic updates every night (https://jasonet.co/posts/scheduled-actions/)
1. unit tests
1. get all images from sprites

1. reverse engineer FEH exchanges ? (<https://www.reddit.com/r/FireEmblemHeroes/comments/6oqm74/network_decoding_of_feheroes_data/>)

1. unit IDs: when the TagID of a unit differs between the wiki & the game, the export keeps the wiki one
   (listed in the errors as `units_with_different_tag_id_on_wiki`), to switch to the game one later
   - Sharena: Borrowed Divinity: `PID_シャロン22025味方` (wiki) vs `PID_シャロン2味方` (game)

### QoL

### Fixes

1. refactor rarities with BigDecimal ? (comparison to 4.5 (float) can be incorrect)

## Log levels

- `Logger::UNKNOWN` : not used
- `Logger::FATAL` : not used
- `Logger::ERROR` : logging which method is currently being run
- `Logger::WARN` : logging details about data being fetched from websites
- `Logger::INFO` : general information
- `Logger::DEBUG` : technical details
