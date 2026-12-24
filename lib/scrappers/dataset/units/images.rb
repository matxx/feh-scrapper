# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module Images
        def fill_units_with_images
          all_units.each do |unit|
            f_unit = fandom_unit(unit)

            unit[:image_url_for_portrait] = fandom.image_url(fandom.unit_img_thumbnail(f_unit))

            unit[:image_url_for_art_a] = fandom.image_url(fandom.unit_img_art_a(f_unit))
            unit[:image_url_for_art_b] = fandom.image_url(fandom.unit_img_art_b(f_unit))
            unit[:image_url_for_art_c] = fandom.image_url(fandom.unit_img_art_c(f_unit))
            unit[:image_url_for_art_d] = fandom.image_url(fandom.unit_img_art_d(f_unit))
            if unit[:properties].include?('resplendent')
              unit[:image_url_for_art_resp_a] = fandom.image_url(fandom.unit_img_art_resp_a(f_unit))
              unit[:image_url_for_art_resp_b] = fandom.image_url(fandom.unit_img_art_resp_b(f_unit))
              unit[:image_url_for_art_resp_c] = fandom.image_url(fandom.unit_img_art_resp_c(f_unit))
              unit[:image_url_for_art_resp_d] = fandom.image_url(fandom.unit_img_art_resp_d(f_unit))
            end

            if unit[:properties].include?('chosen')
              unit[:image_url_for_icon_chosen] = fandom.image_url(fandom.unit_img_icon_chosen(f_unit))
            end
            if unit[:properties].include?('legendary')
              unit[:image_url_for_icon_legendary] = fandom.image_url(fandom.unit_img_icon_legendary(f_unit))
            end
            if unit[:properties].include?('mythic')
              unit[:image_url_for_icon_mythic] = fandom.image_url(fandom.unit_img_icon_mythic(f_unit))
            end
          end

          nil
        end
      end
    end
  end
end
