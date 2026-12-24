# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module ReleaseDates
        # release dates filled manually in the export (more accurate than the release date of the skill owner)
        RELEASE_DATE_VERIFIED_MANUALLY = 'manually'

        # keep the release dates verified manually in the previous export (s3)
        # must be launched after `fill_skills_with_availabilities` (cf. `relevant_skill?`)
        def fill_skills_with_release_dates
          all_skills.each do |skill|
            next unless relevant_skill?(skill)

            previous = s3&.all_skills_by_id&.dig(skill[:id])
            next if previous.nil?
            next unless previous['release_date_verified'] == RELEASE_DATE_VERIFIED_MANUALLY
            next (errors[:skill_verified_without_release_date] << skill[:wikiname]) if previous['release_date'].blank?

            skill[:release_date]  = previous['release_date']
            skill[:addition_date] = previous['addition_date'].presence || previous['release_date']
            # not taken from the previous export, it may not match the release date filled manually
            skill[:version]       = version_for_date(previous['release_date'])
            skill[:release_date_verified] = RELEASE_DATE_VERIFIED_MANUALLY
            errors[:skill_without_version] << skill[:wikiname] if skill[:version].nil?

            fill_skill_owners_with_date(skill)
          end

          nil
        end

        private

        # weapon refine => refine of the owners ; other skill => remix of the owners
        # (ignored: base weapons, refines of non PRF weapons, non PRF skills which are not part of a remix)
        # ex: "Physic+" or "Recover+" were added to all staff units in an update (not a remix)
        # must be launched after `fill_skills_with_availabilities` (cf. `:owner_details`)
        def fill_skill_owners_with_date(skill)
          f_skill = fandom_skill(skill)
          is_weapon = skill[:category] == SKILL_CAT_WEAPON
          return if is_weapon && f_skill['RefinePath'].blank?

          # the refine itself is always flagged as "Exclusive" (ex: "Candlelight Plus SKILL1")
          # so the base weapon must be checked
          if is_weapon
            base = all_skills_by_tag_id[skill[:base_id]]
            return if base.nil? || fandom_skill(base)['Exclusive'] != '1'
          end
          return if !is_weapon && f_skill['Exclusive'] != '1'

          key = is_weapon ? :refine_date : :remix_date

          skill[:owner_details]&.each do |owner_detail|
            unit = units.all_units_by_wikiname[owner_detail['WikiName']]
            next (errors[:owner_not_found_for_release_date] << owner_detail['WikiName']) if unit.nil?

            date = skill[:release_date]
            if unit[key].present? && unit[key] != date
              errors[:"units_with_multiple_#{key}s"] << [unit[:wikiname], [unit[key], date].sort]
              # keep the latest one
              date = [unit[key], date].max
            end
            unit[key] = date
          end
        end
      end
    end
  end
end
