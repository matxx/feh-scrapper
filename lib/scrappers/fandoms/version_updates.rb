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
    end
  end
end
