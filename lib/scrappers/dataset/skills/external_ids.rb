# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      # IDs of the skills on the other websites (game8)
      module ExternalIds
        # in "index" pages
        GAME8_MISSING_SKILL_NAMES = [
          # weapons
          'Atlas+',
          # assists
          # "Maiden's Solace",
          # A skills
          # 'Spd/Res Solo 1',
          # B skills
          # "Yune's Whispers",
          'Seal Atk/Res 1',
          'Seal Atk/Res 2',
          # C skills
          'Spd/Res Oath 1',
          'Spd/Res Oath 2',
          'Spd/Res Oath 3',

          # Røkkr Sieges exclusive Special
          # 'Umbra Blast',
          # 'Umbra Burst',
          # 'Umbra Calamity',
          # 'Umbra Eruption',
        ].freeze

        def fill_skills_with_game8_data
          relevant_skills.each do |skill|
            name = fandom_skill(skill)['Name']
            next if GAME8_MISSING_SKILL_NAMES.include?(name) # TODO: need update
            next if name.include?('Falchion')
            next if skill[:owner_details]&.all? { |desc| desc['WikiName'].include?('ENEMY') }

            id = skill[:base_id] || skill[:id]
            a_skill = game8_ratings.all_skills_by_id[id]
            next (errors[:game8_skill_not_found] << skill[:wikiname]) if a_skill.nil?

            skill[:game8_id] = a_skill[:game8_id]
            skill[:game8_name] = a_skill[:game8_name]
          end

          nil
        end

        def fill_seals_with_game8_data
          all_seals.each do |seal|
            a_seal = game8_ratings.all_seals_by_id[seal[:id]]
            # (some seals are missing on game8, ex: the "Squad Ace" ones)
            next if a_seal.nil?

            seal[:game8_id] = a_seal[:game8_id]
            seal[:game8_name] = a_seal[:game8_name]
          end

          nil
        end
      end
    end
  end
end
