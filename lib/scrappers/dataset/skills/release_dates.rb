# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module ReleaseDates
        # release dates from db/updates.json, which is filled from the update notifications
        # (more accurate than the release date of the skill owner)
        RELEASE_DATE_VERIFIED_MANUALLY = 'manually'

        # the new weapons, the refines, and the skills first released in a remix, get the date of their update
        # must be launched after `fill_skills_with_availabilities` (cf. `:owner_details`)
        def fill_skills_with_updates
          fill_refines_with_updates
          fill_inheritables_with_updates
          fill_remixed_skills_with_updates

          nil
        end

        private

        def fill_refines_with_updates
          updates.all_updates.each do |update|
            update.fetch('refines', []).each do |refine|
              unit = units.unit_from_update(refine, update)
              next if unit.nil?

              weapon = weapon_from_update(unit, refine['weapon'], update)
              fill_skill_and_refines_with_update(weapon, update, is_new: refine['new']) if weapon
            end
          end
        end

        # listed without unit, the skills are found by name
        def fill_inheritables_with_updates
          updates.all_updates.each do |update|
            update.fetch('inheritables', []).each do |row|
              found = all_skills.select { |skill| skill[:base_id].nil? && asset_skill(skill)['Name'] == row['skill'] }
              errors[:update_without_skill] << [update['version'], nil, row['skill']] if found.empty?
              found.each { |skill| fill_skill_and_refines_with_update(skill, update, is_new: row['new']) }
            end
          end
        end

        # a new skill comes with its refines, else only the refines are new
        def fill_skill_and_refines_with_update(skill, update, is_new:)
          fill_skill_with_update(skill, update) if is_new
          skill[:refine_ids]&.each { |id| fill_skill_with_update(all_skills_by_tag_id[id], update) }
        end

        def fill_remixed_skills_with_updates
          all_skills.each do |skill|
            next if skill[:category] == SKILL_CAT_WEAPON

            first = skill[:owner_details]&.reject { |us| us['additionDate'].blank? }&.min_by { |us| us['additionDate'] }
            next if first.nil?

            # the skill came with a remix of its first owner (listed, or lower tier, cf. `FehAssets::Units`)
            unit = units.all_units_by_wikiname[first['WikiName']]
            update = updates.remix_update(units.unit_full_name(unit), first['additionDate']) if unit
            fill_skill_with_update(skill, update) if update
          end
        end

        def fill_skill_with_update(skill, update)
          skill[:release_date] = update['date']
          skill[:version] = update['version']
          skill[:release_date_verified] = RELEASE_DATE_VERIFIED_MANUALLY
        end

        # weapon of the unit (by name), ex: the right "Falchion"
        # or the only weapon with this name (ex: weapons obtained by evolution, like "Blazing Durandal")
        def weapon_from_update(unit, name, update)
          weapon =
            (feh_assets.all_unit_skills_by_unit_wikiname[unit[:wikiname]] || [])
            .filter_map { |unit_skill| get_skill_from_wikiname(unit_skill['skill']) }
            .find { |skill| asset_skill(skill)['Name'] == name }
          weapon ||= all_skills.find do |skill|
            skill[:category] == SKILL_CAT_WEAPON && skill[:base_id].nil? && asset_skill(skill)['Name'] == name
          end
          errors[:update_without_skill] << [update['version'], unit[:wikiname], name] if weapon.nil?
          weapon
        end
      end
    end
  end
end
