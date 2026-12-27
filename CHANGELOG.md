# Changelog

## 0.1.2 (not released)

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
