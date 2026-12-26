# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'logger'

require 'active_support/core_ext/enumerable'
require 'active_support/core_ext/object/blank'
require 'active_support/inflector/transliterate'

require 'scrappers/base'
require 'scrappers/feh_assets/repository'
require 'scrappers/feh_assets/skills'
require 'scrappers/feh_assets/units'

module Scrappers
  # Reads the game data from feh-assets-json (https://github.com/matxx/feh-assets-json, JSON dumps of the game assets)
  #
  # The rows have the same keys as the ones of the wiki tables they replace ("Units", "Skills", "UnitSkills"...).
  # What the assets do not have is added from the wiki (cf. `Fandom`), the rows being matched by TagID :
  # - the names used by the wiki (page names, WikiName, GroupName, skill icons)
  # - unit fields : gender, games (the assets merge some of them), release date, and the
  #   'brave' / 'fallen' / 'ghb' / 'tempest' / 'special' properties
  # The units & skills unknown to the wiki are ignored (not released yet, or without wiki page).
  class FehAssets < Base
    include Scrappers::FehAssets::Repository
    include Scrappers::FehAssets::Skills
    include Scrappers::FehAssets::Units

    # the assets
    attr_reader :persons_by_tag, :skills_by_tag, :refines, :seals, :resplendent_tags, :messages

    # the rows
    attr_reader(
      :all_units,
      :all_units_by_wikiname,
      :all_units_by_pagename,
      :all_unit_stats,
      :all_unit_skills,
      :all_unit_skills_by_unit_wikiname,
      :all_unit_skills_by_skill_name,
      :all_skills,
      :all_skills_by_wikiname,
      :all_sacred_seal_costs,
      :all_weapon_upgrades_by_wikiname,
      :all_duo_heroes,
      :all_harmonized_heroes,
      :all_emblem_heroes,
      :all_legendary_heroes,
      :all_legendary_heroes_by_pagename,
      :all_mythic_heroes_by_pagename,
      :all_chosen_heroes,
      :all_chosen_heroes_by_pagename,
    )

    attr_reader :logger, :errors, :fandom, :updates

    MOVE_TYPES = ['Infantry', 'Armored', 'Cavalry', 'Flying'].freeze
    WEAPON_TYPES = [
      'Red Sword', 'Blue Lance', 'Green Axe',
      'Red Bow', 'Blue Bow', 'Green Bow', 'Colorless Bow',
      'Red Dagger', 'Blue Dagger', 'Green Dagger', 'Colorless Dagger',
      'Red Tome', 'Blue Tome', 'Green Tome', 'Colorless Tome',
      'Colorless Staff',
      'Red Breath', 'Blue Breath', 'Green Breath', 'Colorless Breath',
      'Red Beast', 'Blue Beast', 'Green Beast', 'Colorless Beast',
    ].freeze

    # the line breaks after the lines which are complete sentences, at the start of a paragraph
    # (ex: "Grants Res+5.\nInflicts Atk-3."), except inside parentheses (ex: "(That turn only.\nDoes not stack.)")
    SENTENCE_LINE_BREAK = /\G((?:[^\n()]|\([^\n()]*\))+)(?<=\.|\.\)|\.")\n(?=[(A-Z])/
    # the line break after a sentence ending on a short line, where the next word would have fitted (ex: "max 2).")
    SHORT_LINE_BREAK = /^([^\n]{1,28})(?<=\.|\.\)|\.")\n(?=[(A-Z])/
    # the line break before the effect of a weapon (ex: "...after combat.\nEffect:【Dagger ７】")
    EFFECT_LINE_BREAK = /\n(?=Effect: ?【)/
    # the line breaks before & after a line framing a style in a description
    # (ex: "――――― Wind Sword Style ―――――", "―――――――――――――")
    STYLE_FRAME_LINE_BREAK = /\n(?=――)|(?<=――)\n/
    # the line break (& the indentation) before the item of a list, which follows the introduction or another item
    # (not a wrapped subtraction, ex: "(X = 16,\n- foe's max Special cooldown count value × 2")
    LIST_ITEM_LINE_BREAK = /(?<=[:.])\n *(?=- )/
    # the line break between the last item of a list and the note about the whole list
    # (ex: "- Foe initiates combat.\n(Once per combat)")
    LIST_NOTE_LINE_BREAK = /(<br>- .*\.)\n(?=\()/m
    # the game does not put spaces around the keywords (ex: "grants【Dodge】to unit"): a line wrapped there needs none
    KEYWORD_LINE_BREAK = /\n *(?=【)|(?<=】)\n */
    # a line wrapped inside a list of stats (ex: "Atk/Spd/Def/\nRes+5")
    SLASH_LINE_BREAK = %r{(?<=/)\n}

    ELEMENTS = [nil, 'Fire', 'Water', 'Wind', 'Earth', 'Light', 'Dark', 'Astra', 'Anima'].freeze
    MYTHIC_ELEMENTS = ['Light', 'Dark', 'Astra', 'Anima'].freeze

    # `legendary.kind` of a Person
    KIND_LEGENDARY_OR_MYTHIC = 1
    KIND_DUO = 2
    KIND_HARMONIZED = 3
    KIND_EMBLEM = 7
    KIND_CHOSEN = 10
    PROPERTY_BY_KIND = {
      2 => 'duo',
      3 => 'harmonized',
      4 => 'ascended',
      5 => 'rearmed',
      6 => 'attuned',
      7 => 'emblem',
      8 => 'aided',
      9 => 'entwined',
      10 => 'chosen',
      11 => 'vista',
    }.freeze
    # the only unit properties kept from the wiki
    # ('special': `random_pool` does not match the special summon pool,
    # 'ghb' & 'tempest': both are in HolyGrail, without distinction)
    PROPERTIES_FROM_WIKI = ['brave', 'fallen', 'ghb', 'tempest', 'special'].freeze

    # `category` of a Skill => `Scategory` of the wiki
    SKILL_CATEGORIES = {
      0 => 'weapon',
      1 => 'assist',
      2 => 'special',
      3 => 'passivea',
      4 => 'passiveb',
      5 => 'passivec',
      6 => 'passivex',
      7 => 'sacredseal',
      10 => 'captain',
    }.freeze

    # `refine_sort_id` of a refined weapon => `RefinePath` of the wiki
    # (the effect refines are 'skill1', except the second one of staves: 'skill2')
    REFINE_PATHS = {
      101 => 'atk',
      102 => 'spd',
      103 => 'def',
      104 => 'res',
    }.freeze
    # base skill, then its effect refines (skill1 before skill2), then its stat refines
    REFINE_PATHS_ORDER = [nil, 'skill1', 'skill2', *REFINE_PATHS.values].freeze

    # groups of bits of `wep_effective`, as named in `WeaponEffectiveness` on the wiki (largest first)
    WEAPON_EFFECTIVENESS = {
      0b111111111111111111111111 => 'all',
      0b000000000000000000000111 => 'melee',
      0b000000000111100000000000 => 'magic',
      0b000011110000000000000000 => 'dragon',
      0b111100000000000000000000 => 'beast',
      0b000000000000000001000000 => 'colorless bow',
    }.freeze

    # `ability_id` of the Specials granting "effective against all" (they have no `wep_effective`)
    ABILITY_EFFECTIVE_AGAINST_ALL = 383

    # Person skills: 5 rarities x 15 slots
    # slots 0-6: skills equipped when summoned, 7-12: skills to learn, 13-14: skills added later
    DEFAULT_SLOTS = (0..6)

    # fandom & updates must be scrapped before (cf. `scrap_everything`)
    def initialize(fandom:, updates:, level: Logger::ERROR)
      @fandom = fandom
      @updates = updates
      @logger = Logger.new($stdout)
      logger.level = level

      boot

      super
    end

    def reset!
      kept = ['@fandom', '@updates', '@logger']
      instance_variables.each { |name| remove_instance_variable(name) unless kept.include?(name.to_s) }
      boot

      nil
    end

    def scrap_everything
      log_and_launch(:load_assets)
      log_and_launch(:build_units)
      log_and_launch(:build_skills)
      log_and_launch(:build_special_heroes)

      nil
    end

    def load_assets
      logger.warn "-- loading feh-assets-json from #{path}"
      @persons_by_tag = load_list('Common/SRPG/Person').index_by { |x| x['id_tag'] }
      @skills_by_tag = load_list('Common/SRPG/Skill').index_by { |x| x['id_tag'] }
      @refines = load_list('Common/SRPG/WeaponRefine')
      @seals = load_list('Common/SRPG/SkillAccessory')
      @resplendent_tags = load_list('Common/SubscriptionCostume').to_set { |x| x['hero_id'] }
      @messages = load_list('USEN/Message/Data').to_h { |x| [x['key'], x['value']] }

      nil
    end

    def build_units
      @all_units = units_rows
      @all_units_by_wikiname = all_units.index_by { |x| x['WikiName'] }
      @all_units_by_pagename = all_units.index_by { |x| x['Page'] }

      @all_unit_stats = unit_stats_rows

      @all_unit_skills = unit_skills_rows
      @all_unit_skills_by_unit_wikiname = all_unit_skills.group_by { |x| x['WikiName'] }
      @all_unit_skills_by_skill_name = all_unit_skills.group_by { |x| x['skill'] }

      nil
    end

    def build_skills
      @all_skills = skills_rows
      @all_skills_by_wikiname = all_skills.index_by { |x| x['WikiName'] }
      @all_sacred_seal_costs = sacred_seal_costs_rows
      @all_weapon_upgrades_by_wikiname = weapon_upgrades_rows.index_by { |x| x['UpgradesInto'] }

      skills_with_same_wikiname = all_skills.group_by { |x| x['WikiName'] }.select { |_, v| v.size > 1 }
      errors[:skills_with_same_wikiname] = skills_with_same_wikiname.keys if skills_with_same_wikiname.any?

      nil
    end

    def build_special_heroes
      @all_duo_heroes = duo_heroes_rows
      @all_harmonized_heroes = harmonized_heroes_rows
      @all_emblem_heroes = emblem_heroes_rows
      @all_legendary_heroes = legendary_heroes_rows
      @all_legendary_heroes_by_pagename = all_legendary_heroes.index_by { |x| x['Page'] }
      @all_mythic_heroes_by_pagename = mythic_heroes_rows.index_by { |x| x['Page'] }
      @all_chosen_heroes = chosen_heroes_rows
      @all_chosen_heroes_by_pagename = all_chosen_heroes.index_by { |x| x['Page'] }

      nil
    end

    def inspect
      "<#{self.class}>"
    end

    private

    def boot
      @errors = Hash.new { |h, k| h[k] = [] }
    end

    def load_list(dir)
      files = Dir[File.join(path, 'files/assets', dir, '*.json')]
      raise "no file found in #{dir} (feh-assets-json: #{path})" if files.empty?

      files.flat_map { |file| JSON.parse(File.read(file)) }
    end

    def message(key)
      return if key.nil?

      messages[key]
    end

    def skill_desc_by_tag(tag)
      description(skills_by_tag[tag]&.dig('desc_id'))
    end

    # the wiki format of a description: paragraphs separated by "<br><br>", the line breaks are removed
    # except:
    # - after the name of a keyword, at the start of its definition: "【Canto (２)】<br>After an attack..."
    # - after the sentences alone on their line at the start of a paragraph: "Grants Res+5.<br>Inflicts Atk-3."
    # - after a sentence ending on a short line: "...(once per turn, max 2).<br>(For 1 turn.)"
    # - before the effect of a weapon: "...after combat.<br>Effect:【Dagger ７】"
    # - around the lines framing a style: "...【Style】:<br>――― Wind Sword Style ―――<br>Unit can...<br>――――――<br>..."
    # - before the items of a list, and the note after them: "...are met:<br>- Foe...<br>- Unit...<br>(Once..."
    def description(key)
      text = message(key)
      return if text.nil?

      text
        .delete_prefix('$a')
        .tr('’', "'")
        .gsub(/(?<=[a-z]-)\n(?=[a-z])/, '') # ex: "area-of-\neffect"
        .split(/\n{2,}/)
        .map do |paragraph|
          paragraph
            .sub(/\A(【[^】]*】)\n/, '\\1<br>')
            .gsub(SENTENCE_LINE_BREAK, '\\1<br>')
            .gsub(SHORT_LINE_BREAK, '\\1<br>')
            .gsub(EFFECT_LINE_BREAK, '<br>')
            .gsub(STYLE_FRAME_LINE_BREAK, '<br>')
            .gsub(LIST_ITEM_LINE_BREAK, '<br>')
            .sub(LIST_NOTE_LINE_BREAK, '\\1<br>')
            .gsub(KEYWORD_LINE_BREAK, '')
            .gsub(SLASH_LINE_BREAK, '')
            .gsub(/\n */, ' ') # the wrapped lines of an item can be indented
        end
        .join('<br><br>')
    end

    def names_from_mask(mask, names)
      names.each_with_index.filter_map { |name, index| name if mask.to_i.anybits?(1 << index) }
    end
  end
end
