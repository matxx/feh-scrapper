# frozen_string_literal: true

module Scrappers
  module Fandoms
    module UnitStats
      attr_reader(
        :all_unit_stats,
        :all_unit_stats_by_wikiname,
        :all_unit_stats_by_pagename,
      )

      def reset_all_unit_stats!
        @all_unit_stats = nil
        @all_unit_stats_by_wikiname = nil
        @all_unit_stats_by_pagename = nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/UnitStats
      def scrap_unit_stats
        return if all_unit_stats

        fields = [
          '_pageName=Page',
          'WikiName',
          'Lv1HP5',
          'Lv1Atk5',
          'Lv1Spd5',
          'Lv1Def5',
          'Lv1Res5',
          'HPGR3',
          'AtkGR3',
          'SpdGR3',
          'DefGR3',
          'ResGR3',
        ]

        @all_unit_stats = retrieve_all_pages('UnitStats', fields)
        @all_unit_stats_by_wikiname = all_unit_stats.index_by { |x| x['WikiName'] }
        @all_unit_stats_by_pagename = all_unit_stats.index_by { |x| x['Page'] }

        unit_stats_with_same_wikiname =
          all_unit_stats
          .group_by { |x| x['WikiName'] }
          .select { |_, v| v.size > 1 }
          .reject { |k, _| k.include?('Kiran') } # stats depends on weapon
        # https://feheroes.fandom.com/wiki/Kiran:_Hero_Summoner
        if unit_stats_with_same_wikiname.any?
          errors[:unit_stats_with_same_wikiname] << unit_stats_with_same_wikiname.keys
        end

        nil
      end
    end
  end
end
