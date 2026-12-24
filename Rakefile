# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rspec/core/rake_task'

RSpec::Core::RakeTask.new(:spec)

require 'rubocop/rake_task'

RuboCop::RakeTask.new

task default: %i[spec rubocop]

# Extract external test fixtures from Jing-Trang spectest.xml
namespace :fixtures do
  desc "Extract external test resources from Jing-Trang's spectest.xml"
  task :extract_spectest do
    system('ruby scripts/extract_spectest_resources.rb')
  end
end

# Recompile the shipped PARG artifact from grammar/rnc.parg
namespace :parg do
  desc 'Compile lib/rng/grammar/rnc.parg into lib/rng/grammar/rnc.artifact.json'
  task :compile do
    require 'json'
    require 'parsanol'
    require 'parsanol/parg'

    dir = File.expand_path('lib/rng/grammar', __dir__)
    source = File.read(File.join(dir, 'rnc.parg'), encoding: 'UTF-8')
    document = Parsanol::PARG::Parser.new(source).parse
    envelope = Parsanol::PARG::Compiler.compile(document).envelope
    File.write(File.join(dir, 'rnc.artifact.json'), JSON.generate(envelope))
  end
end

desc 'Compile the shipped PARG grammar artifact from lib/rng/grammar/rnc.parg'
task parg: 'parg:compile'
