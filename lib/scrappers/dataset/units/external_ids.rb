# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      # IDs of the units on the other websites (official guide & FEH pass pages, game8)
      module ExternalIds
        # fandom => guide
        GUIDE_TITLE_SUBSTITUTIONS = {
          'Defrosted Ilian' => 'Defrosted Illian',
        }.freeze

        def fill_units_with_guide_ids
          all_units.each do |unit|
            next if unit[:properties].include?('enemy')

            f_unit = fandom_unit(unit)
            name  = sanitize_fandom_name_for_guide(f_unit['Name'])
            title = sanitize_fandom_name_for_guide(f_unit['Title'])
            title = GUIDE_TITLE_SUBSTITUTIONS[title] || title
            p_unit = pages.all_guides_by_names[[name, title]]
            if p_unit.nil?
              next (errors[:guide_unit_not_found] << [unit[:wikiname], f_unit['Name'], f_unit['Title'], name, title])
            end

            unit[:guide_id] = p_unit[:id]
          end

          nil
        end

        def fill_units_with_respl_ids
          all_units.each do |unit|
            next if unit[:properties].include?('enemy')
            next unless unit[:properties].include?('resplendent')

            f_unit = fandom_unit(unit)
            p_unit = pages.all_respls_by_names[[f_unit['Name'], f_unit['Title']]]
            next (errors[:respl_unit_not_found] << [unit[:wikiname], f_unit['Name'], f_unit['Title']]) if p_unit.nil?

            unit[:fehpass_id] = p_unit[:id]
          end

          nil
        end

        def fill_units_with_game8_data
          all_units.each do |unit|
            next if unit[:properties].include?('enemy')

            a_unit = game8_ratings.all_units_by_id[unit[:id]]
            next (errors[:game8_unit_not_found] << unit[:wikiname]) if a_unit.nil?

            unit[:game8_id] = a_unit[:game8_id]
            unit[:game8_name] = a_unit[:game8_name]
          end

          nil
        end

        private

        def sanitize_fandom_name_for_guide(str)
          str
            .gsub("'", '’')
            .gsub(/"([^"]+)"/, '“\1”')
        end
      end
    end
  end
end
