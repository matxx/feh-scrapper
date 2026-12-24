# frozen_string_literal: true

module Scrappers
  module Fandoms
    module Seals
      attr_reader :all_sacred_seal_costs

      def reset_all_sacred_seal_costs!
        @all_sacred_seal_costs = nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/SacredSealCosts
      # (the seals are added to the skills in `Scrappers::Dataset::Skills`)
      def scrap_sacred_seal_costs
        return if all_sacred_seal_costs

        fields = [
          'Skill',
          # 'BadgeColor',
          # 'BadgeCost',
          # 'GreatBadgeCost',
          # 'SacredCoinCost',
        ]
        @all_sacred_seal_costs = retrieve_all_pages('SacredSealCosts', fields)

        nil
      end
    end
  end
end
