# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:exports) { {} }
  let(:f_skill) do
    {
      'TagID' => 'SID_A', 'WikiName' => 'Fury 1', 'GroupName' => 'Fury', 'Name' => 'Fury 1', 'IconID' => 27,
      'Scategory' => 'passivea', 'SP' => '50', 'Exclusive' => '0',
      'CanUseMove' => 'Infantry, Armored, Cavalry, Flying', 'CanUseWeapon' => 'Red Sword',
    }
  end
  let(:dataset) do
    instance_double(
      Scrappers::Dataset,
      errors: Hash.new { |h, k| h[k] = [] },
      constants: Hash.new(0),
      s3: nil,
      feh_assets: instance_double(
        Scrappers::FehAssets,
        all_skills: [f_skill],
        all_skills_by_wikiname: { 'Fury 1' => f_skill },
        all_sacred_seal_costs: [{ 'Skill' => 'Fury 1' }],
        all_duo_heroes: [],
        all_harmonized_heroes: [],
        all_emblem_heroes: [],
      ),
    )
  end

  before do
    allow(dataset).to receive(:export_files) { |files| exports.merge!(files) }
  end

  it 'exports the icon ID of the skills & seals in skills.json' do
    skills.build
    skills.export_skills

    expect(exports['skills.json'].call).to contain_exactly(
      a_hash_including(id: 'SID_A', icon_id: 27),
      a_hash_including(id: 'SSID_A', icon_id: 27),
    )
  end
end
