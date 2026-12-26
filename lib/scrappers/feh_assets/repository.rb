# frozen_string_literal: true

module Scrappers
  class FehAssets < Base
    # where feh-assets-json is read :
    # 1. FEH_ASSETS_JSON_PATH, if set
    # 2. the clone next to this repo, if any (used as is, never updated)
    # 3. a clone in `data/` (ignored by git), cloned again from GitHub at each run
    module Repository
      REPOSITORY_URL = 'https://github.com/matxx/feh-assets-json.git'
      ROOT = File.expand_path('../../..', __dir__)
      SIBLING_CLONE = File.expand_path('../feh-assets-json', ROOT)
      OWN_CLONE = File.join(ROOT, 'data/feh-assets-json')

      # the only folders downloaded in our own clone (the maps are way bigger than the rest)
      ASSETS_DIRS = [
        'files/assets/Common/SRPG',
        'files/assets/Common/SubscriptionCostume',
        'files/assets/USEN/Message/Data',
      ].freeze

      def path
        @path ||= ENV['FEH_ASSETS_JSON_PATH'].presence || (SIBLING_CLONE if Dir.exist?(SIBLING_CLONE)) || own_clone
      end

      private

      # the default branch changes with each book, so it is simpler to clone again than to update
      def own_clone
        logger.warn "-- cloning #{REPOSITORY_URL}"
        FileUtils.rm_rf(OWN_CLONE)
        git('clone', '--quiet', '--depth', '1', '--filter=blob:none', '--sparse', REPOSITORY_URL, OWN_CLONE)
        git('-C', OWN_CLONE, 'sparse-checkout', 'set', *ASSETS_DIRS)

        OWN_CLONE
      end

      def git(*)
        system('git', *, exception: true)
      end
    end
  end
end
