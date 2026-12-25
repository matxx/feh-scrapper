# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module Updates
        # refine_date: date of the version in which the unit gets a refine (or a new weapon) first
        # remix_date: date of the version in which the unit gets new skills first
        def fill_units_with_updates
          updates.all_updates.each do |update|
            [['refines', :refine_date], ['remixes', :remix_date]].each do |list, key|
              update.fetch(list, []).each do |row|
                unit = unit_from_update(row, update)
                unit[key] ||= update['date'] if unit
              end
            end
          end

          nil
        end

        # row: refine or remix of an update
        def unit_from_update(row, update)
          unit = units_by_full_name[row['unit']]
          errors[:update_without_unit] << [update['version'], row['unit']] if unit.nil?
          unit
        end

        # as named in the updates
        def unit_full_name(unit)
          f_unit = asset_unit(unit)
          "#{f_unit['Name']}: #{f_unit['Title']}"
        end

        private

        def units_by_full_name
          @units_by_full_name ||= all_units.index_by { |unit| unit_full_name(unit) }
        end
      end
    end
  end
end
