# frozen_string_literal: true

module Scrappers
  class FehAssets < Base
    # rows of the tables about the units: Units, UnitStats, UnitSkills & the special heroes
    module Units
      # lower tiers of remixed skills that the unit had since its release (cf. `remix_lower_tiers`),
      # from the addition dates of the wiki : { unit => [skill names] }
      REMIX_LOWER_TIERS_EXCEPTIONS = {
        'Ashera: Order Goddess' => ['Lull Spd/Res 1', 'Lull Spd/Res 2', 'Lull Spd/Res 3'],
        'Askr: God of Openness' => ['Atk/Def Bulwark 1', 'Atk/Def Bulwark 2', 'Atk/Def Bulwark 3'],
        'Eirika: Graceful Resolve' => ['Atk/Spd Solo 1', 'Atk/Spd Solo 2', 'Atk/Spd Solo 3'],
        'Embla: God of Closure' => ['Beast Agility 1', 'Beast Agility 2', 'Beast Agility 3'],
        'Fae: Childlike Dragon' => ["Dragon's Ire 1", "Dragon's Ire 2", "Dragon's Ire 3"],
        'Fjorm: Princess of Ice' => ['Atk/Def Bond 1', 'Atk/Def Bond 2', 'Atk/Def Bond 3'],
        'Hel: Death Sovereign' => ['Distant Counter'],
        'Lilina: Firelight Leader' => ['Sabotage Res 1', 'Sabotage Res 2', 'Sabotage Res 3'],
        'Lucina: Glorious Archer' => ['Death Blow 1', 'Swift Sparrow 1', 'Swift Sparrow 2'],
        'Marth: Hero-King' => ['Draconic Aura', 'Dragon Gaze'],
        'Medeus: Earth-Dragon King' => ['Canto Control 1', 'Canto Control 2', 'Canto Control 3'],
        "Nótt: Moon's Elegance" => ['Distant Counter'],
        'Plumeria: Lewd Dream' => ['Atk/Res Rein 1', 'Atk/Res Rein 2', 'Atk/Res Rein 3'],
        'Reginn: Bearing Hope' => ['Panic Smoke 1', 'Panic Smoke 2', 'Panic Smoke 3'],
        'Seiðr: Goddess of Hope' => ['Chill Res 1'],
        'Seliph: Scion of Light' => ['Distant Counter'],
        'Shez: Sharpest Blades' => ['Seal Spd 1'],
        'Veronica: Princess Rising' => ['S/R Far Trace 1', 'S/R Far Trace 2', 'S/R Far Trace 3'],
        'Yune: Chaos Goddess' => ['Atk/Res Bond 1', 'Atk/Res Bond 2', 'Atk/Res Bond 3'],
        'Yuri: Underground Lord' => ['Sorcery Blade 1', 'Sorcery Blade 2', 'Sorcery Blade 3'],
      }.freeze

      private

      # the TagID can differ between the wiki & the game (ex: "PID_シャロン22025味方" vs "PID_シャロン2味方"),
      # the IntID is then used
      def fandom_unit(tag, int_id)
        unit = fandom.all_units_by_tag_id[tag]
        return unit if unit

        unit = fandom.all_units_by_int_id[int_id.to_s]
        return if unit.nil?

        list = errors[:units_with_different_tag_id_on_wiki]
        list << [tag, unit['TagID']] unless list.include?([tag, unit['TagID']])
        unit
      end

      def wiki_unit_of(person)
        fandom_unit(person['id_tag'], person['id_num'])
      end

      # the units known by the wiki (not released yet / enemies are ignored)
      def persons
        @persons ||=
          persons_by_tag
          .values
          .select { |person| wiki_unit_of(person) }
          .sort_by { |person| person_sort_key(person) }
      end

      # sorted by transliterated full name ("Líf" with the "L")
      def person_sort_key(person)
        page = wiki_unit_of(person)['Page']
        [ActiveSupport::Inflector.transliterate(page), page, person['id_tag']]
      end

      def units_rows
        persons.map do |person|
          tag = person['id_tag']
          w = wiki_unit_of(person)

          {
            'Page' => w['Page'],
            'Name' => message("M#{tag}"),
            'Title' => message("M#{tag.sub('PID_', 'PID_HONOR_')}"),
            'WikiName' => w['WikiName'],
            'Origin' => w['Origin'],
            'GameSort' => person['series'].to_s,
            'CharSort' => person['sort_value'].to_s,
            # the TagID of the wiki is kept when it differs from the game one (cf. README: TODO)
            'TagID' => w['TagID'],
            'IntID' => person['id_num'].to_s,
            'Gender' => w['Gender'],
            'WeaponType' => WEAPON_TYPES[person['weapon_type']],
            'MoveType' => MOVE_TYPES[person['move_type']],
            'ReleaseDate' => w['ReleaseDate'],
            'Book' => unit_book(person),
            'MaxDragonflowers' => person['dragonflowers']['max_count'],
            'Properties' => unit_properties(person, w).join(','),
          }
        end
      end

      # `version_num` : major x 100 + minor (ex: 1100 for 11.0), a book starts with each major version
      # (except Book I, from 1.0 to 1.9)
      def unit_book(person)
        [person['version_num'] / 100, 1].max
      end

      def unit_properties(person, wiki_unit)
        props = (wiki_unit['Properties'] || '').split(',') & PROPERTIES_FROM_WIKI

        extra = person['legendary']
        kind = extra&.dig('kind')
        if kind == KIND_LEGENDARY_OR_MYTHIC
          props << (MYTHIC_ELEMENTS.include?(ELEMENTS[extra['element']]) ? 'mythic' : 'legendary')
        elsif PROPERTY_BY_KIND[kind]
          props << PROPERTY_BY_KIND[kind]
        end
        props << 'refresher' if person['refresher']
        props << 'story' if person['permanent_hero']
        props << 'resplendent' if resplendent_tags.include?(person['id_tag'])

        props
      end

      # stats at level 1 & 5 stars (+1 to all the stats of 3 stars), growth rates of 3 stars
      def unit_stats_rows
        persons.map do |person|
          w = wiki_unit_of(person)
          base = person['base_stats']
          growth = person['growth_rates']

          {
            'Page' => w['Page'],
            'WikiName' => w['WikiName'],
            'Lv1HP5' => (base['hp'] + 1).to_s,
            'Lv1Atk5' => (base['atk'] + 1).to_s,
            'Lv1Spd5' => (base['spd'] + 1).to_s,
            'Lv1Def5' => (base['def'] + 1).to_s,
            'Lv1Res5' => (base['res'] + 1).to_s,
            'HPGR3' => growth['hp'].to_s,
            'AtkGR3' => growth['atk'].to_s,
            'SpdGR3' => growth['spd'].to_s,
            'DefGR3' => growth['def'].to_s,
            'ResGR3' => growth['res'].to_s,
            # base vector ID: it selects the growth vectors, so the levels where the stats increase
            'BVID' => person['base_vector_id'],
          }
        end
      end

      def unit_skills_rows
        persons.flat_map do |person|
          w = wiki_unit_of(person)

          person_skills(person).each_with_index.map do |(tag, ranks), index|
            skill_wikiname = skill_wikiname(tag)
            skill = skills_by_tag[tag]
            {
              'Page' => w['Page'],
              'WikiName' => w['WikiName'],
              'skill' => skill_wikiname,
              'skillPos' => (index + 1).to_s,
              'defaultRarity' => ranks[:default]&.to_s,
              'unlockRarity' => ranks[:unlock].to_s,
              'additionDate' => unit_skill_addition_date(person, skill) || w['ReleaseDate'],
            }
          end
        end
      end

      # date of the remix (cf. `Updates`) that added the skill to the unit, if any
      # (not for the weapons: the new ones get the date of their update in `Dataset::Skills::ReleaseDates`)
      def unit_skill_addition_date(person, skill)
        return if skill.nil? || SKILL_CATEGORIES[skill['category']] == 'weapon'

        updates.remix_date(unit_full_name(person), message(skill['name_id'])) ||
          remix_lower_tiers[[person['id_tag'], skill['id_tag']]]
      end

      # { [person tag, skill tag] => date } for the lower tiers of the remixed skills of the units (their
      # prerequisites the unit has): they are assumed to come with the (first) remix, except the exclusive skills,
      # which the unit had since its release (ex: "Mila's Turnwheel"), and the REMIX_LOWER_TIERS_EXCEPTIONS
      def remix_lower_tiers
        @remix_lower_tiers ||=
          remixed_skills.sort_by { |date, _, _| date }.each_with_object({}) do |(date, person, tag), res|
            tags = person['skills'].flatten.compact.to_set
            exceptions = REMIX_LOWER_TIERS_EXCEPTIONS.fetch(unit_full_name(person), [])
            lower_tiers(tag, tags).each do |lower|
              next if exceptions.include?(message(skills_by_tag[lower]['name_id']))

              res[[person['id_tag'], lower]] ||= date
            end
          end
      end

      # [[date, person, skill tag]] of the skills listed in the remixes (cf. `Updates`)
      def remixed_skills
        persons.flat_map do |person|
          person['skills'].flatten.compact.uniq.filter_map do |tag|
            date = updates.remix_date(unit_full_name(person), message(skills_by_tag[tag]&.dig('name_id')))
            [date, person, tag] if date
          end
        end
      end

      # prerequisites of a skill (recursively) among the given tags
      def lower_tiers(tag, tags)
        prerequisites =
          (skills_by_tag[tag]&.dig('prerequisites') || [])
          .compact
          .select { |t| tags.include?(t) && !skills_by_tag[t]&.dig('exclusive') }
        prerequisites + prerequisites.flat_map { |t| lower_tiers(t, tags) }
      end

      def unit_full_name(person)
        tag = person['id_tag']
        "#{message("M#{tag}")}: #{message("M#{tag.sub('PID_', 'PID_HONOR_')}")}"
      end

      # { skill_tag => { default: lowest rarity where it is equipped, unlock: lowest rarity where it is available } }
      # (in the order of the slots, then of the rarities)
      def person_skills(person)
        res = {}
        15.times do |slot|
          person['skills'].each_with_index do |tags, index|
            tag = tags[slot]
            next if tag.nil?

            rarity = index + 1
            res[tag] ||= { default: nil, unlock: rarity }
            res[tag][:unlock] = [res[tag][:unlock], rarity].min
            res[tag][:default] = [res[tag][:default], rarity].compact.min if DEFAULT_SLOTS.include?(slot)
          end
        end
        res
      end

      def persons_of_kind(kind)
        persons.select { |person| person['legendary']&.dig('kind') == kind }
      end

      def duo_heroes_rows
        persons_of_kind(KIND_DUO).map do |person|
          extra = person['legendary']
          {
            'Page' => wiki_unit_of(person)['Page'],
            'DuoSkill' => skill_desc_by_tag(extra['duo_skill_id']),
            'Duel' => extra['bst'].to_s,
          }
        end
      end

      def harmonized_heroes_rows
        persons_of_kind(KIND_HARMONIZED).map do |person|
          {
            'Page' => wiki_unit_of(person)['Page'],
            'HarmonizedSkill' => skill_desc_by_tag(person['legendary']['duo_skill_id']),
          }
        end
      end

      def emblem_heroes_rows
        persons_of_kind(KIND_EMBLEM).map do |person|
          {
            'Page' => wiki_unit_of(person)['Page'],
            'Effect' => skill_desc_by_tag(person['legendary']['duo_skill_id']),
          }
        end
      end

      def legendary_heroes_rows
        persons_of_kind(KIND_LEGENDARY_OR_MYTHIC).filter_map do |person|
          extra = person['legendary']
          element = ELEMENTS[extra['element']]
          next if MYTHIC_ELEMENTS.include?(element)

          {
            'Page' => wiki_unit_of(person)['Page'],
            'LegendaryEffect' => element,
            'Duel' => extra['bst'].to_s,
          }
        end
      end

      def mythic_heroes_rows
        persons_of_kind(KIND_LEGENDARY_OR_MYTHIC).filter_map do |person|
          element = ELEMENTS[person['legendary']['element']]
          next unless MYTHIC_ELEMENTS.include?(element)

          extra = person['legendary']
          # the wiki lists the extra effects (2nd: ae_extra, 3rd: ae_reinforcement),
          # only their presence matters here (it selects the mythic icon)
          {
            'Page' => wiki_unit_of(person)['Page'],
            'MythicEffect' => element,
            'MythicEffect2' => extra['ae_extra'] ? element : 'None',
            'MythicEffect3' => extra['ae_reinforcement'] ? element : 'None',
          }
        end
      end

      def chosen_heroes_rows
        persons_of_kind(KIND_CHOSEN).map do |person|
          extra = person['legendary']
          {
            'Page' => wiki_unit_of(person)['Page'],
            'ChosenEffect' => ELEMENTS[extra['element']],
            'Clash' => extra['bst'].to_s,
          }
        end
      end
    end
  end
end
