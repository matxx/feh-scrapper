# frozen_string_literal: true

require 'open-uri'

module Scrappers
  class S3 < Base
    attr_reader :now, :logger, :all_seals_by_id, :all_skills_by_id

    BASE_URL = 'https://data.feh-peeler.com/commits'

    def initialize(level: Logger::ERROR)
      @now = Time.now

      @logger = Logger.new($stdout)
      logger.level = level

      boot

      super
    end

    def reset!
      boot
    end

    def handle_everything
      log_and_launch(:fetch_everything)

      nil
    end

    def fetch_everything
      # log_and_launch(:fetch_seals)
      log_and_launch(:fetch_skills)

      nil
    end

    def commit_hash
      @commit_hash ||= fetch_json("#{BASE_URL}/latest.json").fetch('commit_hash')
    end

    def fetch_seals
      @all_seals = fetch_json("#{dir}/seals.json")
      @all_seals_by_id = @all_seals.index_by { |s| s['id'] }

      nil
    end

    def fetch_skills
      @all_skills = fetch_json("#{dir}/skills.json")
      @all_skills_by_id = @all_skills.index_by { |s| s['id'] }

      nil
    end

    def inspect
      "<#{self.class} @now=#{now}>"
    end

    private

    def dir
      "#{BASE_URL}/#{commit_hash}"
    end

    def fetch_json(url)
      raw = URI.parse(url).open.read
      JSON.parse(raw)
    end

    def boot
      @commit_hash = nil
      @all_seals = nil
      @all_seals_by_id = nil
      @all_skills = nil
      @all_skills_by_id = nil
    end
  end
end
