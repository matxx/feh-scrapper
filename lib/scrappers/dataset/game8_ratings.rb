# frozen_string_literal: true

require 'active_support/core_ext/enumerable'

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    # matches the units/skills from game8 with the ones from fandom
    # (by name, the game8 names being sometimes slightly different)
    class Game8Ratings < Collection
      attr_reader(
        :all_skills,
        :all_skills_by_id,
        :all_seals,
        :all_seals_by_id,
        :all_units,
        :all_units_by_id,
      )

      def initialize(*)
        super

        @all_skills = []
        @all_skills_by_id = {}
        @all_seals = []
        @all_seals_by_id = {}
        @all_units = []
        @all_units_by_id = {}
      end

      # must be launched after the skills relevance can be computed (cf. `Skills#relevant_skill?`)
      def retrieve_game8_ratings
        log_and_launch(:retrieve_game8_unit_ratings)
        log_and_launch(:retrieve_game8_skill_ratings)

        @all_units_by_id = all_units.index_by { |s| s[:id] }
        @all_skills_by_id = all_skills.index_by { |s| s[:id] }
        @all_seals_by_id = all_seals.index_by { |s| s[:id] }

        nil
      end

      # game8 => fandom
      CATEGORY_GAME8_TO_FANDOM = {
        'skills_weapon' => 'weapon',
        'skills_assist' => 'assist',
        'skills_special' => 'special',
        'skills_a' => 'passivea',
        'skills_b' => 'passiveb',
        'skills_c' => 'passivec',
        # 'skills_s' => 'sacredseal',
        'skills_x' => 'passivex',
      }.freeze

      # game8 => fandom
      SKILL_NAME_SUBSTITUTIONS = {
        'Believe in Love？' => 'Believe in Love?',
        'Dark Spikes T' => 'Dark Spikes Τ',
        'Distant Counter (D)' => 'Dist. Counter (D)',
        'Distant Counter (M)' => 'Dist. Counter (M)',
        'Firesweep Sword' => 'Firesweep S',
        'Firesweep Sword+' => 'Firesweep S+',
        'Firesweep Lance+' => 'Firesweep L+',
        'In the Fold+' => 'In The Fold+',
        'Light is Time' => 'Light Is Time',
        'Lucrative Bow' => 'Gainful Bow',
        'Lucrative Bow+' => 'Gainful Bow+',
        'Oðr of Creation' => 'Óðr of Creation',
        'Pulse Up：Blades' => 'Pulse Up: Blades',
        'Pulse Up：Ploy' => 'Pulse Up: Ploy',
        'Pulse On：Blades' => 'Pulse On: Blades',
        'Preempt：Ploy' => 'Preempt: Ploy',
        'Red Tome Valor 1' => 'R Tome Valor 1',
        'Red Tome Valor 2' => 'R Tome Valor 2',
        'Red Tome Valor 3' => 'R Tome Valor 3',
        'Time is Light' => 'Time Is Light',
        'Yearling (Armored)' => 'Yearling (Arm.)',
        'Full Light ＆ Dark' => 'Full Light & Dark',
        'Blood ＆ Thunder' => 'Blood & Thunder',
        'A/R Crux：Ploy' => 'A/R Crux: Ploy',
        'S/D Crux：Ploy' => 'S/D Crux: Ploy',
        'S/R Crux：Ploy' => 'S/R Crux: Ploy',
        'A/R Crux：Con' => 'A/R Crux: Con',
        'S/D Crux：Con' => 'S/D Crux: Con',
        'S/R Crux：Con' => 'S/R Crux: Con',
        'The Plan：Part II' => 'The Plan: Part II',
      }.freeze

      GAME8_SKILLS_TO_IGNORE = [
        # Kiran weapon
        'Dire Breidablik',
        # game8 has only one page for Falchion
        # but there are 3 versions of it
        'Falchion',
        # ennemy skills
        'Élivágar',
        'Hel Scythe',
        'Gjallarhorn',
        'Kvasir',
        'Valaskjálf',
        'Vengeful God',
      ].freeze

      def retrieve_game8_skill_ratings
        f_skills_by_cat = skills.relevant_skills_without_refine.group_by { |s| s[:category] }
        f_skill_by_cat_and_name =
          f_skills_by_cat.transform_values { |list| list.index_by { |s| skills.asset_skill(s)['Name'] } }
        f_seals_by_name = skills.all_seals.index_by { |s| skills.asset_skill(s)['Name'] }

        missing_categories = CATEGORY_GAME8_TO_FANDOM.values - f_skill_by_cat_and_name.keys
        errors[:missing_categories] << missing_categories if missing_categories.any?

        game8.all_skills.each do |g_skill|
          next if GAME8_SKILLS_TO_IGNORE.include?(g_skill['game8_name'])

          skill_by_name =
            if g_skill['category'] == game8.class::SKILLS_S
              f_seals_by_name
            else
              f_skill_by_cat_and_name[CATEGORY_GAME8_TO_FANDOM[g_skill['category']]]
            end

          skill_name = g_skill['game8_name']
          skill_name = SKILL_NAME_SUBSTITUTIONS[skill_name] if SKILL_NAME_SUBSTITUTIONS.key?(skill_name)

          # need to match those by wikiname because of same name
          case skill_name
          when 'Missiletainn (sword)'
            next store_skill(skill_id_bis('Missiletainn sword'), g_skill)
          when 'Missiletainn (tome)'
            next store_skill(skill_id_bis('Missiletainn tome'), g_skill)
          end

          next if skill_by_name.nil? # error reported with :missing_categories

          f_skill = skill_by_name[skill_name]
          next store_skill(f_skill[:id], g_skill) if f_skill

          # logger.debug("skill not found : #{skill_name}")
          # logger.debug(g_skill.inspect)
          # logger.debug(skill_by_name.keys.inspect)

          true_skill_name, distance = skill_by_name.map { |name, _| [name, lev(name, skill_name)] }.min_by(&:last)
          if distance < 5
            errors[:skill_approximations] << {
              cat: g_skill['category'],
              game8: g_skill['game8_name'],
              fandom: true_skill_name,
            }
          else
            errors[:fandom_skill_not_found] << {
              cat: g_skill['category'],
              game8: g_skill['game8_name'],
            }
            next
          end

          store_skill(skill_by_name[true_skill_name][:id], g_skill)
        end

        nil
      end

      # game8 => fandom
      UNIT_NAME_SUBSTITUTIONS = {
        "Caineghis: Gallia's Lion-King" => "Caineghis: Gallia's Lion King",
        'Corrin (F): Nightfall Ninja Act' => 'Corrin: Nightfall Ninja Act',
        'Corrin (M): Daylight Ninja Act' => 'Corrin: Daylight Ninja Act',
        'Corrin : Enjoying Tradition' => 'Corrin: Enjoying Tradition',
        'Dimitri: Sky Blue Lion' => 'Dimitri: Sky-Blue Lion',
        'Fiora: Defrosted Illian' => 'Fiora: Defrosted Ilian',
        "Hilda: Deer's Two Piece" => "Hilda: Deer's Two-Piece",
        'Leila: Rose Amid Fangs' => 'Leila: Rose amid Fangs',
        'Rennac: Rich Merchant' => 'Rennac: Rich "Merchant"',
        'Tharja: Normal Girl' => 'Tharja: "Normal Girl"',
        "Excellus: Conqueror's Wile" => 'Excellus: Conqueror’s Wile',
      }.freeze

      def retrieve_game8_unit_ratings
        unit_names = feh_assets.all_units_by_pagename.keys

        game8.all_units.each do |g_unit|
          g_full_name = "#{g_unit['name']}: #{g_unit['title']}"

          unit_name = g_full_name
          next if unit_name == 'Kiran: Hero Summoner'

          next store_unit(unit_id(unit_name), g_unit) if unit_names.include?(unit_name)

          if UNIT_NAME_SUBSTITUTIONS.key?(unit_name)
            unit_name = UNIT_NAME_SUBSTITUTIONS[unit_name]
            next store_unit(unit_id(unit_name), g_unit) if unit_names.include?(unit_name)

            errors[:invalid_unit_name_substitution] << [unit_name, g_unit]
          end

          true_unit_name, distance = unit_names.map { |name| [name, lev(name, unit_name)] }.min_by(&:last)
          if distance < 5
            errors[:unit_approximations] << { game8: g_full_name, fandom: true_unit_name }
          else
            errors[:fandom_unit_not_found] << g_full_name
            next
          end

          store_unit(unit_id(true_unit_name), g_unit)
        end

        nil
      end

      def export_game8_skill_ratings
        export_files(
          'skills-ratings-game8.json' => -> { exclude_game8_keys(all_skills + all_seals) },
        )
      end

      def export_game8_seal_ratings
        export_files(
          'seals-ratings-game8.json' => -> { exclude_game8_keys(all_seals) },
        )
      end

      def export_game8_unit_ratings
        export_files(
          'units-ratings-game8.json' => -> { exclude_game8_keys(all_units) },
        )
      end

      def exclude_game8_keys(items)
        items.map { |item| item.except(:game8_id, :game8_name) }
      end

      private

      # https://stackoverflow.com/a/50891978
      def lev(string1, string2, memo = {})
        return memo[[string1, string2]] if memo[[string1, string2]]
        return string2.size if string1.empty?
        return string1.size if string2.empty?

        min = [
          lev(string1.chop, string2, memo) + 1,
          lev(string1, string2.chop, memo) + 1,
          lev(string1.chop, string2.chop, memo) + (string1[-1] == string2[-1] ? 0 : 1),
        ].min
        memo[[string1, string2]] = min
        min
      end

      def skill_id_bis(name)
        feh_assets.all_skills_by_wikiname[name]['TagID']
      end

      def store_skill(id, g_skill, with_rating: true)
        res = {
          id:,
          game8_id: g_skill['game8_id'],
          game8_name: g_skill['game8_name'],
        }
        if with_rating
          if g_skill.key?('game8_rating')
            res.merge!(
              game8_rating: g_skill['game8_rating'] == '-' ? nil : g_skill['game8_rating'],
            )
          end
          res.merge!(
            g_skill.slice(
              'game8_grade',
            ),
          )
        end

        if g_skill['category'] == game8.class::SKILLS_S
          all_seals << res
        else
          all_skills << res
        end
      end

      def unit_id(name)
        feh_assets.all_units_by_pagename[name]['TagID']
      end

      def store_unit(id, g_unit)
        all_units << {
          id:,
          game8_id: g_unit['game8_id'],
          game8_name: g_unit['game8_name'],
        }.merge(
          game8_rating: g_unit['game8_rating'] == '-' ? nil : g_unit['game8_rating'],
        ).merge(
          g_unit.slice(
            'recommended_boon',
            'recommended_bane',
            'recommended_plus10',
          ),
        )
      end
    end
  end
end
