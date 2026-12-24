# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module Versions
        def fill_units_with_versions
          all_units.each do |unit|
            f_unit = fandom_unit(unit)
            if f_unit['ReleaseDate'].blank?
              errors[:units_without_release_date] << unit[:wikiname] unless f_unit['Properties']&.include?('enemy')
              next
            end

            unit[:release_date] = f_unit['ReleaseDate'].to_date
            version = version_for_date(unit[:release_date])
            next (errors[:units_without_version] << unit[:wikiname]) if version.nil?

            unit[:version] = version
          end

          nil
        end

        # the versions from the wiki can be late (cf. `Fandoms::VersionUpdates`)
        # => the versions from the official pages (if any) are more up to date
        def fix_units_versions
          return if pages.all_versions.empty?

          all_units.each do |unit|
            next if unit[:version].nil?
            next if pages.all_versions.last[:date] > unit[:release_date]

            v = pages.all_versions.find { |version| version[:date] <= unit[:release_date] }
            if v.nil?
              errors[:f_unit_without_version] << unit[:wikiname]
              next
            end

            unit[:version] = v[:version_short]
          end

          nil
        end
      end
    end
  end
end
