# frozen_string_literal: true

require 'active_support/core_ext/enumerable'
require 'active_support/core_ext/hash/slice'

# to_date
require 'active_support/core_ext/object/blank'
require 'active_support/core_ext/string/conversions'

require 'scrappers/dataset/collection'
require 'scrappers/dataset/units/abbreviated_names'
require 'scrappers/dataset/units/availabilities'
require 'scrappers/dataset/units/duel_scores'
require 'scrappers/dataset/units/external_ids'
require 'scrappers/dataset/units/images'
require 'scrappers/dataset/units/scores'
require 'scrappers/dataset/units/stats'
require 'scrappers/dataset/units/themes'
require 'scrappers/dataset/units/unit_ids'
require 'scrappers/dataset/units/unit_skills'
require 'scrappers/dataset/units/updates'
require 'scrappers/dataset/units/versions'

module Scrappers
  class Dataset < Base
    # a unit is a hash with :id (TagID), :wikiname, :page & :int_id, plus the data from the `fill_*` methods
    # (the data from feh-assets-json being retrieved with `asset_unit`)
    class Units < Collection
      # must be included first
      include Scrappers::Dataset::Units::UnitIds

      include Scrappers::Dataset::Units::AbbreviatedNames
      include Scrappers::Dataset::Units::Availabilities
      include Scrappers::Dataset::Units::DuelScores
      include Scrappers::Dataset::Units::ExternalIds
      include Scrappers::Dataset::Units::Images
      include Scrappers::Dataset::Units::Scores
      include Scrappers::Dataset::Units::Stats
      include Scrappers::Dataset::Units::Themes
      include Scrappers::Dataset::Units::UnitSkills
      include Scrappers::Dataset::Units::Updates
      include Scrappers::Dataset::Units::Versions

      attr_reader(
        :all_units,
        :all_units_by_wikiname,
        :all_units_by_pagename,
        :all_units_by_abbr_name,
      )

      def initialize(*)
        super

        @all_units = []
        @all_units_by_wikiname = {}
        @all_units_by_pagename = {}
        @all_units_by_abbr_name = {}
      end

      def build
        @all_units = feh_assets.all_units.map do |f_unit|
          {
            id: f_unit['TagID'],
            wikiname: f_unit['WikiName'],
            page: f_unit['Page'],
            int_id: f_unit['IntID'].to_i,
            properties: (f_unit['Properties'] || '').split(','),
          }
        end

        @all_units_by_wikiname = all_units.index_by { |unit| unit[:wikiname] }
        @all_units_by_pagename = all_units.index_by { |unit| unit[:page] }

        nil
      end

      def asset_unit(unit)
        feh_assets.all_units_by_wikiname[unit[:wikiname]]
      end

      def relevant_unit?(unit)
        return false if unit[:properties].include?('enemy')

        true
      end

      def relevant_units
        all_units.select { |unit| relevant_unit?(unit) }
      end

      # units.json is sorted by the full name of the units (then by ID), the other files by ID
      def export_units
        export_files(
          'units.json' => -> { sort_by_name_then_id(units_as_json, :full_name) },
          'units-arts.json' => -> { sort_by_id(units_arts_as_json) },
          'units-availabilities.json' => -> { sort_by_id(unit_availabilities_as_json) },
          'units-stats.json' => -> { sort_by_id(unit_stats_as_json) },
          'units-stats-ranks.json' => -> { sort_by_id(unit_stats_ranks_as_json) },
        )
      end

      private

      def chosen_element(unit)
        feh_assets.all_chosen_heroes_by_pagename[unit[:page]]['ChosenEffect']
      end

      def legendary_element(unit)
        feh_assets.all_legendary_heroes_by_pagename[unit[:page]]['LegendaryEffect']
      end

      def mythic_element(unit)
        feh_assets.all_mythic_heroes_by_pagename[unit[:page]]['MythicEffect']
      end

      def units_as_json
        relevant_units.map { |unit| unit_as_json(unit) }
      end

      def unit_as_json(unit)
        f_unit = asset_unit(unit)

        element =
          if unit[:properties].include?('chosen')
            chosen_element(unit)
          elsif unit[:properties].include?('legendary')
            legendary_element(unit)
          elsif unit[:properties].include?('mythic')
            mythic_element(unit)
          end

        abbr_name = abbreviated_name(unit)
        if all_units_by_abbr_name[abbr_name].nil?
          all_units_by_abbr_name[abbr_name] = [abbr_name, unit[:page]]
        else
          all_units_by_abbr_name[abbr_name] << unit[:page]
          errors[:units_with_same_abbr_name] << all_units_by_abbr_name[abbr_name]
        end

        gender = sanitize_gender(f_unit['Gender'])
        constants[:units_genders] << gender

        games = (f_unit['Origin'] || '').split(',')
        constants[:games] += games

        {
          id: unit[:id],
          fandom_id: escape_url_part(unit[:page]),

          name: sanitize_name(f_unit['Name']),
          title: sanitize_name(f_unit['Title']),
          full_name: sanitize_name(unit[:page]),
          abbreviated_name: abbr_name,

          theme: unit[:theme],

          gender:,
          move_type: f_unit['MoveType'],
          weapon_type: f_unit['WeaponType'],
          games:,

          # game_sort: f_unit['GameSort'],
          # char_sort: f_unit['CharSort'],
          id_int: unit[:int_id],
          origin: "#{f_unit['GameSort'].to_s.rjust(2, '0')}#{f_unit['CharSort'].to_s.rjust(10, '0')}",
          book: f_unit['Book'],
          max_df: f_unit['MaxDragonflowers'],

          has_respl: true_or_nil(unit[:properties].include?('resplendent')),

          is_brave:  true_or_nil(unit[:properties].include?('brave')),
          is_fallen: true_or_nil(unit[:properties].include?('fallen')),

          is_story:   true_or_nil(unit[:properties].include?('story')),
          is_tt:      true_or_nil(unit[:properties].include?('tempest')),
          is_ghb:     true_or_nil(unit[:properties].include?('ghb')),
          is_special: true_or_nil(unit[:properties].include?('special')),
          is_generic_pool: true_or_nil(unit[:is_in][:generic_summon_pool]),

          is_chosen:     true_or_nil(unit[:properties].include?('chosen')),
          is_legendary:  true_or_nil(unit[:properties].include?('legendary')),
          is_mythic:     true_or_nil(unit[:properties].include?('mythic')),
          element:,

          is_duo:        true_or_nil(unit[:properties].include?('duo')),
          is_harmonized: true_or_nil(unit[:properties].include?('harmonized')),

          is_rearmed:    true_or_nil(unit[:properties].include?('rearmed')),
          is_attuned:    true_or_nil(unit[:properties].include?('attuned')),
          is_ascended:   true_or_nil(unit[:properties].include?('ascended')),
          is_emblem:     true_or_nil(unit[:properties].include?('emblem')),
          is_aided:      true_or_nil(unit[:properties].include?('aided')),
          is_entwined:   true_or_nil(unit[:properties].include?('entwined')),
          is_vista:      true_or_nil(unit[:properties].include?('vista')),

          is_refresher:  true_or_nil(unit[:properties].include?('refresher')),

          # addition_date: f_unit['AdditionDate'],
          release_date: f_unit['ReleaseDate'],
          refine_date: unit[:refine_date],
          remix_date: unit[:remix_date],
          version: unit[:version],
        }.merge(
          unit.slice(
            :game8_id,
            :guide_id,
            :fehpass_id,

            :image_url_for_portrait,
            :image_url_for_icon_chosen,
            :image_url_for_icon_legendary,
            :image_url_for_icon_mythic,

            :bst,
            :duel_score,
            :clash_score,
            # :visible_bst,
            :max_score,
            :skills_max_sp,
          ),
        ).compact
      end

      def units_arts_as_json
        relevant_units.map { |unit| unit_art_as_json(unit) }
      end

      def unit_art_as_json(unit)
        {
          id: unit[:id],

          art_a: unit[:image_url_for_art_a],
          art_b: unit[:image_url_for_art_b],
          art_c: unit[:image_url_for_art_c],
          art_d: unit[:image_url_for_art_d],
        }.merge(
          if unit[:properties].include?('resplendent')
            {
              art_resp_a: unit[:image_url_for_art_resp_a],
              art_resp_b: unit[:image_url_for_art_resp_b],
              art_resp_c: unit[:image_url_for_art_resp_c],
              art_resp_d: unit[:image_url_for_art_resp_d],
            }
          else
            {}
          end,
        )
      end

      def unit_availabilities_as_json
        relevant_units.map { |unit| unit_availability_as_json(unit) }
      end

      def unit_availability_as_json(unit)
        skill_ids =
          unit[:all_unit_skills].map do |desc|
            skill = skills.get_skill_from_wikiname(desc['skill'])
            if skill.nil?
              errors[:units_skills_without_skill] << [unit[:wikiname], desc]
              next
            end

            skill[:id]
          end
        # rubocop:disable Style/IfUnlessModifier
        if unit[:properties].include?('duo')
          skill_ids << skills.custom_id(Skills::SKILL_CAT_DUO, unit)
        end
        if unit[:properties].include?('harmonized')
          skill_ids << skills.custom_id(Skills::SKILL_CAT_HARMONIZED, unit)
        end
        if unit[:properties].include?('emblem')
          skill_ids << skills.custom_id(Skills::SKILL_CAT_EMBLEM, unit)
        end
        # rubocop:enable Style/IfUnlessModifier

        {
          id: unit[:id],

          is_in: obfuscate_keys(unit[:is_in]),
          lowest_rarity: obfuscate_keys(unit[:lowest_rarity].compact),
          skill_ids: skill_ids.compact.sort,
          divine_codes: unit[:divine_codes].presence,
        }.compact
      end

      def unit_stats_as_json
        relevant_units.map { |unit| unit_stat_as_json(unit) }
      end

      def unit_stats_ranks_as_json
        relevant_units.map { |unit| unit_stat_rank_as_json(unit) }
      end

      # do not compact
      def unit_stat_as_json(unit)
        {
          id: unit[:id],
        }.merge(
          unit.slice(
            :level1_hp,
            :level1_atk,
            :level1_spd,
            :level1_def,
            :level1_res,
            :growth_rate_hp,
            :growth_rate_atk,
            :growth_rate_spd,
            :growth_rate_def,
            :growth_rate_res,
            :bv_id,
            :level40_hp,
            :level40_atk,
            :level40_spd,
            :level40_def,
            :level40_res,
            :iv_hp,
            :iv_atk,
            :iv_spd,
            :iv_def,
            :iv_res,
          ),
        )
      end

      def unit_stat_rank_as_json(unit)
        {
          id: unit[:id],
        }.merge(
          unit.slice(
            :rank_hp,
            :rank_atk,
            :rank_spd,
            :rank_def,
            :rank_res,
            :rank_bst,
          ),
        )
      end

      def sanitize_gender(gender)
        case gender
        when 'Male'
          'M'
        when 'Female'
          'F'
        else
          gender
        end
      end
    end
  end
end
