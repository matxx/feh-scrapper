# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Distributions < Collection
      def export_distributions
        export_files(
          'units-heroic_grails.json' => -> { heroic_grails_as_json },
        )
      end

      private

      def heroic_grails_as_json
        list =
          fandom.all_heroic_grails
                .map do |row|
            unit = units.all_units_by_pagename[row['Unit']]
            if unit.nil?
              errors[:distribution_unit_not_found] << row
              next
            end

            {
              start_time: row['StartTime'],
              unit_id: unit[:id],
              rarity: row['Rarity'].to_i,
            }
          end
        list
          .compact
          .sort_by { |d| [d[:start_time], d[:unit_id]] }
      end
    end
  end
end
