# frozen_string_literal: true

# Usage (from the repo root):
#   ruby .claude/skills/update-refines-and-remixes/extract.rb [--dry-run] <version|prefix>...
# e.g. `extract.rb 10.11 11.0` or `extract.rb 6.` (6.0 to 6.12, the missing ones are skipped)
#
# Reads the "What's in Store for the X.Y.0 Update" notification of each version (official site when it still has
# it, else the wiki) and writes its entry in db/updates.json:
#   { version, date, refines: [{ unit, weapon, new }], remixes: [{ unit, skills }] }
# - refines: the weapons refined by the update, and the new character-specific weapons (with `new: true`)
# - remixes: the skills (not weapons) added to the Legendary/Mythic/Emblem Heroes of the remixes: all the skills
#   listed for them, not only the brand new ones (flagged as new on the page), plus the EXCEPTIONS
# - inheritables: [{ skill, new }], the inheritable skills added (with `new: true`) or refined by the update (2.0 only)
# The keys of the empty lists are left out.
# The entries of the other versions are kept, sorted by version.
# With --dry-run, prints the entries without writing the file.

require 'fileutils'
require 'json'
require 'net/http'
require 'uri'

module UpdateNotes
  ROOT = File.expand_path('../../..', __dir__)
  FILE = File.join(ROOT, 'db/updates.json')

  WIKI_API = 'https://feheroes.fandom.com/api.php'
  OFFICIAL_DETAIL = 'https://fire-emblem-heroes.com/en/include/topics_detail.html'
  USER_AGENT = 'Mozilla/5.0'

  # markers kept in the text lines extracted from the pages
  NEW = '⟦NEW⟧'          # "new skill" icon of a remixed skill
  SKILL = '⟦SKILL⟧'      # icon of a skill on the official site (small image before its name)
  BANNER = '⟦BANNER⟧'    # banner of a remixed hero
  ICON = /⟦ICON:([^⟧]*)⟧/ # skill icon on the wiki ("Freezing Seal II"), keeps the " II"/"+"/" E" of the name
  ACCENT = /⟦ACC:([^⟧]*)⟧/ # highlighted text (names of the remixed heroes)
  HERO = /⟦HERO:([^⟧]*)⟧/ # banner of a remixed hero on the wiki (with its name)
  MARKERS = /⟦[^⟧]*⟧/

  WEAPON_SUFFIX = / \((?:weapon|sword|lance|axe|bow|dagger|tome|staff|breath|beast)\)\z/
  # the heroes are on the same line, or on the next lines (one per line)
  HEROES_LINE = /\A(?:Hero(?:es)? who can learn th(?:is|ese) skills?|This skill can be learned by): *(.*)\z/
  FROM_LINE = /\A\*?\s*(.+?) \(from (.+)\)\z/ # "Weapon (from Hero)" (2.1)
  BARE_LINE = /\A\* (.+)\z/ # "* Weapon", without the heroes (2.0)
  # last header of the "old skill, new skill" tables (2.0)
  NEW_SKILLS_TABLE = /\A! (?:Added Skill|Skill after Refinement)\z/
  REFINED_LIST = /\A! List of weapons that can be strengthened\z/ # "* Weapon" lines (2.0)
  TABLE_END = '}'
  REMIX_SUFFIX = /( II|\+| E)\z/

  # skills added to units that the extraction does not find: { version => [{ unit:, skills: }] }
  # (merged into the remixes of that version)
  EXCEPTIONS = {
    # in the notification of 5.8, but in a completely different format from the remixes, so it is not parsed
    # (Fjorm's remix, in 5.2, only added Ice Mirror II and Atk/Def Unity)
    '5.8' => [{ unit: 'Fjorm: Princess of Ice', skills: ['Mirror Stance 3'] }],
  }.freeze

  # names written differently on the wiki than in the game (the wiki uses them everywhere, the pages keep them)
  NAME_FIXES = {
    'Dark Spikes Τ' => 'Dark Spikes T', # Greek capital tau (U+03A4) on the wiki, Latin T in the game
  }.freeze

  module_function

  def get(url, params = {})
    uri = URI(url)
    uri.query = URI.encode_www_form(params) unless params.empty?
    req = Net::HTTP::Get.new(uri, 'User-Agent' => USER_AGENT)
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    raise "#{res.code} on #{uri}" unless res.is_a?(Net::HTTPSuccess)

    res.body.force_encoding('UTF-8')
  end

  ##########
  # sources
  ##########

  def official_detail
    @official_detail ||= get(OFFICIAL_DETAIL)
  end

  # [date, lines] from the official site, or nil if it does not have the notification anymore
  def official(version)
    html = official_detail
    heading = %(<p class="heading">What's in Store for the #{version}.0 Update</p>)
    index = html.index(heading)
    return if index.nil?

    start = html.rindex('<div id="detail-', index)
    finish = html.index('<!-- 記事詳細', index) || html.size
    article = html[start...finish]
    month, day, year = article[%r{<span class="date">([\d/]+)</span>}, 1].split('/').map(&:to_i)

    [format('%<year>04d-%<month>02d-%<day>02d', year:, month:, day:), official_lines(article)]
  end

  def official_lines(html)
    text =
      html
      .gsub(/<img [^>]*exclamation\.png[^>]*>/, NEW)
      .gsub(/<img [^>]*width="20"[^>]*>/, SKILL)
      .gsub('<p class="img">', "\n#{BANNER}\n")
      .gsub(%r{<span style="color:#FAAC58">([^<]*)</span>}) { "⟦ACC:#{Regexp.last_match(1).strip}⟧" }
      .gsub(%r{<br\s*/?>|</p>}, "\n")
      # tags only (descriptions have literal "<" : "Res < unit's Res")
      .gsub(%r{</?[a-zA-Z][^<>]*>}, '')
    unescape(text).split("\n").map(&:strip)
  end

  def wiki_page(version)
    sleep 1 # avoid the rate limit of the wiki
    titles = ["What's in Store for the #{version}.0 Update (Notification)",
              "What's In Store for the #{version}.0 Update (Notification)",]
    json = JSON.parse(
      get(
        WIKI_API,
        action: 'query', prop: 'revisions', rvprop: 'content', rvslots: 'main',
        format: 'json', formatversion: '2', titles: titles.join('|'),
      ),
    )
    page = json.dig('query', 'pages').find { |p| p['revisions'] }
    page&.dig('revisions', 0, 'slots', 'main', 'content')
  end

  # [date, lines] from the wiki, or nil if there is no page
  def wiki(version)
    text = wiki_page(version)
    return if text.nil?

    [text[/\{\{News\|date=(\d{4}-\d{2}-\d{2})/, 1], wiki_lines(text)]
  end

  def wiki_lines(text)
    text = text
           .gsub(/\[\[File:Hero banner[^\]]*\|link=([^\]|]+)[^\]]*\]\]/) { "\n⟦HERO:#{Regexp.last_match(1)}⟧\n" }
           .gsub(/\[\[File:News icon new skill\.png[^\]]*\]\]|\{\{NewsIcon\|Icon new\.png\}\}/, NEW)
           .gsub(/\{\{NewsIcon\|([^}|]*)\.png\}\}/) { "⟦ICON:#{Regexp.last_match(1)}⟧" }
           .gsub(/\[\[File:[^\]]*\]\]/, '')
           .gsub(/\{\{NewsAccent\|\[\[([^\]|]+)(?:\|[^\]]*)?\]\]\}\}/) { "⟦ACC:#{Regexp.last_match(1)}⟧" }
           .gsub(/\[\[[^\]|]+\|([^\]]+)\]\]/, '\1')
           .gsub(/\[\[([^\]]+)\]\]/, '\1')
    # templates, innermost first: keep their first argument ({{NewsTitle|■ ...}}, {{Wt|Name}}...)
    text = text.gsub(/\{\{[^{}|]*\|([^{}|]*)[^{}]*\}\}/, '\1') while text.match?(/\{\{[^{}|]*\|[^{}]*\}\}/)
    text = text.gsub(/\{\{[^{}]*\}\}/, '')
    unescape(text.gsub(%r{<br\s*/?>}, "\n").gsub(%r{</?[a-zA-Z][^<>]*>}, '')).split("\n").map(&:strip)
  end

  def unescape(text)
    text.gsub('&quot;', '"').gsub('&#039;', "'").gsub('&lt;', '<').gsub('&gt;', '>').gsub('&amp;', '&')
  end

  ##########
  # parsing
  ##########

  # lines grouped by "■ ..." header
  def sections(lines)
    lines.slice_before { |line| line.start_with?('■') }.select { |sec| sec.first.start_with?('■') }
  end

  def clean(text)
    text = text.gsub(MARKERS, '').strip
    NAME_FIXES.fetch(text, text)
  end

  # "A: X, B: Y and C: Z": split before each full name only ("Ninian: Honest and Tough" is one name)
  def heroes(text)
    clean(text).split(/(?:,\s*(?:and\s+)?|\s+and\s+)(?=[^,:]*:)/).map(&:strip).reject(&:empty?)
  end

  # { new: [[weapon, units]], refine: [[weapon, units]], new_lines: [line], unparsed: [section header] }
  # (new_lines: text about the new weapons, cf. `new_weapon?`)
  # (unparsed: weapon sections where no hero was found)
  def weapons(lines, version)
    res = { new: [], refine: [], new_lines: [], unparsed: [] }
    sections(lines).each do |sec|
      next unless sec.first.match?(/weapon|refin|stave|staff/i)

      state = nil
      count = res[:new].size + res[:refine].size
      sec.each_with_index do |line, index|
        state = :new if line.match?(/character-specific|unit-specific/)
        state = :refine if line.match?(/special effects|can now be (?:strengthened|upgraded)/)
        next if state.nil? || clean(line).empty? || line.include?('→') # evolutions are not refines

        res[:new_lines] << clean(line) if state == :new
        found = weapon_and_units(sec, index, version)
        res[state] << found if found
      end
      res[:unparsed] << sec.first if state && count == res[:new].size + res[:refine].size
    end
    res
  end

  # [weapon, units] if the line at index is a weapon followed by its heroes
  def weapon_and_units(sec, index, version)
    text = clean(sec[index])
    from = text.match(FROM_LINE)
    return [from[1].sub(WEAPON_SUFFIX, ''), heroes(from[2])] if from

    weapon = text.sub(WEAPON_SUFFIX, '')
    units = units_after(sec, index)
    return [weapon, units] if units

    # 2.0 only lists the weapons: the owners of a character-specific weapon come from the game data
    bare = text[BARE_LINE, 1]&.sub(WEAPON_SUFFIX, '')
    owners = bare && exclusive_weapon?(bare) && weapon_owners(bare, version)
    [bare, owners] if owners && !owners.empty?
  end

  # heroes of the "Hero who can learn this skill: ..." line following the line at index
  def units_after(sec, index)
    rest = sec[(index + 1)..].reject { |l| clean(l).empty? }
    units = rest.first && clean(rest.first)[HEROES_LINE, 1]
    return if units.nil?
    return heroes(units) unless units.empty?

    # one hero per line
    rest.drop(1).map { |l| heroes(clean(l)) }.take_while { |us| us.all? { |u| known_units.include?(u) } }.flatten
  end

  # [[unit, skill]] for the skills listed in the "New skills have been added for ..." sections (except weapons)
  def remixes(lines)
    res = []
    sections(lines).each do |sec|
      next unless sec.first.match?(/New skills (?:(?:have been|are being) added )?for/i)

      intro = sec.find { |line| line.match?(/gained new skills/) }
      names = intro ? intro.scan(ACCENT).flatten.map { |n| clean(n) } : []
      unit = names.first
      count = 0
      weapon = false
      sec.each do |line|
        if (hero = line[HERO, 1])
          unit = hero
        elsif line == BANNER
          unit = names[count] || unit
          count += 1
        elsif line.start_with?('・')
          weapon = line.match?(/weapon/i)
        end
        next if weapon || !remix_skill_line?(line)

        skill = clean(line)
        suffix = line[ICON, 1]&.[](REMIX_SUFFIX, 1)
        skill += suffix if suffix && !skill.end_with?(suffix)
        res << [unit, skill]
      end
    end
    res
  end

  # skill names follow their icon(s)
  def remix_skill_line?(line)
    return false if clean(line).empty?

    line.include?(NEW) || line.include?(SKILL) || line.match?(/\A(?:⟦NEW⟧)?⟦ICON:(?!Icon Class)/)
  end

  # [{ skill:, new: }] for the inheritable skills of the tables of 2.0: the new ones (evolutions & staff skills), then
  # the weapons that only got refines (the character-specific ones are in the refines, with their heroes)
  def inheritables(lines)
    rows = table_lines(lines, NEW_SKILLS_TABLE).flat_map { |table| table.slice_when { |line, _| line == '-' }.to_a }
    added = rows.map { |_, skill| skill }
    refined = table_lines(lines, REFINED_LIST).flatten.filter_map { |line| line[BARE_LINE, 1] }
    added, refined = [added, refined].map do |names|
      names.compact.map { |name| clean(name).sub(WEAPON_SUFFIX, '') }.uniq.reject { |name| exclusive_skill?(name) }
    end

    added.map { |skill| { skill:, new: true } } + (refined - added).map { |skill| { skill: } }
  end

  # lines of each table, from the line after the given header (and its separator) to the end of the table
  def table_lines(lines, header)
    lines.each_index.select { |i| lines[i].match?(header) }.map do |i|
      lines[(i + 2)..].take_while { |line| line != TABLE_END }
    end
  end

  ##########
  # files
  ##########

  def assets(dir)
    root = ENV.fetch('FEH_ASSETS_JSON_PATH', File.expand_path('../feh-assets-json', ROOT))
    Dir[File.join(root, 'files/assets', dir, '*.json')].flat_map { |f| JSON.parse(File.read(f)) }
  end

  # English messages of feh-assets-json ({ key => text })
  def messages
    @messages ||= assets('USEN/Message/Data').to_h { |m| [m['key'], m['value']] }
  end

  # names of the skills
  def known_skills
    @known_skills ||= messages.filter_map { |key, name| name if key.start_with?('MSID_') }.to_set
  end

  # full names of the heroes ("Name: Title")
  def known_units
    @known_units ||= begin
      by_key = messages
      by_key.filter_map do |key, name|
        next unless key.start_with?('MPID_') && !key.match?(/\AMPID_[A-Z]+_/)

        title = by_key[key.sub('MPID_', 'MPID_HONOR_')]
        "#{name}: #{title}" if title
      end.to_set
    end
  end

  # Person files, with their full name
  def persons
    @persons ||= assets('Common/SRPG/Person').filter_map do |p|
      name = messages["M#{p['id_tag']}"]
      title = messages[p['id_tag'].sub('PID_', 'MPID_HONOR_')]
      p.merge('full_name' => "#{name}: #{title}") if name && title
    end
  end

  # base weapons (not their refines) by name
  def weapons_by_name
    @weapons_by_name ||= assets('Common/SRPG/Skill')
                         .select { |s| s['category'].zero? && s['refine_base'].nil? }
                         .group_by { |s| messages[s['name_id']] }
  end

  def exclusive_weapon?(name)
    weapons_by_name.fetch(name, []).any? { |s| s['exclusive'] }
  end

  def exclusive_skill?(name)
    @exclusive_skills ||=
      assets('Common/SRPG/Skill').select { |s| s['exclusive'] }.to_set { |s| messages[s['name_id']] }
    @exclusive_skills.include?(name)
  end

  # heroes released before the version having the weapon
  def weapon_owners(name, version)
    tags = weapons_by_name.fetch(name, []).to_set { |s| s['id_tag'] }
    major, minor = version_key(version)
    persons
      .select { |p| p['version_num'] < (major * 100) + minor }
      .select { |p| p['skills'].flatten.any? { |t| tags.include?(t) } }
      .map { |p| p['full_name'] }
  end

  def version_key(version)
    version.split('.').map(&:to_i)
  end

  # only the character-specific weapons (the unknown names are kept and reported)
  def keep_weapon?(weapon)
    known = weapons_by_name.key?(weapon)
    puts "  SKIP   not a character-specific weapon: #{weapon}" if known && !exclusive_weapon?(weapon)
    !known || exclusive_weapon?(weapon)
  end

  # some new weapons are only listed with their Hero among the refined weapons, but they are announced before,
  # alone on their line (2.2) or at the end of a sentence (2.3: "Soren: ... has a new ... skill at 5: Wind's Brand.")
  def new_weapon?(weapon, new_lines)
    new_lines.any? { |line| line.match?(/(?:\A|: )#{Regexp.escape(weapon)}\.?\z/) }
  end

  # `new` is only present for the new weapons
  def refine(unit, weapon, is_new)
    { unit:, weapon:, new: is_new || nil }.compact
  end

  def entry_for(version)
    date, lines = official(version) || wiki(version)
    return if lines.nil?

    found = weapons(lines, version)
    weapons = (found[:new] + found[:refine]).select { |weapon, _| keep_weapon?(weapon) }
    refines = weapons.flat_map do |weapon, units|
      is_new = new_weapon?(weapon, found[:new_lines])
      units.map { |unit| refine(unit, weapon, is_new) }
    end.uniq
    added = Hash.new { |h, k| h[k] = [] }
    remixes(lines).each { |unit, skill| added[unit] << skill }
    EXCEPTIONS.fetch(version, []).each { |e| added[e[:unit]] += e[:skills] }
    remixes = added.map { |unit, skills| { unit:, skills: skills.uniq } }

    # the keys of the empty lists are left out
    entry = { version:, date:, refines:, remixes:, inheritables: inheritables(lines) }
    entry = entry.reject { |_, v| v.is_a?(Array) && v.empty? }
    { entry:, unparsed: found[:unparsed] }
  end

  def check(entry, unparsed)
    refines = entry.fetch(:refines, [])
    remixes = entry.fetch(:remixes, [])
    units = (refines + remixes).map { |e| e[:unit] }.uniq
    units.each { |unit| puts "  WARNING unknown unit \"#{unit}\": check the page" unless known_units.include?(unit) }
    names = refines.map { |e| e[:weapon] } + remixes.flat_map { |e| e[:skills] }
    names += entry.fetch(:inheritables, []).map { |e| e[:skill] }
    names.uniq.each do |name|
      puts "  WARNING unknown skill \"#{name}\": check the page" unless known_skills.include?(name)
    end
    unparsed.each { |h| puts "  WARNING no \"Hero who can learn\" line in \"#{h}\": check by hand" }
  end

  def versions(args)
    args.flat_map do |arg|
      next [arg] unless arg.end_with?('.')

      (0..12).map { |minor| "#{arg}#{minor}" }
    end
  end

  def run(args)
    dry_run = args.delete('--dry-run')
    entries = versions(args).filter_map do |version|
      found = entry_for(version)
      next warn("===== #{version}: no notification found") if found.nil?

      entry = found[:entry]
      puts "===== #{version} (#{entry[:date]})"
      entry.fetch(:refines, []).each { |e| puts "  #{e[:new] ? 'NEW   ' : 'REFINE'} #{e[:unit]} | #{e[:weapon]}" }
      entry.fetch(:remixes, []).each { |e| puts "  REMIX  #{e[:unit]} | #{e[:skills].join(', ')}" }
      entry.fetch(:inheritables, []).each { |e| puts "  #{e[:new] ? 'NEW   ' : 'REFINE'} (inheritable) #{e[:skill]}" }
      check(entry, found[:unparsed])
      entry
    end
    return if dry_run || entries.empty?

    done = entries.map { |e| e[:version] }
    old = File.exist?(FILE) ? JSON.parse(File.read(FILE), symbolize_names: true) : []
    all = (old.reject { |e| done.include?(e[:version]) } + entries).sort_by { |e| version_key(e[:version]) }
    FileUtils.mkdir_p(File.dirname(FILE))
    File.write(FILE, "#{JSON.pretty_generate(all)}\n")
  end
end

UpdateNotes.run(ARGV.dup) if $PROGRAM_NAME == __FILE__
