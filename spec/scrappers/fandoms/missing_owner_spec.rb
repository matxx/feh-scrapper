# frozen_string_literal: true

require 'scrappers/fandoms/skills'
require 'scrappers/fandoms/unit_skills'

# Minimal stand-in for Scrappers::Fandom: a duo/harmonized/emblem hero
# whose page matches no unit.
class MissingOwnerHost
  include Scrappers::Fandoms::Skills
  include Scrappers::Fandoms::UnitSkills

  attr_reader :errors

  def initialize
    @errors = Hash.new { |h, k| h[k] = [] }
  end

  def all_units_by_pagename
    {}
  end
end

RSpec.describe 'serializers of the duo, harmonized & emblem skills' do
  subject(:host) { MissingOwnerHost.new }

  let(:hero) { { 'Page' => 'Unknown: Hero' } }

  # the exports are sorted: an entry which is not a hash would make the sort raise
  [
    %i[duo_skill_as_json duo_skill_without_owner],
    %i[harmonized_skill_as_json harmonized_skill_without_owner],
    %i[emblem_skill_as_json emblem_skill_without_owner],
    %i[duo_skill_desc_as_json duo_skill_without_owner_bis],
    %i[harmonized_skill_desc_as_json harmonized_skill_without_owner_bis],
    %i[emblem_skill_desc_as_json emblem_skill_without_owner_bis],
    %i[duo_skill_avail_as_json duo_skill_without_owner_ter],
    %i[harmonized_skill_avail_as_json harmonized_skill_without_owner_ter],
    %i[emblem_skill_avail_as_json emblem_skill_without_owner_ter],
    %i[duo_unit_skill_as_json duo_skill_without_owner_forth],
    %i[harmonized_unit_skill_as_json harmonized_skill_without_owner_forth],
    %i[emblem_unit_skill_as_json emblem_skill_without_owner_forth],
  ].each do |method, error_key|
    it "#{method} returns nil & records the error when the owner is missing" do
      expect(host.send(method, hero)).to be_nil
      expect(host.errors[error_key]).to eq(['Unknown: Hero'])
    end
  end
end
