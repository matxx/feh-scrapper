#!/usr/bin/env ruby
# frozen_string_literal: true

# Finds Game8 HTML files in S3 that are not real Game8 pages
# (empty WAF challenges, 404 pages, CloudFront errors...),
# because the scrapper reuses cached pages forever.
#
# Dry run by default, set DELETE=1 to delete the bad pages,
# their extracted JSON and their entries in the detailed files,
# so that the next scrap downloads and extracts them again.

lib = File.expand_path('../lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

require 'json'
require 'scrappers/game8'

DELETE = ENV.fetch('DELETE', nil) == '1'
THREADS = 16
# the <title> is in the first few hundred bytes of a Game8 page
HEAD_BYTES = 8 * 1024

g = Scrappers::Game8.new(level: Logger::INFO)

def problem_with(obj, game8)
  return 'empty file' if obj.size.zero? # rubocop:disable Style/ZeroLengthPredicate -- S3 object size, not a collection

  head = obj.get(range: "bytes=0-#{HEAD_BYTES - 1}").body.read
  head.force_encoding(Encoding::UTF_8)
  head.scrub!
  game8.game8_page_problem(head)
end

objects = g.s3_files_in("#{g.data_html_path}/").to_a
puts "checking #{objects.size} files in #{g.data_html_path}/ ..."

queue = Queue.new
objects.each { |obj| queue << obj }
queue.close
bad = []
mutex = Mutex.new
THREADS.times.map do
  Thread.new do
    while (obj = queue.pop)
      problem = problem_with(obj, g)
      mutex.synchronize { bad << [obj.key, obj.size, problem] } if problem
    end
  end
end.each(&:join)

if bad.empty?
  puts 'no bad file found'
  exit
end

bad.sort!
puts "#{bad.size} bad files :"
bad.each { |key, size, problem| puts "  #{key} (#{size} bytes) : #{problem}" }

unless DELETE
  puts 'dry run, set DELETE=1 to delete them'
  exit
end

bad_ids_by_kind = Hash.new { |h, k| h[k] = [] }
bad.each do |html_key, _size, _problem|
  relative = html_key.delete_prefix("#{g.data_html_path}/")
  json_key = "#{g.data_json_path}/#{relative.delete_suffix('.html')}.json"
  g.log_and_file_delete(html_key)
  g.log_and_file_delete(json_key)

  # index pages are game8/html/index/<page_id>.<kind>.html, refetched on every scrap
  # item pages are game8/html/<kind>/<game8_id>.html, also cached in game8/json/detailed/<kind>.json
  kind, file_name = relative.split('/', 2)
  bad_ids_by_kind[kind] << file_name.delete_suffix('.html') unless kind == 'index'
end

bad_ids_by_kind.each do |kind, ids|
  detailed_key = "#{g.data_json_path}/detailed/#{kind}.json"
  next unless g.s3_file(detailed_key).exists?

  items = JSON.parse(g.file_read(detailed_key))
  kept = items.reject { |item| ids.include?(item['game8_id']) }
  next if kept.size == items.size

  puts "removing #{items.size - kept.size} items from #{detailed_key}"
  g.file_write(detailed_key, JSON.pretty_generate(kept))
end
