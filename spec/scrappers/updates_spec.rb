# frozen_string_literal: true

require 'scrappers/updates'

RSpec.describe Scrappers::Updates do
  subject(:updates) { described_class.new }

  let(:content) do
    [
      { version: '10.1', date: '2026-01-06', remixes: [{ unit: 'A: B', skills: ['X', 'Y'] }] },
      { version: '9.12', date: '2025-11-06', remixes: [{ unit: 'A: B', skills: ['X'] }],
        refines: [{ unit: 'C: D', weapon: 'Falchion' }], },
    ].to_json
  end

  before do
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(described_class::FILE).and_return(content)
  end

  it 'sorts the updates by version (not as strings)' do
    expect(updates.all_updates.map { |update| update['version'] }).to eq(['9.12', '10.1'])
  end

  it 'gives the date of the first remix' do
    expect(updates.remix_date('A: B', 'X')).to eq('2025-11-06')
    expect(updates.remix_date('A: B', 'Y')).to eq('2026-01-06')
    expect(updates.remix_date('C: D', 'Falchion')).to be_nil
  end

  it 'finds the update of a remix' do
    expect(updates.remix_update('A: B', '2026-01-06')['version']).to eq('10.1')
    expect(updates.remix_update('C: D', '2025-11-06')).to be_nil
  end
end
