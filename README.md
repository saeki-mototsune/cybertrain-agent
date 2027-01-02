# cybertrain-agent

Agent access for [CyberTrain](https://github.com/saeki-mototsune/CyberTrain)
applications: AI agents, scripts and other services call the actions an
application already has, as one of its users, over plain HTTP or as an MCP
client. A user issues a token per program, every call leaves a row in a log,
and an OpenAPI document describes what may be called. It is a spin package,
compiled into the application that depends on it.

```sh
cybertrain spin add cybertrain-agent --git https://github.com/saeki-mototsune/cybertrain-agent --ref v0.1.5
cybertrain generate agent_tokens
```

It needs CyberTrain 0.7.0 or newer, and an application with `cybertrain
generate authentication`, a generator of the package
[cybertrain-authentication](https://github.com/saeki-mototsune/cybertrain-authentication).
An application that has its authentication already does not need that package.
No older release of CyberTrain has agent access.

`cybertrain generate agent_tokens` writes the tables, the models, the page
`/account/agent_tokens`, the tasks `agent_token:issue`, `:list`, `:revoke` and
`:prune`, and their tests. It makes these edits, and leaves what is there
already as it is:

| File | |
| --- | --- |
| `bin/NAME.rb`, `bin/db.rb` | `require "cybertrain/agent"` |
| `bin/gen.rb` | `require "cybertrain/generator/agent"`, after `require "cybertrain/generator"` |
| `config/routes.rb` | the three routes of the page |
| `app/controllers/concerns/authentication.rb` | a line in `resume_session` and the method `resume_agent`: the token's owner is `@current_user`, so every `before_action` judges a program as it judges its user |
| `app/models/user.rb` | a callback that ends the user's tokens with the password |
| `app/views/accounts/edit.html.erb` | a link to the page |
| `app/controllers/accounts_controller.rb`, `app/controllers/passwords_controller.rb`, `lib/tasks/user.rake` | their comments say that the tokens end too |

A file you edited is left alone and its diff printed, unless you give
`--force`. When the concern or the `User` model has no place for its lines,
the command prints them and exits with 1: add them by hand, since without them
programs are refused, or tokens outlive a password. Go by the lines around
each change: the line numbers are not your file's.

The require lines are needed beside `require "cybertrain"` and
`require "cybertrain/mysql"` too: they load the framework's own subsystems,
not this one.

## Using it

Nothing is open until a route says so:

```ruby
resources :articles, agent: true                # index, show, create, update
resources :tags,     agent: [:index, :destroy]  # a delete only when it is named
```

`spin run gen` then writes `gen/agent.rb`: a tool per action, with the
arguments its `permit` takes. After `cybertrain db migrate`, sign in, issue a
token at `/account/agent_tokens`, and send it as `Authorization: Bearer
ctat_...` to the actions themselves (REST), to `/mcp` (MCP) or to
`/openapi.json`. CyberTrain's
[guide](https://github.com/saeki-mototsune/CyberTrain/blob/main/docs/guide/agents.md)
has the rest: what a program can send and what it gets back, connecting an
agent, the tokens and the log.

| `require` | |
| --- | --- |
| `cybertrain/agent` | what answers a request with a token: the token's check and its limits, REST, MCP, OpenAPI and the rows of the log. `gen/app.rb` requires it for `agent:` routes, and the generated models name it |
| `cybertrain/generator/agent` | `gen/agent.rb` and its lines in `gen/app.rb` |

## Without it

The framework keeps the option `agent:` and refuses it when `bin/gen.rb` lacks
the line above. It also keeps `agent_request?` in controllers, the 404 and the
403 for a program where nothing is open or nobody asked who its user is, the
settings, and the texts of the token page. `cybertrain generate authentication
--force` keeps the lines `generate agent_tokens` added, with this package or
without it.

An application without `agent:` routes needs no package.

## Settings

They are CyberTrain's (`config/app.rb`, `Cybertrain::Config`), or environment
variables:

| Variable | Attribute | Default |
| --- | --- | --- |
| `CYBERTRAIN_AGENT_RATE_LIMIT` | `agent_rate_limit` | `60` requests a minute per token |
| `CYBERTRAIN_AGENT_FAILURE_LIMIT` | `agent_failure_limit` | `20` requests a minute with an invalid token per client address |
| `CYBERTRAIN_OPENAPI_PATH` | `openapi_path` | `"/openapi.json"`; an empty value turns the document off |
| `CYBERTRAIN_AGENT_PATH` | `agent_path` | `"/mcp"`; an empty value turns the MCP server off |

`0` turns a limit off.

## Development

```sh
spin test                         # script/generator-test and script/test: what `spin publish` asks for
script/test                       # every test, compiled: some minutes each
script/test agent_mcp gen_agent   # these ones
script/test --cruby               # the same under Ruby, in seconds: no proof that they compile
script/generator-test             # what the generator writes; needs no Spinel
script/served-e2e                 # an application with tokens, built, served and called
```

They use a checkout of CyberTrain in `../CyberTrain`, or in `CYBERTRAIN_ROOT`,
and `script/test` needs Ruby and the Spinel release that checkout pins on
`PATH`. The generated models of `test/fixtures/gen_agent` are not committed:
`script/test` writes them with that checkout's gen.

`spin test`, which `spin publish` runs first, is the program `test/package.rb`:
it runs `script/generator-test` and `script/test`, compiled, and shows their
output only when they fail. The tests in `test/framework` need the framework,
which this package does not depend on, so `script/test` runs them in a package
that depends on both.

`script/generator-test` and `script/served-e2e` start from an application with
`generate authentication`, and use a checkout of cybertrain-authentication in
`../cybertrain-authentication`, or in `CYBERTRAIN_AUTHENTICATION_ROOT`. A
CyberTrain that still has that generator itself runs its own in
`script/served-e2e`, whose last line says which one ran.

`script/served-e2e` also needs Node.js 20 or later, for the official MCP SDK's
client; without it that check is skipped and said so, except under CI. CI
(`.github/workflows/ci.yml`) runs all of the above on CyberTrain's main, also
once a week, or on the branch or release given when it is started by hand.

## License

MIT, see [LICENSE](LICENSE).
