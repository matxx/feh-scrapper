# frozen_string_literal: true

require 'active_support/core_ext/enumerable'
require 'active_support/core_ext/object/blank'

require 'scrappers/fandom'
require 'scrappers/dataset/collection'
require 'scrappers/dataset/skills/categories'
require 'scrappers/dataset/skills/availabilities'
require 'scrappers/dataset/skills/exports'
require 'scrappers/dataset/skills/external_ids'
require 'scrappers/dataset/skills/genealogy'
require 'scrappers/dataset/skills/images'
require 'scrappers/dataset/skills/prefodder'
require 'scrappers/dataset/skills/release_dates'
require 'scrappers/dataset/skills/weapons'

module Scrappers
  class Dataset < Base
    # a skill is a hash with :id (TagID), :wikiname & :category, plus the data from the `fill_*` methods
    # (the data from feh-assets-json being retrieved with `asset_skill`)
    #
    # the sacred seals are skills too (category "sacredseal", ID prefixed with "S"), but they
    # are kept apart (`all_seals`) since a seal can have the same WikiName as a skill
    class Skills < Collection
      include Scrappers::Dataset::Skills::Availabilities
      include Scrappers::Dataset::Skills::Exports
      include Scrappers::Dataset::Skills::ExternalIds
      include Scrappers::Dataset::Skills::Genealogy
      include Scrappers::Dataset::Skills::Images
      include Scrappers::Dataset::Skills::Prefodder
      include Scrappers::Dataset::Skills::ReleaseDates
      include Scrappers::Dataset::Skills::Weapons

      attr_reader(
        :all_skills,
        :all_skills_by_wikiname,
        :all_skills_by_tag_id,

        :all_seals,
        :all_seals_by_wikiname,
      )

      def initialize(*)
        super

        @all_skills = []
        @all_skills_by_wikiname = {}
        @all_skills_by_tag_id = {}
        @all_seals = []
        @all_seals_by_wikiname = {}
      end

      def build
        f_seals, f_skills = feh_assets.all_skills.partition { |f_skill| f_skill['Scategory'] == SKILL_CAT_SACRED_SEAL }

        @all_skills = f_skills.map { |f_skill| new_skill(f_skill) }
        @all_skills_by_wikiname = all_skills.index_by { |skill| skill[:wikiname] }
        @all_skills_by_tag_id = all_skills.index_by { |skill| skill[:id] }

        add_seals(f_skills, f_seals)

        nil
      end

      def asset_skill(skill)
        feh_assets.all_skills_by_wikiname[skill[:wikiname]]
      end

      # handling disambiguations (ex: Atlas, Kvasir, Naga, Thief, Seiðr)
      def get_skill_from_wikiname(name)
        skill   = all_skills_by_wikiname[name]
        skill ||= all_skills_by_wikiname["#{name} weapon"]
        skill
      end

      def seal?(skill)
        skill[:category] == SKILL_CAT_SACRED_SEAL
      end

      # must be called after `fill_skills_with_availabilities` (cf. `:owner_details`)
      def relevant_skill?(skill)
        f_skill = asset_skill(skill)

        # do not export captain skills
        return false if skill[:category] == SKILL_CAT_CAPTAIN
        # do not export enemy only skills
        return false if f_skill['Properties']&.include?('enemy_only')
        # do not export enemy only skills (part 2)
        # some skills from ennemies OCs (ex: "Bitter Winter") can appear
        # as long as the OC is not yet released as playable unit
        return false if skill[:owner_details]&.all? { |desc| desc['WikiName'].include?('ENEMY') }
        # do not export character-specific skills of enemies & Kiran (not in the units of feh-assets-json)
        # (the refines are always flagged as "Exclusive")
        return false if f_skill['Exclusive'] == '1' && f_skill['RefinePath'].blank? && skill[:owner_details].nil?
        # do not export Kiran's weapons
        return false if skill[:owner_details]&.all? { |desc| desc['WikiName'].include?('Kiran') }
        # only export refines with effect
        return false unless [nil, '', 'skill1', 'skill2'].include?(f_skill['RefinePath'])

        true
      end

      def relevant_skills
        all_skills.select { |skill| relevant_skill?(skill) }
      end

      def relevant_skills_without_refine
        relevant_skills.select { |skill| asset_skill(skill)['RefinePath'].blank? }
      end

      def relevant_seal?(seal)
        # do not export enemy only seals
        return false if asset_skill(seal)['Properties']&.include?('enemy_only')

        true
      end

      def relevant_seals
        all_seals.select { |seal| relevant_seal?(seal) }
      end

      # ID of the duo/harmonized/emblem skill of a unit
      def custom_id(prefix, unit)
        "#{prefix.upcase}_#{unit[:id]}"
      end

      private

      def new_skill(f_skill, category: f_skill['Scategory'])
        {
          # make sure that seals have a different ID than skills
          id: category == SKILL_CAT_SACRED_SEAL ? "S#{f_skill['TagID']}" : f_skill['TagID'],
          wikiname: f_skill['WikiName'],
          category:,
        }
      end

      # the seals are :
      # - the seals not available as skills (in the "Skills" table, with the category "sacredseal")
      # - the seals available as skills (only listed in the "SacredSealCosts" table)
      def add_seals(f_skills, f_seals)
        f_seals_by_name = f_seals.index_by { |f_seal| f_seal['Name'] }
        f_skills_by_name =
          f_skills
          .reject { |f_skill| f_skill['RefinePath'].present? }
          .index_by { |f_skill| f_skill['Name'] }

        f_seals_from_costs = feh_assets.all_sacred_seal_costs.filter_map do |row|
          name = row['Skill']
          next if f_seals_by_name[name]

          f_skill = f_skills_by_name[name]
          errors[:sacred_seal_not_found] << name if f_skill.nil?
          f_skill
        end

        @all_seals = (f_seals + f_seals_from_costs).map do |f_seal|
          new_skill(f_seal, category: SKILL_CAT_SACRED_SEAL)
        end
        @all_seals_by_wikiname = all_seals.index_by { |seal| seal[:wikiname] }

        seals_with_same_wikiname = all_seals.group_by { |seal| seal[:wikiname] }.select { |_, v| v.size > 1 }
        errors[:seals_with_same_wikiname] = seals_with_same_wikiname.keys if seals_with_same_wikiname.any?

        nil
      end
    end
  end
end
