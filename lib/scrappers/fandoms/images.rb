# frozen_string_literal: true

module Scrappers
  module Fandoms
    module Images
      attr_reader :all_images_by_pagename

      # possible errors when retrieving too much images at a time :
      # - with limit 500 :
      # `unexpected HTTP response (414) (MediawikiApi::HttpError)`
      # - with limit 100 :
      # `Too many values supplied for parameter "titles". The limit is 50. (toomanyvalues) (MediawikiApi::ApiError)`
      MAX_TITLES_SIZE = 50

      def reset_all_images_by_pagename!
        @all_images_by_pagename = nil
      end

      def scrap_all_images
        return if all_images_by_pagename

        @all_images_by_pagename = {}
        pages_to_retrieve = []

        # unit portraits
        pages_to_retrieve += all_units.flat_map do |unit|
          list = [
            unit_img_thumbnail(unit),
            unit_img_art_a(unit),
            unit_img_art_b(unit),
            unit_img_art_c(unit),
            unit_img_art_d(unit),
          ]
          next list unless unit['Properties']&.include?('resplendent')

          list + [
            unit_img_art_resp_a(unit),
            unit_img_art_resp_b(unit),
            unit_img_art_resp_c(unit),
            unit_img_art_resp_d(unit),
          ]
        end

        # chosen unit icons
        pages_to_retrieve +=
          ['Fire', 'Water', 'Wind', 'Earth']
          .map { |element| "File:Chosen Effect #{element}.png" }

        # legendary unit icons
        pages_to_retrieve +=
          ['Fire', 'Water', 'Wind', 'Earth']
          .map { |element| "File:Legendary Effect #{element}.png" }

        # mythic unit icons
        pages_to_retrieve +=
          ['Light', 'Dark', 'Astra', 'Anima']
          .product(['', ' 02', ' 03'])
          .flat_map { |element, suffix| "File:Mythic Effect #{element}#{suffix}.png" }

        # skill & seal icons
        # (the seals available as skills have the same icon as the skill)
        pages_to_retrieve += all_skills.map { |skill| skill_icon(skill) }

        retrieve_images(pages_to_retrieve.uniq)

        nil
      end

      # nil when the image does not exist
      def image_url(title)
        all_images_by_pagename[title]
      end

      # titles of the images on the wiki

      def unit_img_thumbnail(unit)
        "File:#{unit['WikiName']} Face FC.webp"
      end

      def unit_img_art_a(unit)
        "File:#{unit['WikiName']} Face.webp"
      end

      def unit_img_art_b(unit)
        "File:#{unit['WikiName']} BtlFace.webp"
      end

      def unit_img_art_c(unit)
        "File:#{unit['WikiName']} BtlFace C.webp"
      end

      def unit_img_art_d(unit)
        "File:#{unit['WikiName']} BtlFace D.webp"
      end

      def unit_img_art_resp_a(unit)
        "File:#{unit['WikiName']} Resplendent Face.webp"
      end

      def unit_img_art_resp_b(unit)
        "File:#{unit['WikiName']} Resplendent BtlFace.webp"
      end

      def unit_img_art_resp_c(unit)
        "File:#{unit['WikiName']} Resplendent BtlFace C.webp"
      end

      def unit_img_art_resp_d(unit)
        "File:#{unit['WikiName']} Resplendent BtlFace D.webp"
      end

      def unit_img_icon_chosen(unit)
        chosen = all_chosen_heroes_by_pagename[unit['Page']]
        element = chosen['ChosenEffect']
        "File:Chosen Effect #{element}.png"
      end

      def unit_img_icon_legendary(unit)
        legend = all_legendary_heroes_by_pagename[unit['Page']]
        element = legend['LegendaryEffect']
        "File:Legendary Effect #{element}.png"
      end

      def unit_img_icon_mythic(unit)
        mythic = all_mythic_heroes_by_pagename[unit['Page']]
        element = mythic['MythicEffect']
        suffix =
          if mythic['MythicEffect3'] != 'None'
            ' 03'
          elsif mythic['MythicEffect2'] != 'None'
            ' 02'
          else
            ''
          end
        "File:Mythic Effect #{element}#{suffix}.png"
      end

      def skill_icon(skill)
        "File:#{skill['Icon']}"
      end

      private

      def retrieve_images(pages_to_retrieve, limit = MAX_TITLES_SIZE)
        total = pages_to_retrieve.size
        offset = 0
        loop do
          titles = pages_to_retrieve[offset..offset + limit - 1]
          break if titles.nil? || titles.empty?

          response =
            begin
              logger.warn %{-- querying images (total: #{total}, with limit: #{limit}, offset: #{offset})}
              client.query(
                format: :json,
                prop: :imageinfo,
                iiprop: :url,
                titles:,
              )
            rescue MediawikiApi::ApiError, MediawikiApi::HttpError => e
              raise e unless retry_wiki_error?(e)

              retry
            end

          response.data['pages'].each_value do |data|
            next if data['imageinfo'].nil?

            all_images_by_pagename[data['title']] =
              data['imageinfo'][0]['url'].gsub(%r{https://static\.}, 'https://vignette.')
          end

          offset += limit
        end

        nil
      end
    end
  end
end
