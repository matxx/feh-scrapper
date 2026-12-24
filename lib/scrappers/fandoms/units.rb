# frozen_string_literal: true

require 'active_support/core_ext/enumerable'
require 'active_support/core_ext/hash/slice'

# to_date
require 'active_support/core_ext/object/blank'
require 'active_support/core_ext/string/conversions'

module Scrappers
  module Fandoms
    module Units
      attr_reader(
        :all_units,
        :all_units_by_wikiname,
        :all_units_grouped_by_pagename,
        :all_units_by_pagename,
      )

      def reset_all_units!
        @all_units = nil
        @all_units_by_wikiname = nil
        @all_units_grouped_by_pagename = nil
        @all_units_by_pagename = nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/Units
      # more details on properties
      # https://feheroes.fandom.com/wiki/Template:Hero_Infobox#List_of_properties
      def scrap_units
        return if all_units

        fields = [
          '_pageName=Page',
          'Name',
          'Title',
          'WikiName',
          'Person',
          'Origin',
          'Entries',
          'GameSort',
          'CharSort',
          'TagID',
          'IntID',
          'Gender',
          'WeaponType',
          'MoveType',
          'GrowthMod',
          'Artist',
          'ActorEN',
          'ActorJP',
          'AdditionDate',
          'ReleaseDate',
          'Properties',
          'Description',
        ]

        @all_units = retrieve_all_pages('Units', fields)
        @all_units_by_wikiname =
          all_units
          .index_by { |x| x['WikiName'] }
        @all_units_grouped_by_pagename =
          all_units
          .group_by { |x| x['Page'] }
        @all_units_by_pagename =
          all_units
          .reject { |unit| unit['Properties']&.include?('enemy') }
          .index_by { |x| x['Page'] }

        units_with_same_wikiname = all_units.group_by { |x| x['WikiName'] }.select { |_, v| v.size > 1 }
        errors[:units_with_same_wikiname] = units_with_same_wikiname.keys if units_with_same_wikiname.any?

        units_with_same_pagename =
          all_units
          .reject { |unit| unit['Properties']&.include?('enemy') }
          .group_by { |x| x['Page'] }
          .select { |_, v| v.size > 1 }
        errors[:units_with_same_pagename] = units_with_same_pagename.keys if units_with_same_pagename.any?

        nil
      end
    end
  end
end
