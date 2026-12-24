# frozen_string_literal: true

require 'mediawiki_api'

require 'scrappers/base'
require 'scrappers/fandoms/banner_focuses'
require 'scrappers/fandoms/chosen_heroes'
require 'scrappers/fandoms/distributions'
require 'scrappers/fandoms/divine_codes'
require 'scrappers/fandoms/duo_heroes'
require 'scrappers/fandoms/emblem_heroes'
require 'scrappers/fandoms/harmonized_heroes'
require 'scrappers/fandoms/images'
require 'scrappers/fandoms/legendary_heroes'
require 'scrappers/fandoms/mythic_heroes'
require 'scrappers/fandoms/resplendent_heroes'
require 'scrappers/fandoms/seals'
require 'scrappers/fandoms/skills'
require 'scrappers/fandoms/summon_pool'
require 'scrappers/fandoms/unit_skills'
require 'scrappers/fandoms/unit_stats'
require 'scrappers/fandoms/units'
require 'scrappers/fandoms/utils'
require 'scrappers/fandoms/version_updates'
require 'scrappers/fandoms/weapon_upgrades'

module Scrappers
  # only scraps the data from the wiki (the units & skills are built, filled & exported by `Scrappers::Dataset`)
  # the keys of the scrapped hashes are the names of the fields of the cargo tables (strings)
  class Fandom < Base
    include Scrappers::Fandoms::BannerFocuses
    include Scrappers::Fandoms::ChosenHeroes
    include Scrappers::Fandoms::Distributions
    include Scrappers::Fandoms::DivineCodes
    include Scrappers::Fandoms::DuoHeroes
    include Scrappers::Fandoms::EmblemHeroes
    include Scrappers::Fandoms::HarmonizedHeroes
    include Scrappers::Fandoms::Images
    include Scrappers::Fandoms::LegendaryHeroes
    include Scrappers::Fandoms::MythicHeroes
    include Scrappers::Fandoms::ResplendentHeroes
    include Scrappers::Fandoms::Seals
    include Scrappers::Fandoms::Skills
    include Scrappers::Fandoms::SummonPool
    include Scrappers::Fandoms::UnitSkills
    include Scrappers::Fandoms::UnitStats
    include Scrappers::Fandoms::Units
    include Scrappers::Fandoms::Utils
    include Scrappers::Fandoms::VersionUpdates
    include Scrappers::Fandoms::WeaponUpgrades

    attr_reader :client, :now, :errors, :logger

    BATCH_SIZE = 500

    def initialize(level: Logger::ERROR)
      @now = Time.now

      @client = MediawikiApi::Client.new 'https://feheroes.fandom.com/api.php'
      username = ENV.fetch('WIKIBOT_USERNAME', '')
      password = ENV.fetch('WIKIBOT_PASSWORD', '')
      client.log_in(username, password) unless username.empty? || password.empty?

      @logger = Logger.new($stdout)
      logger.level = level

      setup_accents_table

      boot
      setup_s3

      super
    end

    # resets the scrapped data, except the responses of the wiki
    # so the next `scrap_everything` re-scraps from the wiki responses (without any request)
    # (to query the wiki again, call `reset_wiki_cache!` before)
    def reset!
      boot
      reset_all_scrapped_data!
    end

    # table: name of the cargo table to query again (ex: 'Skills'), or nil for all tables
    def reset_wiki_cache!(table = nil)
      if table
        @wiki_cache&.delete_if { |key, _| key.first == table }
      else
        @wiki_cache = nil
      end
    end

    def scrap_everything
      log_and_launch(:scrap_units)
      log_and_launch(:scrap_unit_stats)
      log_and_launch(:scrap_unit_skills)
      log_and_launch(:scrap_skills)
      log_and_launch(:scrap_sacred_seal_costs)
      log_and_launch(:scrap_duo_heroes)
      # log_and_launch(:scrap_resplendent_heroes) # available in unit properties
      log_and_launch(:scrap_chosen_heroes)
      log_and_launch(:scrap_emblem_heroes)
      log_and_launch(:scrap_harmonized_heroes)
      log_and_launch(:scrap_legendary_heroes)
      log_and_launch(:scrap_mythic_heroes)
      log_and_launch(:scrap_generic_summon_pool)
      log_and_launch(:scrap_special_summon_pool)
      log_and_launch(:scrap_divine_codes)
      log_and_launch(:scrap_banner_focuses)
      log_and_launch(:scrap_summoning_events)
      log_and_launch(:scrap_distributions)
      log_and_launch(:scrap_version_updates)
      log_and_launch(:scrap_weapon_upgrades)

      # must be scrapped after units & skills
      log_and_launch(:scrap_all_images)

      nil
    end

    def inspect
      "<#{self.class} @now=#{now}>"
    end

    private

    def boot
      @errors = empty_errors
    end

    # the images & divine codes are not reset (not altered by the fill methods)
    def reset_all_scrapped_data!
      reset_all_banners!
      reset_all_chosen_heroes!
      reset_all_distributions!
      reset_all_duo_heroes!
      reset_all_emblem_heroes!
      reset_all_harmonized_heroes!
      reset_all_legendary_heroes!
      reset_all_mythic_heroes!
      reset_all_resplendent_heroes!
      reset_all_sacred_seal_costs!
      reset_all_skills!
      reset_all_unit_skills!
      reset_all_unit_stats!
      reset_all_units!
      reset_all_version_updates!
      reset_all_weapon_upgrades!
      reset_generic_summon_pool!
      reset_special_summon_pool!
    end

    def empty_errors
      Hash.new { |h, k| h[k] = [] }
    end

    def retry_wiki_error?(error)
      if error.message.include?('unexpected HTTP response (503)')
        logger.error '--- unexpected HTTP response (503) : retrying in a few'
        sleep 2
        return true
      end

      if error.message.include?('unexpected HTTP response (522)')
        logger.error '--- unexpected HTTP response (522) : retrying in a few'
        sleep 2
        return true
      end

      if error.message.include?('ratelimited')
        logger.error '--- rate limit exceeded : going to sleep'
        sleep 5
        return true
      end

      false
    end

    # responses are cached (cf. `reset!` & `reset_wiki_cache!`)
    # a deep copy is returned, so the fill methods never alter the cached responses
    def retrieve_all_pages(table, fields, limit: BATCH_SIZE, cycle_limit: nil)
      @wiki_cache ||= {}
      key = [table, fields, limit, cycle_limit]
      @wiki_cache[key] ||= query_all_pages(table, fields, limit:, cycle_limit:)
      Marshal.load(Marshal.dump(@wiki_cache[key]))
    end

    def query_all_pages(table, fields, limit:, cycle_limit:)
      pages = []
      offset = 0
      cycle = 1
      loop do
        response =
          begin
            logger.warn %{-- querying table "#{table}" (with limit: #{limit}, offset: #{offset})}
            client.action(
              :cargoquery,
              tables: table,
              fields: fields.join(','),
              offset:,
              limit:,
            )
          rescue MediawikiApi::ApiError, MediawikiApi::HttpError => e
            raise e unless retry_wiki_error?(e)

            retry
          end
        # logger.warn "--- number of results : #{response.data.size}"
        break if response.data.empty?

        pages += response.data.map { |d| d['title'] }
        break if response.data.size < limit

        offset += limit
        cycle += 1
        break if cycle_limit && cycle_limit < cycle

        sleep 5 # try to avoid rate limits
      end
      pages
    end
  end
end
