require "cybertrain/generator"
require "cybertrain/generator/agent"
require "cybertrain/generator"
require "cybertrain/generator/agent"
require "tmpdir"
require "cybertrain/test"
require_relative "support/file_tree"

# The first two lines are those of an application's bin/gen.rb, in the order
# the README gives, here once more after them: the extension is registered
# once, and an application whose routes open nothing to programs gets
# nothing of it. Text only (no database).
GEN_ENTRY_ROOT = Dir.mktmpdir("cybertrain-gen-entry")
at_exit { FileTree.remove(GEN_ENTRY_ROOT) }

def write_entry(rel, source)
  FileTree.make_dirs(File.dirname("#{GEN_ENTRY_ROOT}/#{rel}"))
  File.write("#{GEN_ENTRY_ROOT}/#{rel}", source)
  nil
end

def run_entry(args = [""])
  Cybertrain::Gen::Runner.run(GEN_ENTRY_ROOT, args.reject { |arg| arg == "" })
end

write_entry("app/controllers/application_controller.rb", "class ApplicationController < Cybertrain::Controller\nend\n")
write_entry("app/controllers/notes_controller.rb", "class NotesController < ApplicationController\n  def index\n  end\nend\n")

test "one extension, agent, is registered" do
  names = Cybertrain::Gen::Extensions::ALL.map(&:extension_name)
  assert_equal ["agent"], names
  assert !Cybertrain::Gen::Extensions.register_extension(Cybertrain::Gen::AgentExtension.new)
  assert_equal 1, Cybertrain::Gen::Extensions::ALL.size
end

test "an agent: route is the extension's to judge: without the tokens' models it is refused" do
  Cybertrain::Routes.reset!
  Cybertrain::Routes.draw { resources :notes, only: [:index], agent: true }
  assert_equal 1, run_entry
  assert !File.exist?("#{GEN_ENTRY_ROOT}/gen")
end

test "routes that open nothing get no gen/agent.rb and no line in gen/app.rb" do
  Cybertrain::Routes.reset!
  Cybertrain::Routes.draw { resources :notes, only: [:index] }
  assert_equal 0, run_entry
  assert !File.exist?("#{GEN_ENTRY_ROOT}/gen/agent.rb")
  app = File.read("#{GEN_ENTRY_ROOT}/gen/app.rb")
  assert_includes app, "require_relative \"controllers\"\n"
  assert app.index("agent").nil?, app
  assert_equal 0, run_entry(["--check"])
end

Cybertrain::Test.run!
