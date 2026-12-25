# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module UnitSkills
        SLOT_WEAPON = 'weapon'
        SLOT_ASSIST = 'assist'
        SLOT_SPECIAL = 'special'
        SLOT_A = 'a'
        SLOT_B = 'b'
        SLOT_C = 'c'
        SLOT_S = 's'
        SLOT_X = 'x'

        SLOTS_FOR_SCORE = [
          SLOT_WEAPON,
          SLOT_ASSIST,
          SLOT_SPECIAL,
          SLOT_A,
          SLOT_B,
          SLOT_C,
          SLOT_S,
        ].freeze

        SKILL_BY_SLOT_BY_WIKI_SLOT = {
          'weapon' => SLOT_WEAPON,
          'assist' => SLOT_ASSIST,
          'special' => SLOT_SPECIAL,
          'passivea' => SLOT_A,
          'passiveb' => SLOT_B,
          'passivec' => SLOT_C,
          'sacredseal' => SLOT_S,
          'passivex' => SLOT_X,
        }.freeze

        # exceptions are dealt with later
        MAX_INHERITABLE_SP_COST = {
          SLOT_WEAPON => 350, # refined arcane weapons
          SLOT_ASSIST => 400,
          SLOT_SPECIAL => 500,
          SLOT_A => 300,
          SLOT_B => 400,
          SLOT_C => 300,
          SLOT_S => 300,
        }.freeze

        def fill_units_with_skills
          all_units.each do |unit|
            unit[:all_unit_skills] = feh_assets.all_unit_skills_by_unit_wikiname[unit[:wikiname]].dup
            if unit[:all_unit_skills].nil?
              errors[:units_without_skills] << unit[:wikiname] unless asset_unit(unit)['Properties']&.include?('enemy')
              next
            end

            unit[:all_unit_skills].reject! do |unit_skill|
              skill = skills.get_skill_from_wikiname(unit_skill['skill'])
              next false if skill

              errors[:missing_skill] << unit_skill
              true
            end

            unit[:all_unit_skills].sort_by! { |unit_skill| unit_skill['skillPos'].to_i }

            unit[:skills_by_slot] = unit[:all_unit_skills].group_by do |unit_skill|
              skill = skills.get_skill_from_wikiname(unit_skill['skill'])
              wiki_slot = skill[:category]
              SKILL_BY_SLOT_BY_WIKI_SLOT[wiki_slot] || wiki_slot
            end
            unit[:original_skills_max_sp_by_slot] = unit[:skills_by_slot].transform_values do |unit_skills|
              unit_skills.map do |unit_skill|
                skill = skills.get_skill_from_wikiname(unit_skill['skill'])
                skills.asset_skill(skill)['SP'].to_i
              end.max
            end

            errors[:units_without_weapon] << unit[:wikiname] if unit[:original_skills_max_sp_by_slot][SLOT_WEAPON].nil?

            unit[:skills_max_sp_by_slot] = {}
            SLOTS_FOR_SCORE.each do |slot|
              # original unit skill
              # (deals with PRF weapons & Chrom PRF assists skills which are the only "500 SP" assist skills)
              original_skill_max_sp = unit[:original_skills_max_sp_by_slot][slot] || 0

              unit[:skills_max_sp_by_slot][slot] = [original_skill_max_sp, MAX_INHERITABLE_SP_COST[slot]].max
            end

            unit[:skills_max_sp] = unit[:skills_max_sp_by_slot].values.sum
          end

          nil
        end
      end
    end
  end
end
