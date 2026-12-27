# Changelog

## 0.1.0 (not released)

- Agent access, which was in CyberTrain's `main` before 0.7.0 and in none of
  its releases: tokens, REST, MCP, the OpenAPI document and the log of calls,
  under the same `require "cybertrain/agent"`.
- `cybertrain/generator/agent`, with which `spin run gen` writes
  `gen/agent.rb` of the `agent:` routes.
- `cybertrain generate agent_tokens`, which also adds that line to
  `bin/gen.rb`.
