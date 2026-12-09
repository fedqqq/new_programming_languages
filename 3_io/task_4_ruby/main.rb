# frozen_string_literal: true
require 'tempfile'

def main
  args = ARGV.dup
  args = Array.new(4) { STDIN.gets&.chomp || raise('Expected input, output, k and seed') } if args.empty?
  raise 'Usage: ruby main.rb input output k seed' unless args.length == 4
  input, output, k_text, seed_text = args
  raise 'Invalid k or seed' unless k_text.match?(/\A\d+\z/) && seed_text.match?(/\A[+-]?\d+\z/)
  k, seed = Integer(k_text, 10), Integer(seed_text, 10)
  raise 'k must be from 1 to 10000' unless (1..10_000).cover?(k)
  raise 'Input and output must differ' if File.expand_path(input) == File.expand_path(output) ||
    (File.exist?(output) && File.identical?(input, output))
  rng, reservoir, total = Random.new(seed), [], 0
  File.open(input, 'r:UTF-8') do |source|
    source.each_line do |line|
      total += 1
      raise "Invalid UTF-8 at line #{total}" unless line.valid_encoding?
      text = line.sub(/\r?\n\z/, '')
      if total <= k
        reservoir << [total, text]
      else
        j = rng.rand(total)
        reservoir[j] = [total, text] if j < k
      end
    end
  end
  reservoir.sort_by!(&:first)
  Tempfile.create(['.sample-', '.tmp'], File.dirname(output)) do |temporary|
    temporary.binmode
    reservoir.each { |_, text| temporary.write(text + "\n") }
    temporary.flush
    temporary.fsync
    temporary.close
    File.rename(temporary.path, output)
  end
  puts reservoir.map(&:first).join(' ')
  puts "#{total} #{reservoir.length}"
end

begin
  main
rescue StandardError => e
  warn e.message
  exit 1
end
