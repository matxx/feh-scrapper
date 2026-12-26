# frozen_string_literal: true

module Scrappers
  module Fandoms
    module Skills
      # categories
      SKILL_CAT_SACRED_SEAL = 'sacredseal'
      SKILL_CAT_CAPTAIN = 'captain'

      attr_reader(
        :all_skills,
        :all_skills_by_tag_id,
      )

      def reset_all_skills!
        @all_skills = nil
        @all_skills_by_tag_id = nil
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
          # names of the page & image
          'GroupName',
          'WikiName',
          'Icon',
          # to match the skills of feh-assets-json
          'TagID',
          'Scategory',
        ]
        @all_skills = retrieve_all_pages('Skills', fields)
        # captain skills share their TagID with other skills
        skills_with_tag_id = all_skills.reject { |x| x['Scategory'] == SKILL_CAT_CAPTAIN }
        @all_skills_by_tag_id = skills_with_tag_id.index_by { |x| x['TagID'] }

        skills_with_same_wikiname = all_skills.group_by { |x| x['WikiName'] }.select { |_, v| v.size > 1 }
        errors[:skills_with_same_wikiname] = skills_with_same_wikiname.keys if skills_with_same_wikiname.any?

        skills_with_same_tag_id =
          skills_with_tag_id
          .group_by { |x| x['TagID'] }
          .select { |_, v| v.size > 1 }
        errors[:skills_with_same_tag_id] = skills_with_same_tag_id.keys if skills_with_same_tag_id.any?

        nil
      end
    end
  end
end
