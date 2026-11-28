#!/usr/bin/env bats

load helpers

SMOKE="$REPO/bin/smoke-install"

# Stub claude: logs argv and CLAUDE_CONFIG_DIR; reports $STUB_SKILLS skills.
setup() {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  export STUB_LOG="$BATS_TEST_TMPDIR/stub.log"
  cat >"$BATS_TEST_TMPDIR/bin/claude" <<'STUB'
#!/bin/sh
echo "cfg=$CLAUDE_CONFIG_DIR :: $*" >>"$STUB_LOG"
[ -n "$CLAUDE_CONFIG_DIR" ] && : >"$CLAUDE_CONFIG_DIR/touched"
case "$2" in
  details)
    echo "Component inventory"
    echo "  Skills (${STUB_SKILLS:-1})  s"
    echo "  Agents (0)"
    ;;
  install) [ -n "$STUB_FAIL_INSTALL" ] && exit 1 ;;
esac
exit 0
STUB
  chmod +x "$BATS_TEST_TMPDIR/bin/claude"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  export REAL_CFG="$BATS_TEST_TMPDIR/real-config"
  mkdir -p "$REAL_CFG"
}

@test "exit 2 when claude is not on PATH" {
  export PATH="$BATS_TEST_TMPDIR/none:/usr/bin:/bin"
  if command -v claude >/dev/null; then skip "claude present in base PATH"; fi
  run "$SMOKE" a
  [ "$status" -eq 2 ]
  [[ "$output" == *"claude"* ]]
}

@test "exit 2 without plugin arguments" {
  run "$SMOKE"
  [ "$status" -eq 2 ]
}

@test "passes with exactly one skill; runs add, install, details in order" {
  run "$SMOKE" demo
  [ "$status" -eq 0 ]
  run grep -o ':: .*' "$STUB_LOG"
  [ "${lines[0]}" = ":: plugin marketplace add $REPO" ]
  [ "${lines[1]}" = ":: plugin install demo@hop-top" ]
  [ "${lines[2]}" = ":: plugin details demo" ]
}

@test "checks every named plugin" {
  run "$SMOKE" one two
  [ "$status" -eq 0 ]
  run grep -c 'plugin details' "$STUB_LOG"
  [ "$output" = "2" ]
}

@test "fails on zero skills" {
  STUB_SKILLS=0 run "$SMOKE" demo
  [ "$status" -eq 1 ]
  [[ "$output" == *"demo"* && "$output" == *"0 skills"* ]]
}

@test "fails on two skills" {
  STUB_SKILLS=2 run "$SMOKE" demo
  [ "$status" -eq 1 ]
  [[ "$output" == *"2 skills"* ]]
}

@test "fails when install fails" {
  STUB_FAIL_INSTALL=1 run "$SMOKE" demo
  [ "$status" -eq 1 ]
}

@test "uses a scratch config dir, never the caller's, and removes it" {
  CLAUDE_CONFIG_DIR="$REAL_CFG" run "$SMOKE" demo
  [ "$status" -eq 0 ]
  [ ! -e "$REAL_CFG/touched" ]
  cfg="$(sed -n '1s/^cfg=\([^ ]*\) ::.*/\1/p' "$STUB_LOG")"
  [ -n "$cfg" ] && [ "$cfg" != "$REAL_CFG" ]
  [ ! -e "$cfg" ]
}

@test "SKILLSET_ROOT overrides the catalog checkout" {
  SKILLSET_ROOT="$BATS_TEST_TMPDIR" run "$SMOKE" demo
  [ "$status" -eq 0 ]
  grep -q ":: plugin marketplace add $BATS_TEST_TMPDIR\$" "$STUB_LOG"
}

@test "marketplace name constant matches catalog.json" {
  want="$(python3 -c 'import json; print(json.load(open("'"$REPO"'/catalog.json"))["name"])')"
  run "$SMOKE" demo
  grep -q "install demo@$want\$" "$STUB_LOG"
}

@test "bin/validate exits 2 when claude is not on PATH" {
  export PATH="$BATS_TEST_TMPDIR/none:/usr/bin:/bin"
  if command -v claude >/dev/null; then skip "claude present in base PATH"; fi
  run "$REPO/bin/validate"
  [ "$status" -eq 2 ]
}
