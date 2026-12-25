# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module DuelScores
        def fill_units_with_duo_duel_scores
          feh_assets.all_duo_heroes.each do |hero|
            unit = all_units_by_pagename[hero['Page']]
            next (errors[:unknown_duo_hero] << hero['Page']) if unit.nil?

            unit[:duel_score] = hero['Duel'].to_i
          end

          nil
        end

        def fill_units_with_chosen_duel_scores
          feh_assets.all_chosen_heroes.each do |hero|
            unit = all_units_by_pagename[hero['Page']]
            next (errors[:unknown_chosen_hero] << hero['Page']) if unit.nil?

            score = hero['Clash'].to_i
            next if score.zero?

            unit[:clash_score] = score
          end

          nil
        end

        def fill_units_with_legendary_duel_scores
          feh_assets.all_legendary_heroes.each do |hero|
            unit = all_units_by_pagename[hero['Page']]
            next (errors[:unknown_legendary_hero] << hero['Page']) if unit.nil?

            score = hero['Duel'].to_i
            next if score.zero?

            unit[:duel_score] = score
          end

          nil
        end
      end
    end
  end
end
