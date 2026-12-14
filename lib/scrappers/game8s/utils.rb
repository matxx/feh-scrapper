# frozen_string_literal: true

module Scrappers
  module Game8s
    module Utils
      # if sanitization needed
      # https://github.com/alexbalandi/kannadb_remaster/blob/main/linus/feh/poro/poroAccents.py

      def game8_url(id)
        "https://game8.co/games/fire-emblem-heroes/archives/#{id}"
      end

      # a real page is titled "<page name>｜Game8" (e.g. "Fire Boost 1｜Game8"),
      # Game8's generic pages (like its 404) are titled "Game8｜..."
      # and WAF challenges or CloudFront errors have no <title>
      # returns nil when the page looks right
      def game8_page_problem(html)
        title = html[%r{<title>([^<]*)</title>}, 1]&.strip
        return 'no <title>' if title.nil?
        return if title.end_with?('Game8') && !title.start_with?('Game8')

        "unexpected title : #{title}"
      end

      def extract_list(kind, html)
        dom = Nokogiri::HTML.parse(html)
        case kind
        when :skills_assist,
             :skills_special,
             :skills_a,
             :skills_b,
             :skills_c
          extract_list_skills(kind, dom)
        else
          send("extract_list_#{kind}", dom)
        end
      end

      MISSING_PAGES = [
        # '483497', # Future Focus : https://game8.co/games/fire-emblem-heroes/archives/483497
      ].freeze

      def extract_item(kind, html, item)
        return item if MISSING_PAGES.include?(item['game8_id'])

        dom = Nokogiri::HTML.parse(html)
        json =
          case kind
          when :skills_assist,
               :skills_a,
               :skills_b,
               :skills_c,
               :skills_x
            extract_item_skills(kind, dom, item)
          else
            send("extract_item_#{kind}", dom, item)
          end
        json.merge('category' => kind.to_s)
      end
    end
  end
end
