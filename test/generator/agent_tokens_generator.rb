require "cybertrain/test"
require "tmpdir"
require "stringio"
require "cybertrain/cli/generator_gems"
require "cybertrain/generators/authentication_generator"
require_relative "../../cybertrain/generators/agent_tokens_generator"

# `cybertrain generate agent_tokens` as a command: the lines it adds to the
# application's programs and to bin/gen.rb, what it prints, a second run and
# its refusals. What it writes is cli_agent_tokens.rb's, beside this file.
# script/generator-test runs both, with checkouts of CyberTrain and of
# cybertrain-authentication, whose generator writes the applications here, on
# the load path.
RUNTIME = "require \"cybertrain/agent\""
EXTENSION = "require \"cybertrain/generator/agent\""
USER = "app/models/user.rb"
PACKAGE_ROOT = File.expand_path("../..", __dir__)

# What the block prints.
def capture
  before = $stdout
  $stdout = StringIO.new
  yield
  $stdout.string
ensure
  $stdout = before
end

# An application with `generate authentication` run over it.
class Shop
  def initialize(root)
    @root = root
  end

  attr_reader :root

  def put(path, text) = File.write(File.join(@root, path), text)
  def delete(path) = File.delete(File.join(@root, path))
  def read(path) = File.read(File.join(@root, path))

  def snapshot
    paths = Dir.glob("**/*", File::FNM_DOTMATCH, base: @root).select { |path| File.file?(File.join(@root, path)) }
    paths.sort.to_h { |path| [path, read(path)] }
  end

  # Runs the generator and answers what it printed.
  def generate(*args, force: false)
    capture { Cybertrain::Generators::AgentTokensGenerator.new(@root, args, force: force).generate }
  end

  # `cybertrain generate agent_tokens ARGS` in the application, which
  # depends on this package: [exit status, what it printed].
  def command(*args)
    toml = read("spin.toml")
    put("spin.toml", "#{toml}cybertrain-agent = { path = \"#{PACKAGE_ROOT}\" }\n") unless toml.include?("cybertrain-agent")
    status = nil
    out = capture { Dir.chdir(@root) { status = Cybertrain::CLI::GeneratorGems.run(["generate", "agent_tokens"] + args) } }
    [status, out]
  end
end

# What `cybertrain generate agent_tokens` does of the application in root for
# a caller whose locale is C, where Ruby reads a file as US-ASCII: [whether it
# succeeded, what it printed]. In a process of its own, since the encoding is
# read when Ruby starts.
def generate_in_c_locale(root)
  code = 'require "cybertrain/cli/generator_gems"; require ARGV[0]; ' \
         'Cybertrain::Generators::AgentTokensGenerator.new(ARGV[1], []).generate'
  paths = $LOAD_PATH.flat_map { |path| ["-I", path.to_s] }
  generator = "#{PACKAGE_ROOT}/cybertrain/generators/agent_tokens_generator"
  out = IO.popen({ "LC_ALL" => "C", "LANG" => "C", "RUBYOPT" => nil },
                 [RbConfig.ruby, *paths, "-e", code, generator, root], err: [:child, :out], &:read)
  [$?.success?, out.force_encoding("UTF-8")]
end

def shop(database = "sqlite")
  Dir.mktmpdir("agent-tokens-generator") do |dir|
    root = File.join(File.realpath(dir), "shop")
    capture do
      Dir.chdir(dir) { Cybertrain::CLI::NewApp.create("shop", "{ path = \"../cybertrain\" }", database) }
      Cybertrain::Generators::Authentication.generate(root)
    end
    yield Shop.new(root)
  end
end

test "both programs require the subsystem" do
  shop do |app|
    app.generate
    ["bin/shop.rb", "bin/db.rb"].each { |path| assert_equal 1, app.read(path).lines.count { |line| line.start_with?(RUNTIME) } }
  end
end

# `require "cybertrain"` and "cybertrain/mysql" load the framework's own
# subsystems, which this one is not.
test "they do beside an entry that loads every subsystem" do
  shop do |app|
    ["bin/shop.rb", "bin/db.rb"].each { |path| app.put(path, "require 'cybertrain'\nrequire_relative \"../config/app\"\n") }
    app.generate
    ["bin/shop.rb", "bin/db.rb"].each do |path|
      assert_equal "require 'cybertrain'\n#{RUNTIME}\nrequire_relative \"../config/app\"\n", app.read(path)
    end
  end
  shop("mysql") do |app|
    app.generate
    ["bin/shop.rb", "bin/db.rb"].each { |path| assert_includes app.read(path), "\nrequire \"cybertrain/mysql\"\n#{RUNTIME}\n" }
  end
end

test "bin/gen.rb requires the extension after the generator, before the routes" do
  shop do |app|
    before = app.read("bin/gen.rb")
    out = app.generate
    assert_equal before.sub("require \"cybertrain/generator\"\n", "require \"cybertrain/generator\"\n#{EXTENSION}\n"),
                 app.read("bin/gen.rb")
    refute before == app.read("bin/gen.rb")
    assert_includes out, "insert bin/gen.rb (#{EXTENSION})\n"
  end
end

test "a second run changes nothing and prints no line of a change" do
  [false, true].each do |force|
    shop do |app|
      first = app.generate
      %w[create insert route].each { |word| assert(first.lines.any? { |line| line.start_with?("#{word} ") }, word) }
      before = app.snapshot
      again = app.generate(force: force)
      assert_equal before, app.snapshot
      assert_equal [], again.lines.grep(/\A(insert|create|force|route|manual|skip)\b/)
      assert_includes again, "identical bin/gen.rb (#{EXTENSION})\n"
    end
  end
end

test "what comes next names spin lock until the package is locked" do
  shop do |app|
    steps = ["  resources :articles, agent: true  # in config/routes.rb: the actions programs may call",
             "  cybertrain db migrate",
             "  cybertrain server      # then sign in and open /account/agent_tokens",
             "  cybertrain test        # test/controllers/agent_tokens_controller_test.rb among the others"]
    # Another package is locked, this one is not.
    app.put("spin.lock", "[lock.cybertrain-agent-more]\nversion = \"0.1.0\"\n# [lock.cybertrain-agent]\n")
    unlocked = app.generate
    assert unlocked.end_with?("\n\nnext:\n#{steps[0]}\n  cybertrain spin lock\n#{steps[1..].join("\n")}\n"), unlocked
    app.put("spin.lock", "[lock.cybertrain-agent]\nversion = \"0.1.0\"\npath = \"../cybertrain-agent\"\n")
    locked = app.generate
    assert locked.end_with?("\n\nnext:\n#{steps.join("\n")}\n"), locked
  end
end

test "a spin.lock that is not ASCII is read in the C locale" do
  shop do |app|
    app.put("spin.lock", "# ロックファイル\n[lock.cybertrain-agent]\nversion = \"0.1.0\"\n")
    ok, out = generate_in_c_locale(app.root)
    assert ok, out
    refute out.include?("cybertrain spin lock"), out
  end
end

test "an argument is refused with the usage" do
  shop do |app|
    before = app.snapshot
    error = assert_raises(Cybertrain::CLI::InvalidArgument) { app.generate("Article") }
    assert_equal "usage: cybertrain generate agent_tokens [--force]", error
    assert_equal before, app.snapshot
    status, out = app.command("--days")
    assert_equal [1, "error: usage: cybertrain generate agent_tokens [--force]\n"], [status, out]
  end
end

test "the command finds it in the application's package, and --help changes nothing" do
  shop do |app|
    status, help = app.command("--help")
    assert_equal 0, status
    assert help.start_with?("usage: cybertrain generate agent_tokens [--force]\n"), help
    ["--force: overwrite the files it writes whole", "Exits with 1", "`agent:` in config/routes.rb",
     "and no others"].each { |words| assert_includes help, words }
    refute File.exist?(File.join(app.root, "app/models/agent_token.rb"))
    assert_equal 0, app.command[0]
    assert File.exist?(File.join(app.root, "app/models/agent_token.rb"))
  end
end

test "--force overwrites a file that was edited" do
  shop do |app|
    app.generate
    whole = app.read("app/models/agent_event.rb")
    app.put("app/models/agent_event.rb", "class AgentEvent\nend\n")
    status, out = app.command
    assert_equal 0, status
    assert_includes out, "manual  app/models/agent_event.rb"
    assert_equal "class AgentEvent\nend\n", app.read("app/models/agent_event.rb")
    status, out = app.command("--force")
    assert_equal 0, status
    assert_includes out, "force  app/models/agent_event.rb\n"
    assert_equal whole, app.read("app/models/agent_event.rb")
  end
end

test "a line without its place fails the command after the rest is written" do
  shop do |app|
    model = app.read(USER).sub("class User\n", "class Person\n")
    app.put(USER, model)
    status, out = app.command
    assert_equal 1, status
    assert out.end_with?("among the others\n\nerror: not finished: add the lines of the diffs above to #{USER}\n"), out
    assert_includes out, "\n+  def revoke_agent_tokens_on_new_password\n"
    assert_equal model, app.read(USER)
    assert_includes app.read("bin/gen.rb"), "\n#{EXTENSION}\n"
    assert_includes app.read("bin/shop.rb"), "\n#{RUNTIME}"
  end
end

# The diffs are what is left to do by hand: a step after the edits that fails
# must not take them with it.
test "the diffs are printed before a later step that fails" do
  shop do |app|
    app.put(USER, app.read(USER).sub("class User\n", "class Person\n"))
    app.put("bin/gen.rb", "# 生成\n#{app.read("bin/gen.rb")}")
    _ok, out = generate_in_c_locale(app.root)
    assert_includes out, "\n+  def revoke_agent_tokens_on_new_password\n"
  end
end

test "an application without the authentication is refused before anything is written" do
  shop do |app|
    path = "app/controllers/application_controller.rb"
    app.put(path, app.read(path).sub("  include Authentication\n", ""))
    before = app.snapshot
    error = assert_raises(Cybertrain::CLI::InvalidArgument) { app.generate }
    assert_includes error, "run cybertrain generate authentication first"
    assert_equal before, app.snapshot
  end
end

Cybertrain::Test.run!
