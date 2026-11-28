#!/usr/bin/env bats
# Needs the real claude CLI; skipped without it. No sign-in required.

load helpers

setup() {
  have_claude || skip "claude CLI not on PATH"
  export CLAUDE_CONFIG_DIR="$BATS_TEST_TMPDIR/cfg"
  mkroot
}

@test "assembled one-entry catalog passes validate --strict" {
  cp "$REPO/tests/fixtures/kit-sample.json" "$ROOT/entries/sample.json"
  run "$ASM" --root "$ROOT"
  [ "$status" -eq 0 ]
  run claude plugin validate --strict "$ROOT" </dev/null
  [ "$status" -eq 0 ]
  [[ "$output" == *"Validation passed"* ]]
}

@test "empty catalog fails validate --strict (warns only without it)" {
  run "$ASM" --root "$ROOT"
  run claude plugin validate "$ROOT" </dev/null
  [ "$status" -eq 0 ]
  run claude plugin validate --strict "$ROOT" </dev/null
  [ "$status" -ne 0 ]
}

@test "smoke-install exposes one skill from a local fixture catalog" {
  SKILLSET_ROOT="$REPO/tests/fixtures/smoke" run "$REPO/bin/smoke-install" demo
  [ "$status" -eq 0 ]
}

@test "smoke-install fails for a plugin with two skills" {
  cp -R "$REPO/tests/fixtures/smoke" "$BATS_TEST_TMPDIR/two"
  mkdir -p "$BATS_TEST_TMPDIR/two/plug/skills/second"
  printf -- '---\nname: second\ndescription: Use when testing.\n---\nbody\n' \
    >"$BATS_TEST_TMPDIR/two/plug/skills/second/SKILL.md"
  SKILLSET_ROOT="$BATS_TEST_TMPDIR/two" run "$REPO/bin/smoke-install" demo
  [ "$status" -eq 1 ]
  [[ "$output" == *"2 skills"* ]]
}

@test "bin/validate skips an empty catalog" {
  run "$ASM" --root "$ROOT"
  SKILLSET_ROOT="$ROOT" run "$REPO/bin/validate"
  [ "$status" -eq 0 ]
  [[ "$output" == *"skip"* ]]
}

@test "bin/validate passes a catalog with an entry" {
  cp "$REPO/tests/fixtures/kit-sample.json" "$ROOT/entries/sample.json"
  run "$ASM" --root "$ROOT"
  SKILLSET_ROOT="$ROOT" run "$REPO/bin/validate"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Validation passed"* ]]
}

@test "bin/validate fails a catalog the CLI rejects" {
  cp "$REPO/tests/fixtures/kit-sample.json" "$ROOT/entries/sample.json"
  run "$ASM" --root "$ROOT"
  sed -i.bak 's/"hop-top-kit"/"hop top kit"/' "$ROOT/.claude-plugin/marketplace.json"
  SKILLSET_ROOT="$ROOT" run "$REPO/bin/validate"
  [ "$status" -ne 0 ]
}
