# frozen_string_literal: true

require 'active_support/core_ext/string/conversions'

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Banners < Collection
      def export_banners
        export_files(
          'banners.json' => -> { banners_as_json },
        )
      end

      private

      def banners_as_json
        banners =
          fandom.all_banner_focuses_by_pagename.map do |name, rows|
            page_name = sanitize_name(name)

            # every appearance of a banner (first one & reruns) must have the same focus units
            units_by_wikiname = rows.group_by { |row| row['WikiName'] }.transform_values do |wikiname_rows|
              wikiname_rows.map { |row| row['Unit'] }.uniq.sort
            end
            if units_by_wikiname.values.uniq.size > 1
              errors[:banner_focus_reruns_with_different_units] << { page: name, units: units_by_wikiname }
            end

            events = rows.map { |row| row['WikiName'] }.uniq.filter_map do |wikiname|
              event = fandom.all_summoning_events_by_wikiname[wikiname]
              if event.nil?
                errors[:banner_focus_summoning_event_not_found] << wikiname
                next
              end

              # checked for every event (even the ones with no duration check below)
              start_time = event['StartTime']&.to_time
              end_time = event['EndTime']&.to_time
              if start_time && end_time && end_time < start_time
                errors[:banner_focus_summoning_event_ends_before_start] << event
              end

              # "Free Summon" lasts for more than a year
              # and current ones do not have an end_time
              next event if wikiname.include?('Free Summon')

              # lasted for 6 months
              next event if wikiname == 'Hero Fest Starter Support 20170810'

              if start_time && end_time
                duration = (end_time - start_time) / 3_600 / 24
                # "summer 1" and "GW Hero Fest CYL" (each year)
                # last for ~ 45 days
                errors[:banner_focus_summoning_event_too_long] << event if duration > 60
              else
                errors[:banner_focus_summoning_event_missing_start_or_end_time] << event
              end

              event
            end
            # when several events start at the same time (ex: "New Heroes: X" & "Free Summon: X"),
            # the one named like the page comes first, so it gives its name to the banner
            events.sort_by! do |event|
              [
                event['StartTime'] || '',
                sanitize_name(event['Name']) == page_name ? 0 : 1,
                event['EndTime'].presence || '9999', # current "Free Summon" have no end time
              ]
            end

            first_event = events.first
            # the name of the first appearance (the banner can be renamed in its reruns)
            base_name = sanitize_name(first_event&.[]('Name')).presence || page_name
            reruns = events[1..].map do |event|
              event_name = sanitize_name(event['Name'])
              {
                name: (event_name if event_name.present? && event_name != base_name),
                start_time: event['StartTime'],
                end_time: event['EndTime'],
              }.compact
            end.presence

            {
              name: base_name,
              fandom_id: escape_url_part(name),
              start_time: first_event&.[]('StartTime'),
              end_time: first_event&.[]('EndTime'),
              reruns:,
              unit_ids: rows.map do |row|
                unit = units.all_units_by_wikiname[row['Unit']]
                if unit.nil?
                  errors[:unit_on_banner_focus_not_found] << row
                  next
                end

                unit[:id]
              end.uniq.compact.sort,
            }.compact
          end

        banners.sort_by { |banner| [banner[:start_time] || '', banner[:name]] }
      end
    end
  end
end
