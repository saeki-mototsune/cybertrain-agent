# `cybertrain generate agent_tokens`: access tokens with which programs act
# for the users of an application that depends on this package and has
# `generate authentication`. The command finds it there and runs it under
# Ruby: no program compiles it. agent_tokens/files.rb says what it writes
# and edits; besides that it adds
#
#   bin/gen.rb   require "cybertrain/generator/agent"
#
# with which `spin run gen` makes gen/agent.rb of the `agent:` routes. Run
# again it changes nothing.
require "cybertrain/cli/generator_base"
require_relative "agent_tokens/files"

class Cybertrain::Generators::AgentTokensGenerator < Cybertrain::Generators::Base
  usage Cybertrain::Generators::AgentTokens::USAGE

  EXTENSION = "cybertrain/generator/agent"
  LOCKED = "[lock.cybertrain-agent]"

  # The command fails when a file had no place for its lines, since programs
  # are refused, or tokens outlive a password, until they are added.
  def generate
    refuse self.class.usage unless args.empty?

    outcome = Cybertrain::Generators::AgentTokens.generate_agent_tokens(root, force?)
    add_gen_extension(EXTENSION)
    outcome.files.manual.each { |diff| puts diff }
    print_next
    return if outcome.blocked.empty?

    puts ""
    refuse "not finished: add the lines of the diffs above to #{outcome.blocked.join(", ")}"
  end

  private

  def print_next
    puts ""
    puts "next:"
    puts "  resources :articles, agent: true  # in config/routes.rb: the actions programs may call"
    puts "  cybertrain spin lock" unless locked?
    puts "  cybertrain db migrate"
    puts "  cybertrain server      # then sign in and open /account/agent_tokens"
    puts "  cybertrain test        # test/controllers/agent_tokens_controller_test.rb among the others"
  end

  # Whether spin.lock pins this package. An application that names it by a
  # path can run the generator before `spin lock`.
  def locked?
    path = File.join(root, "spin.lock")
    File.file?(path) && File.read(path).lines.any? { |line| line.strip == LOCKED }
  end
end
