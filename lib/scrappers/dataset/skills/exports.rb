# frozen_string_literal: true

require 'scrappers/dataset/collection'
require 'scrappers/dataset/skills/categories'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module Exports
        INVALID_WEAPONS_RESTRICTIONS = { can_use: [] }.freeze

        SKILLS_WITHOUT_OWNERS = {
          SKILL_CAT_WEAPON => {
            'Keen Gronnwolf' => {
              addition_date: '2017-12-02',
              release_date:  '2017-12-02',
              version:       '2.0',
            },
            'Slaying Spear' => {
              addition_date: '2018-09-14',
              release_date:  '2018-09-14',
              version:       '2.9',
            },
            'Atlas+' => {
              addition_date: '2020-03-31',
              release_date:  '2020-03-31',
              version:       '4.3',
            },
          },
        }.freeze

        KEYWORD_REGEX = /【([^】]*)】/

        # skills.json is sorted by the name of the skills (then by ID), the other files by ID
        def export_skills
          export_files(
            'skills.json' => -> { sort_by_name_then_id(skills_as_json, :name) },
            'skills-descriptions.json' => -> { sort_by_id(skill_descriptions_as_json) },
            'skills-availabilities.json' => -> { sort_by_id(skill_availabilities_as_json) },
          )
        end

        def export_skills_units
          export_files(
            'skills_units.json' => -> { sort_by_unit_id_then_skill_id(units_skills_as_json) },
          )
        end

        private

        # page title on the wiki (not escaped)
        def skill_page_title(f_skill)
          return "#{skill_name(f_skill)} (weapon)" if f_skill['WikiName'].include?('weapon')
          return skill_name(f_skill) if f_skill['Name'] == 'Falchion'
          # ex: "Missiletainn sword SKILL1" => "Missiletainn (sword)"
          return "Missiletainn (#{f_skill['WikiName'].split[1]})" if f_skill['Name'] == 'Missiletainn'

          sanitize_name(f_skill['GroupName'])
        end

        # Falchion has multiple versions with the same name
        # ex: "Falchion Mystery SKILL1" => "Falchion (Mystery)"
        def skill_name(f_skill)
          name = sanitize_name(f_skill['Name'])
          return name unless name == 'Falchion'

          suffix = f_skill['WikiName'].match(/\AFalchion ([^ ]+)/)[1]
          "#{name} (#{suffix})"
        end

        # owners of the duo/harmonized/emblem skills
        def custom_skill_owners(heroes, error_key)
          heroes.filter_map do |hero|
            owner = units.all_units_by_pagename[hero['Page']]
            next (errors[error_key] << hero['Page']) && nil if owner.nil?

            [hero, owner]
          end
        end

        def custom_skills_owners(suffix = nil)
          [
            [SKILL_CAT_DUO, feh_assets.all_duo_heroes, 'DuoSkill'],
            [SKILL_CAT_HARMONIZED, feh_assets.all_harmonized_heroes, 'HarmonizedSkill'],
            [SKILL_CAT_EMBLEM, feh_assets.all_emblem_heroes, 'Effect'],
          ].flat_map do |category, heroes, desc_key|
            error_key = [category, 'skill_without_owner', suffix].compact.join('_').to_sym
            custom_skill_owners(heroes, error_key).map do |hero, owner|
              [category, hero, owner, hero[desc_key]]
            end
          end
        end

        def skills_as_json
          (relevant_skills + relevant_seals).map { |skill| skill_as_json(skill) } +
            custom_skills_owners.map { |category, _hero, owner, _desc| custom_skill_as_json(category, owner) }
        end

        def custom_skill_as_json(category, owner)
          {
            id: custom_id(category, owner),
            game8_id: owner[:game8_id],
            fandom_id: escape_url_part(owner[:page]),
            name: sanitize_name(owner[:page]),
            category:,

            is_prf: true,
            tier: 1,

            # addition_date: owner['AdditionDate'],
            release_date:  units.asset_unit(owner)['ReleaseDate'],
            version:       owner[:version],
          }
        end

        def skill_as_json(skill)
          f_skill = asset_skill(skill)
          category = skill[:category]

          tier = skill[:tier]
          sp = f_skill['SP'].to_i unless category == SKILL_CAT_PASSIVE_X
          cd = f_skill['Cooldown'] == '-1' ? nil : f_skill['Cooldown'].to_i if category == SKILL_CAT_SPECIAL
          might = f_skill['Might'].presence&.to_i
          range = f_skill['UseRange'].presence&.to_i

          constants[:skills_max_tier] = tier if tier && constants[:skills_max_tier] < tier
          constants[:skills_max_sp] = sp if sp && constants[:skills_max_sp] < sp
          constants[:skills_max_cd] = cd if cd && constants[:skills_max_cd] < cd
          constants[:skills_max_might] = might if might && constants[:skills_max_might] < might
          constants[:skills_max_range] = range if range && constants[:skills_max_range] < range

          # filled from the previous export (manually verified)
          # (cf. `fill_skills_with_release_dates`)
          # addition_date = skill[:addition_date]
          release_date  = skill[:release_date]
          version       = skill[:version]

          first_owner_detail =
            skill[:owner_details]
            &.reject { |us| us['WikiName'].include?('ENEMY') }
            &.reject { |us| us['WikiName'].include?('Kiran') }
            &.reject { |us| us['additionDate'].blank? }
            &.min_by { |us| us['additionDate'] }
          if release_date.present?
            # dates already known
          elsif first_owner_detail
            unit = units.all_units_by_wikiname[first_owner_detail['WikiName']]
            if unit.nil?
              errors[:owner_not_found] << first_owner_detail['WikiName']
            else
              release_date  = first_owner_detail['additionDate']
              version       =
                if release_date == units.asset_unit(unit)['ReleaseDate']
                  unit[:version]
                else
                  version_for_date(release_date)
                end
            end
          elsif category != SKILL_CAT_SACRED_SEAL
            data =
              if f_skill['Name'].include?('Keen Blárwolf') || f_skill['Name'].include?('Keen Rauðrwolf')
                # 3 same tomes in 3 different colors
                # but only one got an owner (the green)
                # all wiki pages got created on 2017-11-17
                # but since green gets the owner dates
                # lets use those for all three
                SKILLS_WITHOUT_OWNERS[SKILL_CAT_WEAPON]['Keen Gronnwolf']
              elsif f_skill['Name'].include?('Armorsmasher') || f_skill['Name'].include?('Slaying Hammer')
                # 3 same weapons in 3 different colors
                # but only one got an owner (the lance/blue)
                # all wiki pages got created on 2017-11-17
                # but since lance/blue gets the owner dates
                # lets use those for all three
                SKILLS_WITHOUT_OWNERS[SKILL_CAT_WEAPON]['Slaying Spear']
              else
                SKILLS_WITHOUT_OWNERS.dig(category, f_skill['Name'])
              end
            if data.nil?
              errors[:no_owner] << { cat: category, wikiname: skill[:wikiname] }
            else
              # addition_date = data[:addition_date]
              release_date  = data[:release_date]
              version       = data[:version]
            end
          end

          name = skill_name(f_skill)

          errors[:missing_tier_on_skill] << name if tier.nil?

          # MONKEY PATCH: fandom "CanUseWeapon" are blank when they should not...
          weapons_restrictions = sanitize_weapon_restriction(f_skill)
          if weapons_restrictions == INVALID_WEAPONS_RESTRICTIONS && s3
            weapons_restrictions =
              if category == SKILL_CAT_SACRED_SEAL
                (
                  s3.all_skills_by_id[skill[:id]] ||
                  s3.all_skills_by_id[skill[:id].gsub(/\AS/, '')]
                )&.dig('restrictions', 'weapons')
              else
                s3.all_skills_by_id[skill[:id]]&.dig('restrictions', 'weapons')
              end
          end

          is_prf = f_skill['Exclusive'] == '1'

          errors[:missing_refine_image] << name if skill[:base_id].present? && skill[:image_url].blank?

          weapon_type = sanitize_weapon_type(f_skill)
          refine_kind = f_skill['RefinePath'].presence
          if refine_kind == 'skill2' && weapon_type != self.class::WEAPON_C_ST
            errors[:skill2_refine_on_non_staff] << skill[:wikiname]
          end

          fandom_id = skill_page_title(f_skill).tr('/', '_')

          res = {
            id: skill[:id],
            base_id: skill[:base_id],
            game8_id: skill[:game8_id],
            fandom_id: escape_url_part(fandom_id),

            name:,
            category:,
            weapon_type:,

            image_url: skill[:image_url],

            is_prf: true_or_nil(is_prf),
            is_arcane: true_or_nil(f_skill['Properties']&.include?('arcane')),
            sp:,
            tier:,
            range:,
            might:,

            has_refine: true_or_nil(skill[:refine_ids].present?),
            refines_max_sp: skill[:refine_ids]&.map { |id| asset_skill(all_skills_by_tag_id[id])['SP'].to_i }&.max,
            refine_kind:,

            cd:,
            eff: f_skill['WeaponEffectiveness'].presence&.split(','),

            restrictions: (
              if is_prf
                nil
              else
                {
                  moves: sanitize_move_restriction(f_skill),
                  weapons: weapons_restrictions,
                }
              end
            ),

            # addition_date:,
            release_date:,
            release_date_verified: skill[:release_date_verified],
            version:,
          }

          items_by_wikiname = category == SKILL_CAT_SACRED_SEAL ? all_seals_by_wikiname : all_skills_by_wikiname
          if skill[:upgrades_wikinames]
            upgrade_ids = skill[:upgrades_wikinames].filter_map do |wikiname|
              upgrade = items_by_wikiname[wikiname]
              if upgrade.nil?
                errors[:skills_upgrades_without_skill] << [skill[:wikiname], wikiname]
                next
              end

              upgrade[:id]
            end
            res[:upgrade_ids] = upgrade_ids.sort
          end
          if skill[:downgrades_wikinames]
            downgrade_ids = skill[:downgrades_wikinames].filter_map do |wikiname|
              downgrade = items_by_wikiname[wikiname]
              if downgrade.nil?
                errors[:skills_downgrades_without_skill] << [skill[:wikiname], wikiname]
                next
              end

              downgrade[:id]
            end
            res[:downgrade_ids] = downgrade_ids.sort
          end

          res.compact
        end

        def sanitize_move_restriction(f_skill, prefix = :skill)
          can_use = f_skill['CanUseMove'].split(/,[[:space:]]*/)
          can_use.uniq!

          errors[:"#{prefix}_with_unknown_move_restrictions"] << f_skill['WikiName'] if (can_use - ALL_MOVES).any?

          case can_use.length
          when 1, 2
            { can_use: }
          when 3
            { can_not_use: ALL_MOVES - can_use }
          when 4
            { none: true }
          else
            errors[:"#{prefix}_with_weird_move_restrictions"] << f_skill['WikiName']
            {}
          end
        end

        def skill_descriptions_as_json
          (relevant_skills + relevant_seals).map { |skill| skill_description_as_json(skill) }.compact +
            custom_skills_owners(:bis).map do |category, _hero, owner, desc|
              custom_skill_desc_as_json(custom_id(category, owner), desc)
            end
        end

        def skill_description_as_json(skill)
          full = sanitize_description(asset_skill(skill)['Description'])
          return if full.nil?

          parts = full.split('<br><br>【')
          base = parts[0].presence
          base_keywords = parts[1..].map { |l| "【#{l}" }.presence

          if (upgrade = feh_assets.all_weapon_upgrades_by_wikiname[skill[:wikiname]])
            base_desc = sanitize_description(upgrade['BaseDesc'])
            base_parts = base_desc.split('<br><br>【')
            base = base_parts[0].presence
            base_keywords = base_parts[1..].map { |l| "【#{l}" }.presence

            upgrade_d = sanitize_description(upgrade['AddedDesc'])
            upgrade_parts = upgrade_d.split('<br><br>【')
            upgrade_desc = upgrade_parts[0].presence
            upgrade_desc_keywords = upgrade_parts[1..].map { |l| "【#{l}" }.presence
          end

          constants[:keywords] += (base_keywords || []) + (upgrade_desc_keywords || [])
          check_description_keywords(
            skill[:wikiname],
            [full, base_desc, upgrade_d],
            (base_keywords || []) + (upgrade_desc_keywords || []),
          )

          {
            id: skill[:id],
            full:,
            base:,
            base_keywords:,
            upgrade: upgrade_desc,
            upgrade_keywords: upgrade_desc_keywords,
          }.compact
        end

        def custom_skill_desc_as_json(id, desc)
          full = sanitize_description(desc)
          parts = full.split('<br><br>【')
          base = parts[0].presence
          base_keywords = parts[1..].map { |l| "【#{l}" }.presence

          constants[:keywords] += base_keywords || []
          check_description_keywords(id, [full], base_keywords || [])

          {
            id:,
            full:,
            base:,
            base_keywords:,
          }.compact
        end

        # every keyword referenced in a description (ex: "Enables【Canto (２)】")
        # must have an exact match in the exported keywords
        # (ex: "【Canto (2)】..." would not match because of the full-width digit)
        def check_description_keywords(name, descriptions, keywords)
          keyword_names = keywords.filter_map { |keyword| keyword[/\A#{KEYWORD_REGEX}/o, 1] }
          referenced_names = descriptions.compact.flat_map { |desc| desc.scan(KEYWORD_REGEX).flatten }.uniq

          missing = referenced_names - keyword_names
          errors[:skills_with_unmatched_keywords] << [name, missing] if missing.any?
        end

        def sanitize_description(desc)
          return if desc.blank?

          desc
            .gsub('&quot;', '"')
            .gsub('&lt;', '<')
            .gsub('&gt;', '>')
            .gsub('&amp;', '&')
            # added my wiki staff to "format" the description...
            # (Dragon Ice/Flame, Nimble/Sturdy Beast)
            .gsub('<br>&nbsp;&nbsp;&nbsp;&nbsp;', ' ')
            # must be after `&amp;` transformer
            # used to make lists easier to see
            # ex : https://feheroes.fandom.com/wiki/C_Time_Traveler
            .gsub('&nbsp;', '')
        end

        def skill_availabilities_as_json
          relevant_skills.map { |skill| skill_availability_as_json(skill) } +
            custom_skills_owners(:ter).map do |category, _hero, owner, _desc|
              custom_skill_avail_as_json(custom_id(category, owner), owner)
            end
        end

        def custom_skill_avail_as_json(id, owner)
          {
            id:,
            owner_ids: [owner[:id]],
            is_in: obfuscate_keys(owner[:is_in]),
            self.class::OBFUSCATED_KEYS[:owner_lowest_rarity_when_obtained] =>
              obfuscate_keys(owner[:lowest_rarity].compact).presence,
            divine_codes: owner[:divine_codes].compact.presence,
          }.compact
        end

        def skill_availability_as_json(skill)
          owner_ids = []
          skill[:owner_details]&.each do |u|
            unit = units.all_units_by_wikiname[u['WikiName']]
            next (errors[:owner_not_found_bis] << u['WikiName']) if unit.nil?
            next unless units.relevant_unit?(unit)

            owner_ids << unit[:id]
          end

          {
            id: skill[:id],

            # (a missing ID must not make the sort raise)
            owner_ids: owner_ids.sort_by(&:to_s),
            required_slots: skill[:prefodder]&.transform_values { |n| [1, n].max },
            is_in: obfuscate_keys(skill[:is_in]),
            self.class::OBFUSCATED_KEYS[:owner_lowest_rarity_when_obtained] =>
              obfuscate_keys(skill[:owner_lowest_rarity_when_obtained].compact).presence,
            # self.class::OBFUSCATED_KEYS[:owner_lowest_rarity_for_inheritance] =>
            #   obfuscate_keys(skill[:owner_lowest_rarity_for_inheritance].compact).presence,
            divine_codes: skill[:divine_codes].compact.presence,
          }.compact
        end

        def units_skills_as_json
          feh_assets.all_unit_skills.map { |unit_skill| unit_skill_as_json(unit_skill) }.compact +
            custom_skills_owners(:forth).map do |category, _hero, owner, _desc|
              custom_unit_skill_as_json(owner[:id], custom_id(category, owner))
            end
        end

        def unit_skill_as_json(unit_skill)
          unit = units.all_units_by_wikiname[unit_skill['WikiName']]
          if unit.nil?
            errors[:unit_skill_without_unit] << unit_skill['WikiName']
            return
          end
          return unless units.relevant_unit?(unit)

          skill = get_skill_from_wikiname(unit_skill['skill'])
          if skill.nil?
            errors[:unit_skill_without_skill] << unit_skill['WikiName']
            return
          end
          return unless relevant_skill?(skill)

          # by default, `additionDate` is filled with the unit release date
          addition_date = unit_skill['additionDate'].presence
          release_date = units.asset_unit(unit)['ReleaseDate'].presence
          addition_date = nil if addition_date && addition_date.to_date == release_date&.to_date

          {
            unit_id: unit[:id],
            skill_id: skill[:id],
            default: unit_skill['defaultRarity'].to_i,
            unlock: unit_skill['unlockRarity'].to_i,
            addition_date:,
          }.compact
        end

        def custom_unit_skill_as_json(unit_id, skill_id)
          {
            unit_id:,
            skill_id:,
            default: 0,
            unlock: 1,
          }
        end
      end
    end
  end
end
