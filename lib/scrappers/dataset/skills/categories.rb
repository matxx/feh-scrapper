# frozen_string_literal: true

require 'scrappers/fandom'
require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    # defined before the modules of `Skills`, which use them when loaded
    class Skills < Collection
      # categories
      ## from fandom
      SKILL_CAT_WEAPON = 'weapon'
      SKILL_CAT_SPECIAL = 'special'
      SKILL_CAT_PASSIVE_X = 'passivex'
      SKILL_CAT_SACRED_SEAL = Fandom::SKILL_CAT_SACRED_SEAL
      SKILL_CAT_CAPTAIN = Fandom::SKILL_CAT_CAPTAIN
      ## custom
      SKILL_CAT_DUO = 'duo'
      SKILL_CAT_HARMONIZED = 'harmonized'
      SKILL_CAT_EMBLEM = 'emblem'

      # move types
      MOVE_I = 'Infantry'
      MOVE_A = 'Armored'
      MOVE_C = 'Cavalry'
      MOVE_F = 'Flying'
      ALL_MOVES = [
        MOVE_I,
        MOVE_A,
        MOVE_C,
        MOVE_F,
      ].freeze
    end
  end
end
