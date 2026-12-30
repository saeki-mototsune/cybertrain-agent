# Changelog

## 0.1.5

- A tool takes the ids of a declared `has_many` that the action permits
  (`comment_ids: []`), as it takes those of a `has_many through:`: CyberTrain
  writes `comment_ids=` for both now. An `update` tool still leaves them out
  where `dependent:` would delete the records that are not in the list, unless
  the delete is opened too. It needs CyberTrain's main from 2c5199d.

## 0.1.4

- The generator takes a `config/routes.rb` that opens with Rails' line,
  `Rails.application.routes.draw do`, as well as with `Cybertrain::Routes.draw do`.
  It needs CyberTrain's main from 078cae5.

## 0.1.3

- `cybertrain generate agent_tokens` writes its models as Rails does:
  `class AgentToken < ApplicationRecord` and `class AgentEvent <
  ApplicationRecord`, which needs CyberTrain 0.7.0's models (main from bfe8fbf).
  Models an earlier version wrote keep working; run again, the generator prints
  the difference. A `User` that has a superclass or none takes its lines as
  before.
- A `create` tool requires a boolean or `:json` argument whose column takes no
  NULL where the model validates its presence: the `false` or the empty value a
  new record starts with counts as blank in that CyberTrain, as in Rails.

## 0.1.2

- It needs CyberTrain 0.7.0's parameters (main from 58752bb), and `gen` reads
  more of the forms of `permit` and `expect` they take. New are
  `params.expect(:id)`, which reads a value and permits nothing,
  `params[:post].permit(...)` and `params.fetch(:post, {}).permit(...)`,
  `key: :name`, an Array among the names and the list of records of a
  has_many, `items_attributes: [[:name]]`.
- `gen` stops at a list of records anywhere else (`meta: [[:source]]`, a
  has_one's), where a tool's one object would be dropped, and at an Array as
  the argument of `expect`.
- It stops at more ways to read a nested level without a permit in a `create`
  or `update`: `params[:post].fetch(:title)`, `params[:post].to_unsafe_h`,
  `post = params[:post]` and then `post[:title]`, `params.slice(:title)`. So
  it does where a name read that way goes into the permitted attributes and
  the `permit` does not list it: `post_params.merge(body: params[:post][:body])`.
- The tool of an action has the query names that it reads with
  `params.fetch(:q)`, `params.expect(:q)` and `params["q"]` too, and none for
  a nested level (`params[:filter].permit(:q)`).

- The diff that `generate agent_tokens` prints when the `Authentication`
  concern has no place for its lines shows them among the lines that
  cybertrain-authentication 0.1.1 writes (`id = session[:session_id].to_s`).

## 0.1.1 (2026-12-27)

- `cybertrain generate agent_tokens` needs nothing of `cybertrain generate
  authentication`, which CyberTrain moves to the package
  [cybertrain-authentication](https://github.com/saeki-mototsune/cybertrain-authentication).
  On a CyberTrain without that generator, 0.1.0 stops with a `NoMethodError`
  when the `User` model or the `Authentication` concern has no place for its
  lines. The diffs printed then are the same but for their line numbers.

## 0.1.0 (2026-12-27)

- Agent access, which was in CyberTrain's `main` before 0.7.0 and in none of
  its releases: tokens, REST, MCP, the OpenAPI document and the log of calls,
  under the same `require "cybertrain/agent"`.
- `cybertrain/generator/agent`, with which `spin run gen` writes
  `gen/agent.rb` of the `agent:` routes.
- `cybertrain generate agent_tokens`, which also adds that line to
  `bin/gen.rb`.
