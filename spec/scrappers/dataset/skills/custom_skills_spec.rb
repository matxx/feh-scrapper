# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:hero) { { 'Page' => 'Unknown: Hero' } }
  let(:errors) { Hash.new { |h, k| h[k] = [] } }
  let(:dataset) do
    instance_double(
      Scrappers::Dataset,
      errors:,
      units: instance_double(Scrappers::Dataset::Units, all_units_by_pagename: {}),
      feh_assets: instance_double(
        Scrappers::FehAssets,
        all_duo_heroes: [hero],
        all_harmonized_heroes: [hero],
        all_emblem_heroes: [hero],
      ),
    )
  end

  # the exports are sorted: an entry which is not a hash would make the sort raise
  describe '#custom_skills_owners' do
    [nil, :bis, :ter, :forth].each do |suffix|
      it "skips the duo/harmonized/emblem heroes without owner & records the errors (suffix: #{suffix.inspect})" do
        expect(skills.send(:custom_skills_owners, suffix)).to eq([])

        ['duo', 'harmonized', 'emblem'].each do |category|
          key = [category, 'skill_without_owner', suffix].compact.join('_').to_sym
          expect(errors[key]).to eq(['Unknown: Hero'])
        end
      end
    end
  end
end
