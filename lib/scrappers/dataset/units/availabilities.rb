# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module Availabilities
        UNIT_KIND_AIDED = 'AIDED'
        UNIT_KIND_ASCENDED = 'ASCENDED'
        UNIT_KIND_ATTUNED = 'ATTUNED'
        # UNIT_KIND_BRAVE = 'BRAVE'
        UNIT_KIND_DUO = 'DUO'
        UNIT_KIND_EMBLEM = 'EMBLEM'
        # UNIT_KIND_FALLEN = 'FALLEN'
        UNIT_KIND_HARMONIZED = 'HARMONIZED'
        UNIT_KIND_CHOSEN = 'CHOSEN'
        UNIT_KIND_LEGENDARY = 'LEGENDARY'
        UNIT_KIND_MYTHIC = 'MYTHIC'
        UNIT_KIND_REARMED = 'REARMED'
        UNIT_KIND_ENTWINED = 'ENTWINED'
        UNIT_KIND_VISTA = 'VISTA'

        FIVE_STAR_FOCUS_ONLY_UNIT_KINDS = [
          UNIT_KIND_AIDED,
          # UNIT_KIND_ASCENDED,
          UNIT_KIND_ATTUNED,
          UNIT_KIND_EMBLEM,
          UNIT_KIND_CHOSEN,
          UNIT_KIND_LEGENDARY,
          UNIT_KIND_MYTHIC,
          UNIT_KIND_REARMED,
          UNIT_KIND_ENTWINED,
          UNIT_KIND_VISTA,
        ].freeze

        UNIT_PROPERTY_BY_KIND = {
          UNIT_KIND_AIDED => 'aided',
          UNIT_KIND_ASCENDED => 'ascended',
          UNIT_KIND_ATTUNED => 'attuned',
          # UNIT_KIND_BRAVE => 'brave',
          UNIT_KIND_DUO => 'duo',
          UNIT_KIND_EMBLEM => 'emblem',
          # UNIT_KIND_FALLEN => 'fallen',
          UNIT_KIND_HARMONIZED => 'harmonized',
          UNIT_KIND_CHOSEN => 'chosen',
          UNIT_KIND_LEGENDARY => 'legendary',
          UNIT_KIND_MYTHIC => 'mythic',
          UNIT_KIND_REARMED => 'rearmed',
          UNIT_KIND_ENTWINED => 'entwined',
          UNIT_KIND_VISTA => 'vista',
          # 'refresher'
          # 'tempest'
          # 'ghb'
          # 'resplendent'
          # 'special'
        }.freeze
        FIVE_STAR_FOCUS_ONLY_UNIT_PROPERTIES =
          UNIT_PROPERTY_BY_KIND
          .select { |k, _| FIVE_STAR_FOCUS_ONLY_UNIT_KINDS.include?(k) }
          .values

        # https://discord.com/channels/455920842866425874/688125133809778716/1468962076700446844
        ERROR_IN_RARITY = [
          'Micaiah Wavecrest Maiden',
          'Muspell Raging Inferno',
          'Nina Shadowy Figures',
          'Nino Spirited Sorcerer',
          'Robin Tactful Deliverer',
          'Roy Blazing Bachelors',
          'Sonya Dazzling Rabbits',
          'Sophia Prescient Bride',
          'Soren Hushed Voice',
          'Tana Soothing Warmth',
          'Thorr Sun-Kissed Gods',
          'Ursula Royal-Blue Crow',
        ].freeze

        # TODO: ? extract units received as rewards
        # https://feheroes.fandom.com/wiki/Special:CargoTables/Distributions

        # some usage examples :
        # https://feheroes.fandom.com/wiki/Module:HeroListByAvailability
        # https://feheroes.fandom.com/wiki/Module:HeroUtil
        # https://feheroes.fandom.com/wiki/Template:GeneralSummonRarities?action=edit
        def fill_units_with_availabilities
          all_units.each do |unit|
            unit[:is_in] = hash_for_is_in
            unit[:lowest_rarity] = hash_for_lowest_rarity
            unit[:divine_codes] = Hash.new { |h, k| h[k] = [] }

            if self.class::INT_IDS_OF_FOCUS_ONLY_UNITS.include?(unit[:int_id]) ||
               (unit[:properties].intersect?(FIVE_STAR_FOCUS_ONLY_UNIT_PROPERTIES) &&
                !unit[:properties].include?('special'))
              unit[:is_in][:focus_only] = true
              unit[:lowest_rarity][:focus_only] = 5
            end
            if unit[:properties].include?('ghb')
              unit[:is_in][:heroic_grails] = true
              unit[:lowest_rarity][:heroic_grails] = 4 # only care about the shop, ignore rewards
              # next
            end

            next unless unit[:properties].include?('tempest')

            hgs = fandom.all_heroic_grails_by_pagename[unit[:page]]
            if hgs.nil?
              # lets mark 5* TT units as TT units
              # only they are are redeemable in the HG shop
              unit[:properties].delete('tempest')
              next
            end

            # unit[:properties] << 'tempest' # wiki admins refuse to put it in units' page...
            unit[:is_in][:heroic_grails] = true

            unit[:lowest_rarity][:heroic_grails] = hgs.map { |row| row['Rarity'].to_i }.min
          end

          fandom.current_generic_pool_by_unit_wikiname.each do |wikiname, rows|
            unit = all_units_by_wikiname[wikiname]
            next (errors[:missing_units_for_generic_summon_pool] << wikiname) if unit.nil?

            properties = unit[:properties]
            next if properties.include?('enemy')
            next if properties.include?('story')

            if properties.intersect?(FIVE_STAR_FOCUS_ONLY_UNIT_PROPERTIES)
              errors[:focus_only_unit_in_generic_summon_pool] << unit[:wikiname]
              next
            end

            if properties.include?('special')
              unit[:is_in][:special_summon_pool] = true
              rarities = rows.map do |row|
                if row['Rarity'] == '5' && row['Property'] == 'SHSpecialRate'
                  4.5
                else
                  row['Rarity'].to_i
                end
              end
              unit[:lowest_rarity][:special_summon_pool] = rarities.min
              next
            end

            unit[:is_in][:generic_summon_pool] = true
            rarities = rows.map do |row|
              if row['Rarity'] == '5' && row['Property'] == 'specialRate'
                4.5
              else
                row['Rarity'].to_i
              end
            end
            unit[:lowest_rarity][:generic_summon_pool] = rarities.min
          end

          fandom.special_summon_pool_by_unit_wikiname.each do |wikiname, rows|
            unit = all_units_by_wikiname[wikiname]
            next (errors[:missing_units_for_special_summon_pool] << wikiname) if unit.nil?

            # some units are in the focus events
            # but not special
            next unless unit[:properties].include?('special')

            unit[:is_in][:special_summon_pool] = true
            unit[:lowest_rarity][:special_summon_pool] ||= rows.map { |r| r['Rarity'].to_i }.min
          end

          fandom.divine_codes_by_unit_wikiname.each do |wikiname, rows|
            unit = all_units_by_wikiname[wikiname]
            next (errors[:missing_units_for_divine_codes] << wikiname) if unit.nil?

            rows.each do |row|
              case row[:kind]
              when :normal
                unit[:is_in][:normal_divine_codes] = true
                unit[:lowest_rarity][:normal_divine_codes] = row[:rarity]
                unit[:divine_codes][:normal] << row.slice(:number, :title, :cost)
              when :limited
                unit[:is_in][:limited_divine_codes] = true
                unit[:lowest_rarity][:limited_divine_codes] = row[:rarity]
                unit[:divine_codes][:limited] << row.slice(:year, :month, :rarity, :cost)
              else
                errors[:divine_code_with_weird_kind] << wikiname
              end
            end
          end

          # some more validation
          all_units.each do |unit|
            wikiname = unit[:wikiname]

            if unit[:divine_codes].key?(:normal)
              unit[:divine_codes][:normal]
                .sort_by! { |desc| [desc[:number], desc[:title], desc[:cost]] }
            end
            if unit[:divine_codes].key?(:limited)
              unit[:divine_codes][:limited]
                .sort_by! { |desc| [desc[:year], desc[:month], desc[:rarity], desc[:cost]] }
            end

            unit[:lowest_rarity_summon] =
              unit[:lowest_rarity]
              .slice(:generic_summon_pool, :special_summon_pool, :heroic_grails, :focus_only)
              .values
              .compact
              .min

            if unit[:is_in][:special_summon_pool] && unit[:lowest_rarity][:special_summon_pool].nil?
              errors[:special_units_without_rarities] << wikiname
            end
            if unit[:is_in][:special_summon_pool] &&
               unit[:lowest_rarity][:special_summon_pool] &&
               unit[:lowest_rarity][:special_summon_pool] < 4
              # MONKEY PATCH: some units appear as 3* instead of 5*
              # TODO: remove this fix when fandom fixes
              if ERROR_IN_RARITY.include?(wikiname)
                unit[:lowest_rarity][:special_summon_pool] = 5
              else
                errors[:special_units_with_weird_rarity] << [wikiname, unit[:lowest_rarity][:special_summon_pool]]
              end
            end
            if unit[:lowest_rarity][:special_summon_pool] && !unit[:properties].include?('special')
              errors[:units_in_special_pool_without_property_special] << wikiname
            end
          end

          nil
        end
      end
    end
  end
end
