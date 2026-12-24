# frozen_string_literal: true

require 'awesome_print'

lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

require 'scrappers/dataset'

def time_execution(title)
  started_at = Time.now

  res = yield

  ended_at = Time.now
  duration = ended_at - started_at
  hours = duration / 3600
  minutes = (duration % 3600) / 60
  seconds = duration % 60
  puts "#{title} in #{hours.to_i}h #{minutes.to_i}m #{seconds.to_i}sec"

  res
end

def launch
  time_execution('Updated') do
    # a = Scrappers::Dataset.new
    # a = Scrappers::Dataset.new(game8: { force_extraction: true })
    # a = Scrappers::Dataset.new(level: Logger::UNKNOWN)
    # a = Scrappers::Dataset.new(level: Logger::FATAL)
    # a = Scrappers::Dataset.new(level: Logger::ERROR)
    # a = Scrappers::Dataset.new(level: Logger::WARN)
    a = Scrappers::Dataset.new(level: Logger::INFO)
    # a = Scrappers::Dataset.new(level: Logger::DEBUG)
    a.game8.log_and_launch(:reset_index_files)
    # a.game8.log_and_launch(:reset_html_files)
    # a.game8.log_and_launch(:reset_json_files)
    a.handle_everything
    a
  end
end

a = launch

# 3.2.2 :024 > a.fandom.errors[:skills_with_same_name]
#  => ["Falchion", "Missiletainn", "Rallying Cry", "Umbra Burst"]

# after code update

def reload(scrapper)
  time_execution('Reloaded') do
    # concerns cannot be reloaded (MultipleIncludedBlocks) and are not re-included
    # if already included => remove it so a brand new module gets created & included
    # (it must be loaded before `units.rb`, which comes first alphabetically)
    concern = 'lib/scrappers/dataset/units/abbreviated_names.rb'
    Scrappers::Dataset::Units.send(:remove_const, :AbbreviatedNames)
    load(concern)
    Dir['lib/scrappers/**/*.rb'].each do |file|
      load(file) unless file == concern
    end

    # scrapper = Scrappers::Dataset.new
    scrapper.reset!
    scrapper.handle_everything
  end
end

reload(a)

a.errors.keys

a.errors[:skill_approximations].size
ap a.errors[:skill_approximations].to_h

a.errors[:skill_not_found].size
a.errors[:skill_not_found]

a.errors[:unit_approximations].size
ap a.errors[:unit_approximations].to_h
a.errors[:fandom_unit_not_found].reject { |x| x['WikiName'].include?('ENEMY') }.size

a.errors[:fandom_unit_not_found].size
a.fandom.all_units.size

a.errors[:fandom_skill_not_found].size
a.fandom.all_skills.size

a.errors[:game8_unit_not_found].size
a.errors[:game8_unit_not_found].map { |x| x['Page'] }

a.errors[:game8_skill_not_found].size
a.errors[:game8_skill_not_found].map { |x| x['Name'] }

a.fandom.all_skills.select { |x| x['Scategory'] == 'sacredseal' }.count
# => 292

a.game8.all_skills.select { |x| x['category'] == 'skills_s' && !x['game8_name'].include?('Squad') }.size
# => 243
a.fandom.all_skills.select { |x| x['Scategory'] == 'sacredseal' && !x['Name'].include?('Squad') }.size
# => 56

# some tests on refines

xs = a.fandom.all_skills.select { |s| s['Scategory'] == 'weapon' }.group_by { |s| s['SP'] }
xs['350'].reject { |s| s['RefinePath'].present? }.count
# => 0
# all 350 SP weapons are refines
# (only 1 skill other than refine has 350 SP : Ostian Counter)
ys = a.fandom.all_skills.select { |s| s['Scategory'] == 'weapon' && s['RefinePath'].present? }.group_by { |s| s['SP'] }
ys.keys
# => ["350", "400"]
# all refines are either 350 or 400 SP
zs = a.fandom.all_skills.group_by { |s| s['TagID'] }
zs.transform_values(&:size).select { |_, v| v > 1 }
# => {"" => 25}
# all skills have unique TagID
# except captain skills which dont have any
