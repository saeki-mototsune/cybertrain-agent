require "cybertrain/cli"
require "cybertrain/test"
require "cybertrain/generators/authentication_generator"
require_relative "../../cybertrain/generators/agent_tokens_generator"

# The short texts the generator makes a diff of when a file of the application
# has no place for its lines (AgentTokens.standard_text), held to the files
# `generate authentication` writes: the package cybertrain-authentication has
# to be at hand for this test, and not where the generator runs.
CONCERN = Cybertrain::CLI::AgentTokenEdits::CONCERN
USER_MODEL = Cybertrain::CLI::AgentTokenEdits::USER_MODEL

# [path, --confirmable, database, the whole file `generate authentication` writes]
CASES = [CONCERN, USER_MODEL].flat_map do |path|
  [false, true].flat_map do |confirmable|
    ["sqlite", "mysql"].map do |database|
      whole = if path == CONCERN
                Cybertrain::Generators::Authentication.authentication_concern("shop", confirmable)
              else
                Cybertrain::Generators::Authentication.user_model("shop", confirmable, database)
              end
      [path, confirmable, database, whole]
    end
  end
end

def label(one) = "#{one[0]}#{" --confirmable" if one[1]} on #{one[2]}"
def short(one) = Cybertrain::Generators::AgentTokens.standard_text(one[0], one[1])

# The diff the generator prints for a text of the file, its hunks' line numbers
# taken out.
def printed(path, text)
  wanted = Cybertrain::CLI::AgentTokenEdits.edit(path, text)
  Cybertrain::CLI::LineDiff.unified(path, text, wanted).gsub(/^@@ .* @@$/, "@@")
end

test "every line of a short text is in the generated file, in order" do
  CASES.each do |one|
    lines = one[3].lines
    at = 0
    short(one).each_line do |line|
      found = (at...lines.size).find { |i| lines[i] == line }
      refute found.nil?, "#{label(one)}: #{line.inspect} is not after line #{at}"
      at = found + 1
    end
  end
end

test "its diff has the lines, and the lines around them, of the generated file's" do
  CASES.each do |one|
    expected = printed(one[0], one[3])
    assert_equal [label(one), 2], [label(one), expected.lines.count("@@\n")]
    assert_equal [label(one), expected], [label(one), printed(one[0], short(one))]
  end
end

# `git apply` puts a hunk that starts at line 1 at the start of a file and
# nowhere else, where `patch` looks for its lines.
test "no hunk of its diff starts at line 1" do
  CASES.each do |one|
    text = short(one)
    diff = Cybertrain::CLI::LineDiff.unified(one[0], text, Cybertrain::CLI::AgentTokenEdits.edit(one[0], text))
    starts = diff.scan(/^@@ -(\d+)/).flatten.map(&:to_i)
    assert_equal [label(one), 2], [label(one), starts.size]
    refute starts.include?(1), "#{label(one)}: #{starts}"
  end
end

test "it is Ruby, and shorter than the file" do
  CASES.each do |one|
    RubyVM::InstructionSequence.compile(short(one))
    assert short(one).lines.size < 60, label(one)
  end
end

# CyberTrain's CLI::Authentication lets go of them: the package that has them
# is one the application need not have.
test "the generator asks nobody for the whole files" do
  sources = Dir.glob(File.expand_path("../../cybertrain/**/*.rb", __dir__))
  refute sources.empty?
  sources.each { |path| refute File.read(path).match?(/\bauthentication_concern\b|\buser_model\b|\bGenerators::Authentication\b/), path }
end

Cybertrain::Test.run!
