require "cybertrain/test"
require "cybertrain/cli"
require "cybertrain/preview"
require "cybertrain"
require "cybertrain/agent"
require "yaml"
require_relative "../../cybertrain/generators/agent_tokens_generator"

# CyberTrain holds this package's names as data: the catalog `cybertrain
# generate`, `spin run gen` and `cybertrain check` name the package from, what
# the core may not mention, and the texts of the token page. This holds those
# lists to what the package defines, both ways: a name added here has to be
# added there. CRuby only, as the tests beside it.

ROOT = File.expand_path("../..", __dir__)
Catalog = Cybertrain::FeatureCatalog
Tokens = Cybertrain::Generators::AgentTokens
PACKAGE = "cybertrain-agent"

framework = File.expand_path("../..", $LOADED_FEATURES.find { |path| path.end_with?("/cybertrain/cli.rb") })
FRAMEWORK = framework
CLOSURE = File.read(File.join(framework, "script/check-core-closure"))

# The package's files the application compiles: all but the generator's, which
# CRuby alone loads, and gen's.
RUNTIME_FILES = Dir.glob("cybertrain/**/*.rb", base: ROOT)
                   .reject { |path| path.start_with?("cybertrain/generators/", "cybertrain/generator/") }.sort

def ours?(location)
  !location.nil? && location[0].start_with?("#{ROOT}/cybertrain/")
end

# The optional subsystems a subsystem loads, by the catalog's rows, itself not.
def loaded_by(name, found = [])
  row = Catalog::ROWS.find { |one| one[0] == name }
  row[5].split.each do |other|
    next if found.include?(other)

    found << other
    loaded_by(other, found)
  end
  found
end

test "the catalog's row is the subsystem the package's files are" do
  rows = Catalog::ROWS.select { |one| one[6] == PACKAGE }
  assert_equal [["agent", "cybertrain/agent"]], rows.map { |row| row[0, 2] }
  assert File.file?(File.join(ROOT, "cybertrain/agent.rb"))
  assert_equal Tokens::REQUIRE, rows[0][1]
  # No view helper is this package's.
  assert_equal "", rows[0][2]
  assert_equal [], Cybertrain::Template::Helpers.instance_methods(false)
                                                .select { |name| ours?(Cybertrain::Template::Helpers.instance_method(name).source_location) }
end

test "the catalog names the subsystems the package's files require" do
  required = RUNTIME_FILES.flat_map { |path| File.read(File.join(ROOT, path)).scan(/^require "([^"]+)"/).flatten }
  optional = required.uniq.filter_map { |spec| Catalog::ROWS.find { |one| one[1] == spec && one[6] != PACKAGE }&.first }
  assert_equal (optional + optional.flat_map { |name| loaded_by(name) }).uniq.sort, loaded_by("agent").sort
end

# Whether the release a catalog row names may stand beside spin.toml's
# version. The catalog may be behind: a version is bumped here before there is
# a release for CyberTrain to name. It may not be ahead.
def release_not_newer?(ref, version)
  ref.match?(/\Av\d+\.\d+\.\d+\z/) && Gem::Version.new(ref.delete_prefix("v")) <= Gem::Version.new(version)
end

test "a release of the catalog newer than spin.toml's version does not pass" do
  assert release_not_newer?("v0.1.0", "0.1.0")
  assert release_not_newer?("v0.1.0", "0.2.0")
  assert release_not_newer?("v0.9.0", "0.10.0")
  assert !release_not_newer?("v0.1.1", "0.1.0")
  assert !release_not_newer?("v0.10.0", "0.9.0")
  assert !release_not_newer?("v1.0.0", "0.9.9")
  assert !release_not_newer?("main", "0.1.0")
end

test "the catalog has the package's release, its line for gen and its generator" do
  version = File.read(File.join(ROOT, "spin.toml"))[/^version = "([^"]+)"/, 1]
  row = Catalog::PACKAGES.find { |one| one[0] == PACKAGE }
  assert_equal [PACKAGE, "https://github.com/saeki-mototsune/cybertrain-agent"], row[0, 2]
  assert release_not_newer?(row[2], version), "the catalog names #{row[2]}, spin.toml has #{version}"
  lines = Catalog::GEN_LINES.select { |one| one[0] == "agent" }.map { |one| one[1] }
  assert_equal [Cybertrain::Generators::AgentTokensGenerator::EXTENSION], lines
  assert File.file?(File.join(ROOT, "#{lines[0]}.rb"))
  files = Dir.glob("*_generator.rb", base: File.join(ROOT, "cybertrain/generators"))
  assert_equal files.map { |file| file.delete_suffix("_generator.rb") }.sort,
               Catalog::GENERATORS.select { |one| one[1] == PACKAGE }.map { |one| one[0] }.sort
  assert_equal "[lock.#{PACKAGE}]", Cybertrain::Generators::AgentTokensGenerator::LOCKED
end

test "script/check-core-closure keeps the package's files and constants from the core" do
  row = CLOSURE[/^  "agent" => \{\n.*?^  \}/m].to_s
  patterns = row[/files: %w\[([^\]]*)\]/, 1].to_s.split
  assert_equal [], RUNTIME_FILES.reject { |path| patterns.any? { |pattern| File.fnmatch?(pattern, path) } }
  assert_equal [], patterns.reject { |pattern| RUNTIME_FILES.any? { |path| File.fnmatch?(pattern, path) } }
  constants = Cybertrain.constants.select { |name| ours?(Cybertrain.const_source_location(name)) }.map(&:to_s)
  assert_equal constants.sort, row[/constants: %w\[([^\]]*)\]/, 1].to_s.split.sort
end

# The keys of the translations the generator's controller, view and link ask
# for, a lazy one (`.title`) resolved by the action it is in.
def asked_keys
  keys = []
  action = ""
  Tokens.controller.each_line do |line|
    action = line[/^\s*def (\w+)/, 1] || action
    line.scan(/\bt\("([^"]+)"/) { |(key)| keys << (key.start_with?(".") ? "agent_tokens.#{action}#{key}" : key) }
  end
  [[Tokens.index_view, "agent_tokens.index"],
   [Cybertrain::CLI::AgentTokenEdits::ACCOUNT_VIEW_LINK, "accounts.edit"]].each do |text, scope|
    text.scan(/\bt\("([^"]+)"/) { |(key)| keys << (key.start_with?(".") ? "#{scope}#{key}" : key) }
  end
  keys.uniq
end

def flat(tree, prefix = nil)
  tree.flat_map do |key, value|
    name = [prefix, key].compact.join(".")
    value.is_a?(Hash) ? flat(value, name) : [name]
  end
end

# The tokens' own texts, which CyberTrain ships for the pages of this package.
def agent_key?(key)
  key.start_with?("agent_tokens.", "activerecord.attributes.agent_token.") || key == "accounts.edit.agent_tokens"
end

test "CyberTrain's dictionaries hold the texts of the token page, and no others of it" do
  # The label of the field `name` asks for it without a `t`.
  asked = (asked_keys + ["activerecord.attributes.agent_token.name"]).uniq
  ["en", "ja"].each do |locale|
    keys = flat(YAML.load_file(File.join(FRAMEWORK, "cybertrain/locales/#{locale}.yml")).fetch(locale))
    assert_equal asked.select { |key| agent_key?(key) }.sort, keys.select { |key| agent_key?(key) }.sort
    # `count:` chooses the last part of a plural's key.
    assert_equal [], asked.reject { |key| keys.include?(key) || keys.include?("#{key}.other") }
  end
end

Cybertrain::Test.run!
