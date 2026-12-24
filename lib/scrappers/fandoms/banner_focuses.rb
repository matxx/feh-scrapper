# frozen_string_literal: true

require 'active_support/core_ext/string/conversions'

module Scrappers
  module Fandoms
    module BannerFocuses
      attr_reader(
        :all_banner_focuses,
        :all_banner_focuses_by_pagename,
        :all_summoning_events,
        :all_summoning_events_by_wikiname,
      )

      def reset_all_banners!
        @all_banner_focuses = nil
        @all_banner_focuses_by_pagename = nil
        @all_summoning_events = nil
        @all_summoning_events_by_wikiname = nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/SummoningEventFocuses
      def scrap_banner_focuses
        return if all_banner_focuses

        fields = [
          '_pageName=Page',
          'WikiName',
          'Unit',
          'Rarity',
        ]

        @all_banner_focuses = retrieve_all_pages('SummoningEventFocuses', fields)
        @all_banner_focuses_by_pagename = all_banner_focuses.group_by { |x| x['Page'] }

        nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/SummoningEvents
      # WikiName is the same value used by SummoningEventFocuses rows, it lets us
      # attach a name & a start/end date to each appearance of a banner
      # (a Page can have several SummoningEvents rows : reruns, or other events
      # with the same focus, ex: "New Heroes: X" & "Free Summon: X")
      def scrap_summoning_events
        return if all_summoning_events

        fields = [
          # '_pageName=Page',
          'WikiName',
          'Name',
          'StartTime',
          'EndTime',
          # 'EventType',
        ]

        @all_summoning_events = retrieve_all_pages('SummoningEvents', fields)
        @all_summoning_events_by_wikiname = all_summoning_events.index_by { |x| x['WikiName'] }

        nil
      end
    end
  end
end
