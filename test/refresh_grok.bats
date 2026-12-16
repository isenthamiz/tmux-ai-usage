#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031
load test_helper

setup() {
  setup_env
  setup_grok unified
  unset CURL_SHIM_HTTP CURL_SHIM_EXIT GROK_SHIM_KEYCHAIN_EXIT GROK_SHIM_DB_FAIL
}

NOW=1795074751
# Plain JWT: exp 2029, sub auth0|testuser
export GROK_TEST_JWT='eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJhdXRoMHx0ZXN0dXNlciIsImV4cCI6MTg5MzQ1NjAwMH0.sig'

@test "refresh writes a live unified Grok Build snapshot" {
  seed_snapshot_grok unified-weekly $((NOW - 120))
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "ok" ]
  [ "$(jq -c '[.windows[].label]' "$CACHE/grok.json")" = '["wk"]' ]
  [ "$(curl_calls)" = 1 ]
}

@test "legacy refresh calls usage-summary after sand" {
  seed_snapshot_grok legacy-two-pools $((NOW - 120))
  export CURL_SHIM_SAND_RESPONSE="$FIXTURES/grok/sand-legacy-flag.json"
  export CURL_SHIM_SUMMARY_RESPONSE="$FIXTURES/grok/summary-legacy.json"
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "ok" ]
  [ "$(jq -c '[.windows[].label]' "$CACHE/grok.json")" = '["mo-auto","mo-api"]' ]
  [ "$(curl_calls)" = 2 ]
}

@test "missing curl is missing_dep" {
  rm -f "$CACHE/grok.json"
  export AI_USAGE_TEST_NO_CURL=1
  AI_USAGE_NOW=$NOW run refresh grok
  unset AI_USAGE_TEST_NO_CURL
  [ "$(jq -r .status "$CACHE/grok.json")" = "missing_dep" ]
}

@test "missing sqlite3 is missing_dep" {
  rm -f "$CACHE/grok.json"
  export AI_USAGE_TEST_NO_SQLITE3=1
  AI_USAGE_NOW=$NOW run refresh grok
  unset AI_USAGE_TEST_NO_SQLITE3
  [ "$(jq -r .status "$CACHE/grok.json")" = "missing_dep" ]
}

@test "missing openssl is missing_dep" {
  rm -f "$CACHE/grok.json"
  export AI_USAGE_TEST_NO_OPENSSL=1
  AI_USAGE_NOW=$NOW run refresh grok
  unset AI_USAGE_TEST_NO_OPENSSL
  [ "$(jq -r .status "$CACHE/grok.json")" = "missing_dep" ]
}

@test "no token in state DB is signed_out" {
  rm -f "$CACHE/grok.json"
  unset GROK_SHIM_TOKEN
  AI_USAGE_NOW=$((NOW + 120)) run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "signed_out" ]
  [ "$(curl_calls)" = 0 ]
}

@test "the token is read while the Grok Build app is closed" {
  export GROK_SHIM_DB_FAIL=closed
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "ok" ]
  [ "$(curl_calls)" = 1 ]
}

@test "the closed-app read handles spaces and URI characters in the path" {
  export GROK_SHIM_DB_FAIL=closed
  export GROK_STATE_DB="$BATS_TEST_TMPDIR/App Support 100%25 #1?/state.vscdb"
  mkdir -p "${GROK_STATE_DB%/*}"
  touch "$GROK_STATE_DB"
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "ok" ]
}

@test "no token while the Grok Build app is closed is signed_out" {
  export GROK_SHIM_DB_FAIL=closed
  unset GROK_SHIM_TOKEN
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "signed_out" ]
}

@test "a state DB that can't be read is error, not signed_out" {
  export GROK_SHIM_DB_FAIL=all
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "error" ]
  [ "$(jq -r .error "$CACHE/grok.json")" = "could not read the Grok Build app's database" ]
  [ "$(curl_calls)" = 0 ]
}

@test "a missing state DB is signed_out" {
  rm -f "$GROK_STATE_DB"
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "signed_out" ]
}

@test "expired JWT is signed_out without a request" {
  export GROK_SHIM_TOKEN='eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJhdXRoMHx0ZXN0dXNlciIsImV4cCI6MTAwMDAwMDAwMH0.sig'
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "signed_out" ]
  [ "$(curl_calls)" = 0 ]
}

@test "HTTP 401 from get-sand-usage-status is signed_out" {
  export CURL_SHIM_HTTP=401
  export CURL_SHIM_SAND_RESPONSE=/dev/null
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -r .status "$CACHE/grok.json")" = "signed_out" ]
}

@test "refused Keychain access is missing_dep" {
  rm -f "$CACHE/grok.json"
  export GROK_SHIM_TOKEN='cursor-safe-storage:v1:bm9uZQ=='
  unset GROK_TEST_JWT
  export GROK_SHIM_KEYCHAIN_EXIT=1
  printf 'User canceled the operation.\n' >"$BATS_TEST_TMPDIR/sec-err.txt"
  export GROK_SHIM_KEYCHAIN_STDERR="$BATS_TEST_TMPDIR/sec-err.txt"
  AI_USAGE_NOW=$((NOW + 120)) run refresh grok
  unset GROK_SHIM_KEYCHAIN_EXIT GROK_SHIM_KEYCHAIN_STDERR
  export GROK_TEST_JWT='eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJhdXRoMHx0ZXN0dXNlciIsImV4cCI6MTg5MzQ1NjAwMH0.sig'
  [ "$(jq -r .status "$CACHE/grok.json")" = "missing_dep" ]
}

@test "a plan with no quota drops the earlier reading and retries at the refresh interval" {
  seed_snapshot_grok unified-weekly $((NOW - 120))
  export CURL_SHIM_SAND_RESPONSE="$FIXTURES/grok/sand-no-quota.json"
  AI_USAGE_NOW=$NOW run refresh grok
  [ "$(jq -c '{status, ok_at, retry_at, windows}' "$CACHE/grok.json")" = \
    "{\"status\":\"no_quota\",\"ok_at\":null,\"retry_at\":$((NOW + 60)),\"windows\":[]}" ]
}
