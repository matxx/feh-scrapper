# frozen_string_literal: true

module Scrappers
  module Fandoms
    # the wiki staff can be quite late to create the last versions updates
    # https://feheroes.fandom.com/wiki/What's_in_Store_for_the_10.1.0_Update_(Notification)
    # so, it is mostly useful for early versions
    module VersionUpdates
      attr_reader(
        :all_version_updates,
        :sorted_version_updates,
      )

      def reset_all_version_updates!
        @all_version_updates = nil
        @sorted_version_updates = nil
      end

      # https://feheroes.fandom.com/wiki/Special:CargoTables/VersionUpdates
      def scrap_version_updates
        return if all_version_updates

        fields = [
          # '_pageName=Page',
          # 'Version',
          'Major',
          'Minor',
          # 'Patch',
          'ReleaseTime',
          # 'Notification',
          # 'PreviewNotification',
        ]

        @all_version_updates = retrieve_all_pages('VersionUpdates', fields)
        @all_version_updates.each do |version|
          version[:release_time] = version['ReleaseTime'].to_time
          version[:release_date] = version[:release_time].to_date
          version[:version] = "#{version['Major']}.#{version['Minor']}"
        end
        @sorted_version_updates = @all_version_updates.sort_by do |version|
          version[:release_time]
        end.reverse

        nil
      end

      def fill_units_with_versions
        all_units.each do |unit|
          if unit['ReleaseDate'].blank?
            errors[:units_without_release_date] << unit['WikiName'] unless unit['Properties']&.include?('enemy')
            next
          end

          unit[:release_date] = unit['ReleaseDate'].to_date
          version = version_for_date(unit[:release_date])
          next (errors[:units_without_version] << unit['WikiName']) if version.nil?

          unit[:version] = version
        end
      end

      # last version released before (or on) the given date
      def version_for_date(date)
        date = date.to_date
        sorted_version_updates.find { |version| version[:release_date] <= date }&.dig(:version)
      end
    end
  end
end
