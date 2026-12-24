# frozen_string_literal: true

require 'active_support'
require 'active_support/inflector/transliterate'

module Scrappers
  module Fandoms
    module Utils
      attr_reader :accents_table, :accents_table_regexp

      # https://feheroes.fandom.com/wiki/Module:MF/data
      # https://github.com/alexbalandi/kannadb_remaster/blob/main/linus/feh/poro/poroAccents.py
      def setup_accents_table
        response = client.query titles: 'Module:MF/data', prop: :revisions, rvprop: :content
        content = response.data['pages'].first.last['revisions'][0]['*']
        subs = content.gsub(/[[:space:]]/, '').match(/\Areturn\{accents=\{(.*),\},\}\Z/)[1].split(',')
        @accents_table =
          subs.each_with_object({}) do |sub, hash|
            sub.match(/\A\["(.+)"\]="(.+)"\Z/) do |m|
              hash[m[1]] = m[2]
            end
          end
        @accents_table_regexp = Regexp.new(accents_table.keys.join)

        nil
      end

      # https://feheroes.fandom.com/wiki/Module:MF
      def pagename_to_wikiname(str)
        I18n
          .transliterate(
            str
            .gsub('&quot;', '')
            .gsub(accents_table_regexp, accents_table),
          )
          .gsub(/[^A-Za-z0-9 ._-]/, '')
      end

      # https://feheroes.fandom.com/wiki/Template:UnitWikiName?action=edit
      def unit_pagename_to_wikiname(str)
        pagename_to_wikiname(str)
      end

      # https://feheroes.fandom.com/wiki/Template:SkillWikiName?action=edit
      def skill_pagename_to_wikiname(str)
        # "+" must be replaced before `pagename_to_wikiname` strips it
        pagename_to_wikiname(str.gsub('+', ' Plus'))
      end
    end
  end
end
