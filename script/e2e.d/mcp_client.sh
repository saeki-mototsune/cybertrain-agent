# The MCP client of an official SDK, sourced by script/served-e2e:
# mcp_client/client.mjs with the packages of
# mcp_client/package-lock.json, one version each, with their checksums.

# shellcheck shell=bash

# `mcp_client_check URL TOKEN PLAN` (client.mjs says what a PLAN is). The
# packages go into a scratch directory, never into the checkout, and none of
# their scripts run. A machine without Node skips the check and says so; CI
# has to have it. A skip leaves why in MCP_CLIENT_SKIPPED, for the caller's
# last line.
MCP_CLIENT_SKIPPED=""
mcp_client_check() {
  local dir rc=0
  if ! mcp_client_node; then
    [ -z "${CI:-}" ] || fail "no Node.js 20 or later with npm, which the MCP client needs"
    MCP_CLIENT_SKIPPED="the MCP client needs Node.js 20 or later with npm"
    step "SKIPPED: $MCP_CLIENT_SKIPPED"
    return 0
  fi
  dir=$(e2e_workdir mcp-client)
  cp "$PACKAGE/script/e2e.d/mcp_client/"* "$dir/"
  (cd "$dir" && npm ci --ignore-scripts --no-audit --no-fund) > "$dir/npm.log" 2>&1 || { cat "$dir/npm.log" >&2; fail "npm ci in $dir"; }
  MCP_TOKEN=$2 node "$dir/client.mjs" "$1" "$3" || rc=$?
  rm -rf "$dir"
  [ "$rc" = 0 ] || fail "the MCP client against $1"
}

mcp_client_node() {
  command -v npm > /dev/null && node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 20 ? 0 : 1)' 2> /dev/null
}
