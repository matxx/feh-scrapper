# frozen_string_literal: true

require 'awesome_print'
require 'time'

require 'scrappers/base'
require 'scrappers/fandom'
require 'scrappers/feh_assets'
require 'scrappers/game8'
require 'scrappers/pages'
require 'scrappers/s3'
require 'scrappers/updates'

require 'scrappers/dataset/banners'
require 'scrappers/dataset/distributions'
require 'scrappers/dataset/game8_ratings'
require 'scrappers/dataset/skills'
require 'scrappers/dataset/units'

module Scrappers
  # - scraps the data of the game (feh-assets-json), of all the websites (fandom, game8, official pages)
  #   & of the previous export (s3)
  # - builds the list of units & skills from the scrapped data
  # - fills them with extra data (`fill_*` methods)
  # - exports everything
  class Dataset < Base
    attr_reader(
      :now,
      :logger,
      :errors,
      :constants,

      :units,
      :skills,
      :game8_ratings,
      :banners,
      :distributions,
    )
    attr_accessor(
      :fandom,
      :feh_assets,
      :updates,
      :game8,
      :pages,
      :s3,
    )

    def initialize(level: Logger::ERROR, game8: {})
      @now = Time.now
      @logger = Logger.new($stdout)
      logger.level = level

      @s3     = Scrappers::S3.new(level:)
      @fandom = Scrappers::Fandom.new(level:)
      @updates = Scrappers::Updates.new
      @feh_assets = Scrappers::FehAssets.new(level:, fandom:, updates:)
      @game8  = Scrappers::Game8.new(level:, **game8)
      @pages  = Scrappers::Pages.new(level:)

      boot
      setup_s3

      super
    end

    # resets everything (scrapped, built & filled data), except the responses of the wiki
    # (cf. `Fandom#reset!`)
    def reset!
      boot
      fandom.reset!
      updates.reset!
      feh_assets.reset!
      game8.reset!
      pages.reset!
      s3.reset!

      nil
    end

    def handle_everything
      log_and_launch(:scrap_everything)
      log_and_launch(:build_everything)
      log_and_launch(:fill_everything)
      log_and_launch(:export_everything)

      nil
    end

    def scrap_everything
      s3.log_and_launch(:handle_everything)
      pages.log_and_launch(:scrap_everything)
      game8.log_and_launch(:scrap_everything)
      fandom.log_and_launch(:scrap_everything)
      # must be scrapped after fandom (names of the units & skills)
      feh_assets.log_and_launch(:scrap_everything)

      nil
    end

    def build_everything
      units.log_and_launch(:build)
      # the seals are added to the skills
      skills.log_and_launch(:build)

      nil
    end

    def fill_everything
      units.log_and_launch(:fill_units_with_availabilities)

      skills.log_and_launch(:fill_skills_with_base_id)
      skills.log_and_launch(:fill_skills_with_genealogy)
      skills.log_and_launch(:fill_skills_with_availabilities)
      skills.log_and_launch(:fill_skills_with_prefodder)

      skills.log_and_launch(:fill_skills_with_release_dates)
      skills.log_and_launch(:fill_skills_with_updates)
      units.log_and_launch(:fill_units_with_updates)

      skills.log_and_launch(:fill_seals_with_genealogy)

      units.log_and_launch(:fill_units_with_duo_duel_scores)
      units.log_and_launch(:fill_units_with_chosen_duel_scores)
      units.log_and_launch(:fill_units_with_legendary_duel_scores)
      units.log_and_launch(:fill_units_with_skills)
      units.log_and_launch(:fill_units_with_stats)
      units.log_and_launch(:fill_units_with_themes)
      units.log_and_launch(:fill_units_with_versions)

      skills.log_and_launch(:fill_skills_with_images)
      skills.log_and_launch(:fill_seals_with_images)
      units.log_and_launch(:fill_units_with_images)

      units.log_and_launch(:fill_units_with_scores)

      game8_ratings.log_and_launch(:retrieve_game8_ratings)

      log_and_launch(:check_counts)

      units.log_and_launch(:fill_units_with_guide_ids)
      units.log_and_launch(:fill_units_with_respl_ids)
      units.log_and_launch(:fix_units_versions)

      units.log_and_launch(:fill_units_with_game8_data)
      skills.log_and_launch(:fill_skills_with_game8_data)
      skills.log_and_launch(:fill_seals_with_game8_data)

      nil
    end

    def export_everything
      log_and_launch(:cleanup_exports)

      game8_ratings.log_and_launch(:export_game8_unit_ratings)
      game8_ratings.log_and_launch(:export_game8_skill_ratings)
      # game8_ratings.log_and_launch(:export_game8_seal_ratings)

      log_and_launch(:export_accents)
      banners.log_and_launch(:export_banners)
      distributions.log_and_launch(:export_distributions)
      units.log_and_launch(:export_units)
      skills.log_and_launch(:export_skills)
      skills.log_and_launch(:export_skills_units)

      # must be exported after units & skills
      log_and_launch(:export_constants)

      log_and_launch(:export_errors)

      nil
    end

    # must be launched after `Units#fill_units_with_stats` (cf. `constants[:units_count]`)
    def check_counts
      cnt1 = constants[:units_count]
      cnt2 = pages.all_guides.size
      errors[:mismatch_in_units_count] << { feh_assets: cnt1, page: cnt2 } unless cnt1 == cnt2

      cnt1 = units.all_units.count { |unit| unit[:properties].include?('resplendent') }
      cnt2 = pages.all_respls.size
      errors[:mismatch_in_respls_count] << { feh_assets: cnt1, page: cnt2 } unless cnt1 == cnt2

      nil
    end

    def export_accents
      export_files(
        'accents.json' => fandom.accents_table,
      )
    end

    def export_constants
      res =
        constants.transform_values do |v|
          case v
          when Set
            v.to_a.sort
          when Array
            v.sort
          else
            v
          end
        end

      export_files(
        'constants.json' => res,
      )
    end

    def export_errors
      export_files(
        'errors.json' => :errors_report,
      )
    end

    def inspect
      "<#{self.class} @now=#{now}>"
    end

    private

    def boot
      @errors = empty_errors
      @constants = {
        skills_max_tier: 0,
        skills_max_sp: 0,
        skills_max_cd: 0,
        skills_max_might: 0,
        skills_max_range: 0,

        units_genders: Set.new,
        games: Set.new,
        keywords: Set.new,
      }

      @units         = Units.new(self)
      @skills        = Skills.new(self)
      @game8_ratings = Game8Ratings.new(self)
      @banners       = Banners.new(self)
      @distributions = Distributions.new(self)
    end

    def empty_errors
      Hash.new { |h, k| h[k] = [] }
    end

    def errors_report
      {
        exported_at: Time.now.utc.iso8601,
        dataset: errors,
        pages: pages.errors,
        game8: game8.errors,
        fandom: fandom.errors,
        feh_assets: feh_assets.errors,
      }
    end
  end
end
