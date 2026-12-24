# frozen_string_literal: true

require 'scrappers/dataset/utils'

RSpec.describe Scrappers::Dataset::Utils do
  subject(:host) { Object.new.extend(described_class) }

  describe '#escape_url_part' do
    it 'replaces spaces with underscores' do
      expect(host.escape_url_part('Brave Ike')).to eq('Brave_Ike')
    end

    it 'percent-encodes reserved characters' do
      expect(host.escape_url_part('Light & Shadow: Part 2 (Notification)?'))
        .to eq('Light_%26_Shadow%3A_Part_2_%28Notification%29%3F')
    end

    it 'percent-encodes apostrophes and non-ASCII characters' do
      expect(host.escape_url_part("Father's Seiðr")).to eq('Father%27s_Sei%C3%B0r')
    end

    it 'returns nil for nil' do
      expect(host.escape_url_part(nil)).to be_nil
    end
  end

  describe '#name_sort_key' do
    it 'transliterates and lowercases' do
      expect(host.name_sort_key('Líf: Wings of Despair')).to eq('lif: wings of despair')
      expect(host.name_sort_key("Father's Seiðr")).to eq("father's seidr")
    end

    it 'returns an empty string for nil' do
      expect(host.name_sort_key(nil)).to eq('')
    end
  end

  describe '#sort_by_name_then_id' do
    it 'sorts by name, then by ID' do
      items = [
        { id: 'A', name: 'Zelgius' },
        { id: 'C', name: 'Lif' },
        { id: 'B', name: 'líf' },
        { id: 'D', name: 'Alm' },
      ]

      expect(host.sort_by_name_then_id(items, :name).map { |item| item[:id] }).to eq(['D', 'B', 'C', 'A'])
    end

    it 'puts the items without a name first' do
      items = [{ id: 'B', name: 'Alm' }, { id: 'A' }]

      expect(host.sort_by_name_then_id(items, :name).map { |item| item[:id] }).to eq(['A', 'B'])
    end
  end

  describe '#sort_by_id' do
    it 'sorts by ID' do
      items = [{ id: 'SID_B' }, { id: 'SID_A' }]

      expect(host.sort_by_id(items).map { |item| item[:id] }).to eq(['SID_A', 'SID_B'])
    end
  end

  describe '#sort_by_unit_id_then_skill_id' do
    it 'sorts by unit ID, then by skill ID' do
      items = [
        { unit_id: 'PID_B', skill_id: 'SID_A' },
        { unit_id: 'PID_A', skill_id: 'SID_B' },
        { unit_id: 'PID_A', skill_id: 'SID_A' },
      ]

      expect(host.sort_by_unit_id_then_skill_id(items).map { |item| item.values_at(:unit_id, :skill_id) })
        .to eq([['PID_A', 'SID_A'], ['PID_A', 'SID_B'], ['PID_B', 'SID_A']])
    end

    it 'does not raise when an ID is missing' do
      items = [{ unit_id: 'PID_A', skill_id: 'SID_A' }, { unit_id: 'PID_A' }]

      expect(host.sort_by_unit_id_then_skill_id(items)).to eq([{ unit_id: 'PID_A' }, items.first])
    end
  end
end
