# frozen_string_literal: true

require 'active_support/core_ext/module/delegation'

require 'scrappers/base'
require 'scrappers/dataset/utils'

module Scrappers
  class Dataset < Base
    # a list of items (units, skills...) built from the scrapped data,
    # then filled with extra data (`fill_*` methods), then exported
    #
    # an item only holds what is exported or needed by the `fill_*` methods (symbol keys)
    # the scrapped data is retrieved from the original feh_assets hash when needed (cf. `asset_unit` & `asset_skill`)
    class Collection
      include Scrappers::Dataset::Utils

      attr_reader :dataset

      delegate(
        :fandom,
        :feh_assets,
        :updates,
        :game8,
        :pages,
        :s3,
        :errors,
        :constants,
        :logger,
        :export_files,
        :units,
        :skills,
        :game8_ratings,
        to: :dataset,
      )

      def initialize(dataset)
        @dataset = dataset
      end

      def log_and_launch(method)
        logger.error "[#{self.class}] #{method}"
        send(method)
      end

      def inspect
        "<#{self.class}>"
      end

      # last version released before (or on) the given date
      def version_for_date(date)
        date = date.to_date
        fandom.sorted_version_updates.find { |version| version[:release_date] <= date }&.dig(:version)
      end
    end
  end
end
