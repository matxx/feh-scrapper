# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module Availabilities
        # must be launched after `fill_skills_with_base_id` & `Units#fill_units_with_availabilities`
        def fill_skills_with_availabilities
          all_skills.each do |skill|
            f_skill = asset_skill(skill)
            skill[:owner_details]   = feh_assets.all_unit_skills_by_skill_name[skill[:wikiname]]
            skill[:owner_details] ||=
              feh_assets.all_unit_skills_by_skill_name[fandom.skill_pagename_to_wikiname(f_skill['Name'])]
            # refines of weapons with a suffix in their WikiName
            # ex: "Laevatein weapon SKILL1" => "Laevatein weapon", "Missiletainn sword SKILL1" => "Missiletainn sword"
            if skill[:owner_details].nil? && skill[:base_id]
              base_wikiname = all_skills_by_tag_id[skill[:base_id]]&.dig(:wikiname)
              skill[:owner_details] = feh_assets.all_unit_skills_by_skill_name[base_wikiname] if base_wikiname
            end
            skill[:is_in] = hash_for_is_in
            skill[:owner_lowest_rarity_when_obtained] = hash_for_lowest_rarity
            skill[:owner_lowest_rarity_for_inheritance] = hash_for_lowest_rarity
            skill[:divine_codes] = Hash.new { |h, k| h[k] = [] }
          end

          all_skills_by_wikiname.each_value do |skill|
            next if skill[:owner_details].nil?

            missings = skill[:owner_details].select { |x| units.all_units_by_wikiname[x['WikiName']].nil? }
            next (errors[:missing_owner_wikinames] << missings.map { |x| x['WikiName'] }) if missings.any?

            normal_divine_codes  = []
            limited_divine_codes = []

            skill[:owner_details].each do |owner_detail|
              unit = units.all_units_by_wikiname[owner_detail['WikiName']]

              normal_divine_codes  += unit[:divine_codes][:normal]  if unit[:is_in][:normal_divine_codes]
              limited_divine_codes += unit[:divine_codes][:limited] if unit[:is_in][:limited_divine_codes]

              keys_for_is_in.each do |key|
                next unless unit[:is_in][key]

                skill[:is_in][key] = true

                lowest_rarity = owner_detail['unlockRarity'].to_i
                if skill[:owner_lowest_rarity_for_inheritance][key].nil? ||
                   lowest_rarity < skill[:owner_lowest_rarity_for_inheritance][key]
                  skill[:owner_lowest_rarity_for_inheritance][key] = lowest_rarity
                end

                lowest_rarity = unit[:lowest_rarity][key]
                next (errors[:missing_lowest_rarity] << [unit[:wikiname], key]) if lowest_rarity.nil?

                if skill[:owner_lowest_rarity_when_obtained][key].nil? ||
                   lowest_rarity < skill[:owner_lowest_rarity_when_obtained][key]
                  skill[:owner_lowest_rarity_when_obtained][key] = lowest_rarity
                end
              end
            end

            if normal_divine_codes.any?
              skill[:divine_codes][:normal] =
                normal_divine_codes
                .sort_by { |desc| [desc[:number], desc[:title], desc[:cost]] }
            end
            next unless limited_divine_codes.any?

            skill[:divine_codes][:limited] =
              limited_divine_codes
              .sort_by { |desc| [desc[:year], desc[:month], desc[:rarity], desc[:cost]] }
          end

          nil
        end
      end
    end
  end
end
