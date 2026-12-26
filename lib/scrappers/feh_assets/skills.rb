# frozen_string_literal: true

module Scrappers
  class FehAssets < Base
    # rows of the tables about the skills: Skills, SacredSealCosts, WeaponUpgrades
    module Skills
      private

      # the skills known by the wiki, or learnt by a unit known by the wiki, and their refines
      def skills
        @skills ||= begin
          tags = persons.flat_map { |person| person['skills'].flatten.compact }.to_set
          tags += skills_by_tag.keys.select { |tag| fandom.all_skills_by_tag_id[tag] }
          refined = skills_by_tag.values.filter_map { |skill| skill['id_tag'] if tags.include?(skill['refine_base']) }
          tags += refined

          skills_by_tag
            .values_at(*tags)
            .compact
            .select { |skill| SKILL_CATEGORIES[skill['category']] }
            .sort_by { |skill| skill_sort_key(skill) }
        end
      end

      def skills_rows
        skills.map do |skill|
          tag = skill['id_tag']
          w = fandom.all_skills_by_tag_id[tag] || {}
          category = SKILL_CATEGORIES[skill['category']]
          name = message(skill['name_id'])

          {
            'GroupName' => w['GroupName'] || name&.sub(/ \d+\z/, ''),
            'Name' => name,
            'WikiName' => skill_wikiname(tag),
            'TagID' => tag,
            'Scategory' => category,
            'UseRange' => skill['range'].positive? ? skill['range'].to_s : nil,
            'Icon' => w['Icon'],
            # position of the icon on the sprite sheets of the game ("Skill_Passive<n>.png")
            'IconID' => skill['icon_id'],
            'RefinePath' => refine_path(skill),
            'Description' => skill_description(skill),
            'Required' => skill['prerequisites'].compact.map { |t| skill_wikiname(t) }.join(';').presence,
            # the effect refines are exclusive to the units of the base weapon
            'Exclusive' => skill['exclusive'] || effect_refine?(skill) ? '1' : '0',
            'SP' => skill['sp_cost'].to_s,
            'CanUseMove' => names_from_mask(skill['mov_equip'], MOVE_TYPES).join(', '),
            'CanUseWeapon' => names_from_mask(skill['wep_equip'], WEAPON_TYPES).join(', '),
            'Might' => category == 'weapon' ? skill['might'].to_s : nil,
            'Cooldown' => category == 'special' ? skill['cooldown_count'].to_s : nil,
            'WeaponEffectiveness' => skill_effectiveness(skill).join(',').presence,
            'Properties' => skill_properties(skill).join(',').presence,
          }
        end
      end

      def skill_sort_key(skill)
        [
          message(skill['name_id']).to_s.downcase,
          REFINE_PATHS_ORDER.index(refine_path(skill)) || REFINE_PATHS_ORDER.size,
          skill['id_tag'],
        ]
      end

      def refine_path(skill)
        return if skill['refine_base'].nil?

        # effect & stat refines, only used by enemies (ex: "SID_魔器・聖杖ラトナ_神_RES")
        stat = skill['id_tag'][/_[^_]_([A-Z]{3})\z/, 1]
        return "skill1#{stat.downcase}" if stat
        return REFINE_PATHS[skill['refine_sort_id']] unless effect_refine?(skill)

        staff = names_from_mask(skill['wep_equip'], WEAPON_TYPES) == ['Colorless Staff']
        staff && skill['refine_sort_id'] == 2 ? 'skill2' : 'skill1'
      end

      def effect_refine?(skill)
        skill['refine_base'] && !REFINE_PATHS.key?(skill['refine_sort_id'])
      end

      # WikiName of a skill
      # if the wiki does not know it yet: its name, plus its RefinePath for a refine (as on the wiki,
      # ex: "Sword SKILL1"), since a refine has the same name as its base weapon
      def skill_wikiname(tag)
        wikiname = fandom.all_skills_by_tag_id[tag]&.dig('WikiName')
        return wikiname if wikiname

        skill = skills_by_tag[tag]
        return tag if skill.nil?
        return "#{skill_wikiname(skill['refine_base'])} #{refine_path(skill).upcase}" if skill['refine_base']

        message(skill['name_id']) || tag
      end

      def skill_description(skill)
        desc = description(skill['desc_id'])
        effect = skills_by_tag[skill['refine_id']] if skill['refine_id']
        return desc if effect.nil?

        [desc, description(effect['desc_id'])].compact.join('<br><br>')
      end

      def skill_effectiveness(skill)
        return ['all'] if skill['ability_id'] == ABILITY_EFFECTIVE_AGAINST_ALL

        moves = names_from_mask(skill['mov_effective'], MOVE_TYPES).map(&:downcase)
        left = skill['wep_effective'].to_i
        weapons = WEAPON_EFFECTIVENESS.filter_map do |mask, name|
          next unless left.allbits?(mask)

          left &= ~mask
          name
        end
        weapons + moves
      end

      def skill_properties(skill)
        props = []
        props << 'enemy_only' if skill['enemy_only']
        props << 'arcane' if skill['arcane_weapon']
        props
      end

      def sacred_seal_costs_rows
        seals.filter_map do |seal|
          name = message(skills_by_tag[seal['id_tag']]&.dig('name_id'))
          { 'Skill' => name } if name
        end
      end

      # descriptions of the refined weapons: the description of the weapon, then of the refine effect
      def weapon_upgrades_rows
        refines.filter_map do |refine|
          base = skills_by_tag[refine['orig']]
          refined = skills_by_tag[refine['refined']]
          next if base.nil? || refined.nil?

          effect = skills_by_tag[refined['refine_id']] if refined['refine_id']
          added = description(effect&.dig('desc_id'))
          # refines without effect (stats only): the description of the refine is enough
          next if added.nil?

          {
            'Page' => skill_wikiname(base['id_tag']),
            'BaseWeapon' => skill_wikiname(base['id_tag']),
            'UpgradesInto' => skill_wikiname(refined['id_tag']),
            'BaseDesc' => description(refined['desc_id']),
            'AddedDesc' => added,
          }
        end
      end
    end
  end
end
