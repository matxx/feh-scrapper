# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Units do
  subject(:units) { described_class.new(dataset) }

  let(:exports) { {} }
  let(:dataset) { instance_double(Scrappers::Dataset, errors: {}, constants: {}, feh_assets:) }
  let(:feh_assets) do
    instance_double(
      Scrappers::FehAssets,
      all_units: [{ 'TagID' => 'PID_A', 'WikiName' => 'Ann Hero', 'Page' => 'Ann: Hero', 'IntID' => '1' }],
      all_unit_stats: [
        {
          'WikiName' => 'Ann Hero', 'BVID' => 83,
          'Lv1HP5' => '22', 'Lv1Atk5' => '10', 'Lv1Spd5' => '14', 'Lv1Def5' => '13', 'Lv1Res5' => '3',
          'HPGR3' => '65', 'AtkGR3' => '90', 'SpdGR3' => '75', 'DefGR3' => '80', 'ResGR3' => '35',
        },
      ],
    )
  end

  before do
    allow(dataset).to receive(:export_files) { |files| exports.merge!(files) }
  end

  it 'exports the stats & the base vector ID in units-stats.json' do
    units.build
    units.fill_units_with_stats
    units.export_units

    expect(exports['units-stats.json'].call).to contain_exactly(
      a_hash_including(id: 'PID_A', level1_hp: 22, growth_rate_hp: 65, level40_hp: 50, bv_id: 83),
    )
  end
end
