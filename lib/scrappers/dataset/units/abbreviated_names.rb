# frozen_string_literal: true

require 'scrappers/dataset/collection'

require 'active_support/concern'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module AbbreviatedNames
        extend ActiveSupport::Concern

        included do
          const_set(
            :NAMES_OF_CHARACTERS_WITH_BOTH_GENDERS,
            [
              'Alear',
              'Byleth',
              'Corrin',
              'Eshmel',
              'Grima',
              'Kana',
              'Kris',
              'Morgan',
              'Robin',
              'Shez',
            ].freeze,
          )

          const_set(
            :ABBREVIATED_NAME,
            {
              const_get(:INT_ID_ANNIVERSARY_MARTH) => '35!Marth',
              # const_get(:INT_ID_D_ELINCIA) => 'D!Elincia',
              # const_get(:INT_ID_D_SIGURD) => 'D!Sigurd',

              const_get(:INT_ID_CAMILLA_ADRIFT) => 'Ad!Camilla',
              const_get(:INT_ID_CORRIN_M_ADRIFT) => 'Ad!Corrin(M)',
              const_get(:INT_ID_CORRIN_F_ADRIFT) => 'Ad!Corrin(F)',
            }.freeze,
          )

          const_set(
            :NAME_ABBREVIATIONS,
            {
              'Black Knight' => 'BK',
            }.freeze,
          )

          const_set(
            :ABBREVIATED_NAME_SUFFIXES,
            {
              const_get(:INT_ID_EIRIKA_TOME) => 'Tome',
              const_get(:INT_ID_CHROM_CAV) => 'Cav',
              const_get(:INT_ID_REINHARDT_SWORD) => 'Sword',
              const_get(:INT_ID_OLWEN_GREEN) => 'Green',
              const_get(:INT_ID_HINOKA_BOW) => 'Bow',
              const_get(:INT_ID_NINO_FLYING) => 'Fly',
              const_get(:INT_ID_OLIVIA_FLYING) => 'Fly',

              const_get(:INT_ID_MARTH_FE13) => 'FE13',
              const_get(:INT_ID_ANNA_FE13) => 'FE13',
              const_get(:INT_ID_SELENA_FE8) => 'FE8',
              # const_get(:INT_ID_HILDA_FE16) => 'FE16',
              const_get(:INT_ID_HILDA_FE4) => 'FE4',
              # const_get(:INT_ID_ARTHUR_FE14) => 'FE14',
              const_get(:INT_ID_ARTHUR_FE4) => 'FE4',

              const_get(:INT_ID_CATRIA_SOV) => 'SoV',
              const_get(:INT_ID_PALLA_SOV) => 'SoV',
              const_get(:INT_ID_EST_SOV) => 'SoV',

              const_get(:INT_ID_SEIDR_MYTHIC) => 'D', # Defense
            }.freeze,
          )

          def abbreviated_name(unit)
            return self.class::ABBREVIATED_NAME[unit[:int_id]] if self.class::ABBREVIATED_NAME.key?(unit[:int_id])

            f_unit = fandom_unit(unit)
            name = f_unit['Name']
            name = self.class::NAME_ABBREVIATIONS[name] || name

            # suffixes

            if self.class::NAMES_OF_CHARACTERS_WITH_BOTH_GENDERS.include?(f_unit['Name'])
              name = "#{name}(M)" if f_unit['Gender'].start_with?('M')
              name = "#{name}(F)" if f_unit['Gender'].start_with?('F')
            end

            name = "#{name}(A)" if self.class::INT_IDS_OF_ADULTS.include?(unit[:int_id])
            name = "#{name}(Y)" if self.class::INT_IDS_OF_YOUNGS.include?(unit[:int_id])

            if self.class::ABBREVIATED_NAME_SUFFIXES.key?(unit[:int_id])
              name = "#{name}(#{self.class::ABBREVIATED_NAME_SUFFIXES[unit[:int_id]]})"
            end

            # prefixes

            ## traits

            name = "Ai!#{name}" if unit[:properties].include?('aided')
            name = "As!#{name}" if unit[:properties].include?('ascended')
            name = "At!#{name}" if unit[:properties].include?('attuned')
            name = "E!#{name}" if unit[:properties].include?('emblem')
            name = "R!#{name}" if unit[:properties].include?('rearmed')
            name = "Et!#{name}" if unit[:properties].include?('entwined')
            name = "Vi!#{name}" if unit[:properties].include?('vista')

            name = "B!#{name}" if unit[:properties].include?('brave')
            name = "F!#{name}" if unit[:properties].include?('fallen')

            name = "C!#{name}" if unit[:properties].include?('chosen')
            name = "L!#{name}" if unit[:properties].include?('legendary')
            name = "M!#{name}" if unit[:properties].include?('mythic')

            ## seasonals

            case unit[:theme]
            ### recurring
            when self.class::THEME_NEW_YEAR
              return "NY!#{name}"
            when self.class::THEME_DESERT
              return "De!#{name}"
            when self.class::THEME_ILIA
              return "I!#{name}"
            when self.class::THEME_DOD
              return "V!#{name}"
            when self.class::THEME_SPRING
              return "Sp!#{name}"
            when self.class::THEME_KIDS
              return "Y!#{name}"
            when self.class::THEME_WEDDING
              return "Gr!#{name}" if f_unit['Gender'].start_with?('M')
              return "Br!#{name}" if f_unit['Gender'].start_with?('F')

              return "We!#{name}"
            when self.class::THEME_SUMMER
              return "Su!#{name}"
            when self.class::THEME_CHEERLEADER
              return "Che!#{name}"
            when self.class::THEME_HALLOWEEN
              return "H!#{name}"
            when self.class::THEME_NINJAS
              return "N!#{name}"
            when self.class::THEME_WINTER
              return "W!#{name}"
            ### other
            when self.class::THEME_DANCE
              return "Da!#{name}"
            when self.class::THEME_HOSHIDAN_SUMMER
              return "HSu!#{name}"
            when self.class::THEME_HOSTILE_SPRING
              return "HSp!#{name}"
            when self.class::THEME_PICNIC
              return "Pic!#{name}"
            when self.class::THEME_PIRATES
              return "P!#{name}"
            when self.class::THEME_TEA
              return "T!#{name}"
            when self.class::THEME_THIEVES
              return "Th!#{name}"
            when self.class::THEME_S12
              return "S12!#{name}"
            when self.class::THEME_NATIONS
              return "FT!#{name}" if f_unit['ReleaseDate']&.start_with?('2022') # Fire Tribe
              return "WT!#{name}" if f_unit['ReleaseDate']&.start_with?('2023') # Wind Tribe
              return "IT!#{name}" if f_unit['ReleaseDate']&.start_with?('2024') # Ice Tribe
              return "Fe!#{name}" if f_unit['ReleaseDate']&.start_with?('2025') # Ferox
              return "Sa!#{name}" if f_unit['ReleaseDate']&.start_with?('2026') # Sacae
            end

            return "D!#{name}" if unit[:properties].include?('duo')
            return "H!#{name}" if unit[:properties].include?('harmonized')

            name
          end
        end
      end
    end
  end
end
