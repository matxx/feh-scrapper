# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module Images
        def fill_skills_with_images
          all_skills.each do |skill|
            skill[:image_url] = fandom.image_url(fandom.skill_icon(fandom_skill(skill)))
          end

          nil
        end

        def fill_seals_with_images
          all_seals.each do |seal|
            seal[:image_url] = fandom.image_url(fandom.skill_icon(fandom_skill(seal)))
          end

          nil
        end
      end
    end
  end
end
