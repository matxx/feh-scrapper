# frozen_string_literal: true

require 'json'

require 'scrappers/base'

module Scrappers
  # Refines & remixes of each version update, from db/updates.json
  # (cf. the "update-refines-and-remixes" Claude skill):
  #   { version, date, refines: [{ unit, weapon, new }], remixes: [{ unit, skills }] }
  # - refines: the weapons refined by the update, and the new character-specific weapons (`new: true`)
  # - remixes: the skills (not weapons) added to Legendary/Mythic/Emblem Heroes
  # - inheritables: [{ skill, new }], the inheritable skills added (`new: true`) or refined by the update (2.0 only)
  class Updates < Base
    FILE = File.expand_path('../../db/updates.json', __dir__)

    # sorted by version
    attr_reader :all_updates

    def initialize(*)
      reset!

      super
    end

    def reset!
      @all_updates = JSON.parse(File.read(FILE)).sort_by { |update| update['version'].split('.').map(&:to_i) }
      @remix_dates = nil

      nil
    end

    # date of the version in which a skill (not a weapon) was added to a unit by a remix, or nil
    # unit: full name ("Name: Title"), skill: name
    def remix_date(unit, skill)
      @remix_dates ||= first_remix_dates
      @remix_dates[[unit, skill]]
    end

    # update in which a unit got remixed at the given date, or nil
    def remix_update(unit, date)
      all_updates.find do |update|
        update['date'] == date && update.fetch('remixes', []).any? { |remix| remix['unit'] == unit }
      end
    end

    private

    # { [unit, skill name] => date of its first update }
    def first_remix_dates
      all_updates.each_with_object({}) do |update, res|
        update.fetch('remixes', []).each do |remix|
          remix['skills'].each { |name| res[[remix['unit'], name]] ||= update['date'] }
        end
      end
    end
  end
end
