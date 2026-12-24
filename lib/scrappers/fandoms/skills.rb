# frozen_string_literal: true

module Scrappers
  module Fandoms
    module Skills
      # categories
      SKILL_CAT_SACRED_SEAL = 'sacredseal'
      SKILL_CAT_CAPTAIN = 'captain'

      # as long as the skills are not matched by name (except for the seals)
      # there is no problem with those
      KNOW_SKILLS_WITH_SAME_NAME = [
        'Falchion',
        'Missiletainn',
        'Rallying Cry',
        'Umbra Burst',
      ].freeze

      attr_reader(
        :all_skills,
        :all_skills_by_wikiname,
      )

      def reset_all_skills!
        @all_skills = nil
        @all_skills_by_wikiname = nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/Skills
      # more details
      # https://feheroes.fandom.com/wiki/Template:Passive
      #
      # contains the seals which are not available as skills (category "sacredseal")
      # (the seals available as skills are only listed in the "SacredSealCosts" table)
      def scrap_skills
        return if all_skills

        fields = [
          'GroupName',
          'Name',
          'WikiName',
          'TagID',
          'Scategory',
          'UseRange',
          'Icon',
          'RefinePath', # atk|def|res|spd|skill1|skill2|skill1atk|skill2atk
          'Description',
          'Required',
          # 'Next',
          # 'PromotionRarity',
          # 'PromotionTier',
          'Exclusive',
          'SP',
          'CanUseMove',
          'CanUseWeapon',
          'Might',
          # 'StatModifiers',
          'Cooldown',
          'WeaponEffectiveness',
          # 'SkillBuildCost',
          'Properties',
        ]
        @all_skills = retrieve_all_pages('Skills', fields)
        @all_skills_by_wikiname = all_skills.index_by { |x| x['WikiName'] }

        skills_with_same_wikiname = all_skills.group_by { |x| x['WikiName'] }.select { |_, v| v.size > 1 }
        errors[:skills_with_same_wikiname] = skills_with_same_wikiname.keys if skills_with_same_wikiname.any?

        seals, skills = all_skills.partition { |x| x['Scategory'] == SKILL_CAT_SACRED_SEAL }

        skills_with_same_name =
          skills
          .reject { |x| x['RefinePath'].present? }
          .group_by { |x| x['Name'] }
          .select { |_, v| v.size > 1 }
        true_skills_with_same_name = skills_with_same_name.keys - KNOW_SKILLS_WITH_SAME_NAME
        errors[:skills_with_same_name] = true_skills_with_same_name if true_skills_with_same_name.any?

        seals_with_same_name =
          seals
          .group_by { |x| x['Name'] }
          .select { |_, v| v.size > 1 }
        errors[:seals_with_same_name] = seals_with_same_name.keys if seals_with_same_name.any?

        skills_with_same_tag_id =
          skills
          .reject { |x| x['Scategory'] == SKILL_CAT_CAPTAIN }
          .group_by { |x| x['TagID'] }
          .select { |_, v| v.size > 1 }
        errors[:skills_with_same_tag_id] = skills_with_same_tag_id.keys if skills_with_same_tag_id.any?

        nil
      end
    end
  end
end
