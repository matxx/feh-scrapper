# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module Genealogy
        def fill_skills_with_base_id
          all_skills.each do |skill|
            f_skill = asset_skill(skill)
            next if f_skill['RefinePath'].blank?
            next (errors[:skill_without_tag_id] << skill[:wikiname]) if skill[:id].nil?

            # 3 letter with refine path are concatenated to the ID :
            # https://feheroes.fandom.com/wiki/Template:Weapon_Infobox?action=edit
            # (line ~50)
            # or weird caracters for skill refines
            # Obsidian Lance: "SID_黒曜の槍_一"
            # Bull Blade: "SID_猛牛の剣_連"
            # Taguel Fang: "SID_タグエルの爪牙2_一"
            base_id = skill[:id].gsub(/2?_[A-Z]{3}\Z/, '').gsub(/2?_[^_]\Z/, '')
            skill[:base_id] = base_id

            base = all_skills_by_tag_id[base_id]
            next (errors[:base_skill_not_found] << [skill[:wikiname], base_id]) if base.nil?

            base[:refine_ids] ||= []
            base[:refine_ids] << skill[:id]
          end

          nil
        end

        def fill_skills_with_genealogy
          fill_with_genealogy(all_skills, all_skills_by_wikiname, :skills)
        end

        def fill_seals_with_genealogy
          fill_with_genealogy(all_seals, all_seals_by_wikiname, :seals)
        end

        private

        def fill_with_genealogy(items, items_by_wikiname, prefix)
          items.each do |item|
            required = asset_skill(item)['Required']
            next if required.blank?

            item[:downgrades_wikinames] = required.split(';')
            item[:downgrades_wikinames].each do |downgrade_wikiname|
              downgrade = items_by_wikiname[downgrade_wikiname]
              if downgrade.nil?
                errors[:"#{prefix}_downgrades_not_found"] << [item[:wikiname], downgrade_wikiname]
                next
              end

              downgrade[:upgrades_wikinames] ||= Set.new
              downgrade[:upgrades_wikinames].add(item[:wikiname])
            end
          end

          # rubocop:disable Style/CombinableLoops
          # this loop needs all the downgrades/upgrades to be filled,
          # so it can not be combined with previous loop
          items.each do |item|
            next if asset_skill(item)['Required'].present?

            rec_fill_tier(item, 1, items_by_wikiname, prefix)
          end
          # rubocop:enable Style/CombinableLoops

          nil
        end

        def rec_fill_tier(item, tier, items_by_wikiname, prefix)
          item[:tier] = tier
          return if item[:upgrades_wikinames].nil?

          item[:upgrades_wikinames].each do |wikiname|
            upgrade = items_by_wikiname[wikiname]
            if upgrade.nil?
              errors[:"#{prefix}_upgrades_not_found"] << [asset_skill(item)['Name'], tier, wikiname]
              next
            end

            rec_fill_tier(upgrade, tier + 1, items_by_wikiname, prefix)
          end
        end
      end
    end
  end
end
