# frozen_string_literal: true

module Scrappers
  module Fandoms
    module UnitSkills
      attr_reader(
        :all_unit_skills,
        :all_unit_skills_by_unit_wikiname,
        :all_unit_skills_by_skill_name,
      )

      def reset_all_unit_skills!
        @all_unit_skills = nil
        @all_unit_skills_by_unit_wikiname = nil
        @all_unit_skills_by_skill_wikiname = nil
        @all_unit_skills_by_skill_name = nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/UnitSkills
      def scrap_unit_skills
        return if all_unit_skills

        fields = [
          '_pageName=Page',
          'WikiName',
          'skill',
          'skillPos',
          'defaultRarity',
          'unlockRarity',
          'additionDate',
        ]
        @all_unit_skills = retrieve_all_pages('UnitSkills', fields)
        @all_unit_skills_by_unit_wikiname = all_unit_skills.group_by { |x| x['WikiName'] }
        @all_unit_skills_by_skill_name = all_unit_skills.group_by { |x| x['skill'] }

        nil
      end
    end
  end
end
