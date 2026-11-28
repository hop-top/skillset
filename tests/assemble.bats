#!/usr/bin/env bats

load helpers

setup() { mkroot; }

asm() { run "$ASM" --root "$ROOT" "$@"; }

@test "one member assembles with catalog header" {
  member alpha "[$(gsub a-one)]"
  asm
  [ "$status" -eq 0 ]
  python3 - "$ROOT/.claude-plugin/marketplace.json" <<'PY'
import json, sys
c = json.load(open(sys.argv[1]))
assert c["name"] == "hop-top", c
assert c["owner"]["name"], c
assert c["description"], c
assert [p["name"] for p in c["plugins"]] == ["a-one"], c
PY
}

@test "two members assemble in file-name order" {
  member zeta "[$(gsub z-one)]"
  member alpha "[$(gsub a-one), $(gsub a-two)]"
  asm
  [ "$status" -eq 0 ]
  [ "$(names)" = "a-one a-two z-one" ]
}

@test "empty entries dir assembles an empty catalog" {
  asm
  [ "$status" -eq 0 ]
  [ "$(names)" = "" ]
}

@test "assemble is idempotent and --check passes after it" {
  member alpha "[$(gsub a-one)]"
  asm
  cp "$ROOT/.claude-plugin/marketplace.json" "$BATS_TEST_TMPDIR/first.json"
  asm
  cmp "$ROOT/.claude-plugin/marketplace.json" "$BATS_TEST_TMPDIR/first.json"
  asm --check
  [ "$status" -eq 0 ]
}

@test "github and url sources are accepted" {
  member alpha '[{"name":"g","source":{"source":"github","repo":"hop-top/g"}},
    {"name":"u","source":{"source":"url","url":"https://example.com/u.git"}}]'
  asm
  [ "$status" -eq 0 ]
  [ "$(names)" = "g u" ]
}

@test "optional display fields are accepted" {
  member alpha '[{"name":"a","description":"d","homepage":"https://x.io","license":"MIT",
    "category":"development","keywords":["k"],"source":{"source":"github","repo":"hop-top/a"}}]'
  asm
  [ "$status" -eq 0 ]
}

@test "duplicate name across members fails naming both files" {
  member alpha "[$(gsub same)]"
  member beta "[$(gsub same)]"
  asm
  [ "$status" -eq 1 ]
  [[ "$output" == *"duplicate name \"same\""* ]]
  [[ "$output" == *"alpha.json"* && "$output" == *"beta.json"* ]]
}

@test "duplicate name inside one member fails" {
  member alpha "[$(gsub same), $(gsub same)]"
  asm
  [ "$status" -eq 1 ]
  [[ "$output" == *"duplicate name \"same\""* ]]
}

@test "entry with version fails" {
  member alpha '[{"name":"a","version":"1.0.0","source":{"source":"github","repo":"hop-top/a"}}]'
  asm
  [ "$status" -eq 1 ]
  [[ "$output" == *"version"* ]]
}

@test "ref or sha in source or entry fails" {
  for frag in '"source":{"source":"github","repo":"hop-top/a","ref":"main"}' \
              '"source":{"source":"github","repo":"hop-top/a","sha":"0123456789012345678901234567890123456789"}' \
              '"ref":"main","source":{"source":"github","repo":"hop-top/a"}' \
              '"sha":"abc","source":{"source":"github","repo":"hop-top/a"}'; do
    member alpha "[{\"name\":\"a\",$frag}]"
    asm
    [ "$status" -eq 1 ]
    [[ "$output" == *"ref"* || "$output" == *"sha"* ]]
  done
}

@test "relative-path source fails" {
  for src in '"./plugins/a"' '"."' '"plugins/a"'; do
    member alpha "[{\"name\":\"a\",\"source\":$src}]"
    asm
    [ "$status" -eq 1 ]
    [[ "$output" == *"relative"* ]]
  done
}

@test "http and ssh git URLs fail" {
  for u in 'http://github.com/hop-top/a.git' 'git@github.com:hop-top/a.git' \
           'ssh://git@github.com/hop-top/a.git' 'file:///tmp/a' 'hop-top/a'; do
    member alpha "[{\"name\":\"a\",\"source\":{\"source\":\"git-subdir\",\"url\":\"$u\",\"path\":\"s\"}}]"
    asm
    [ "$status" -eq 1 ]
    [[ "$output" == *"https://"* ]]
    member alpha "[{\"name\":\"a\",\"source\":{\"source\":\"url\",\"url\":\"$u\"}}]"
    asm
    [ "$status" -eq 1 ]
  done
}

@test "component keys fail" {
  for k in commands agents skills hooks mcpServers lspServers outputStyles strict; do
    member alpha "[{\"name\":\"a\",\"$k\":[],\"source\":{\"source\":\"github\",\"repo\":\"hop-top/a\"}}]"
    asm
    [ "$status" -eq 1 ]
    [[ "$output" == *"\"$k\""* ]]
  done
}

@test "reserved name prefixes fail" {
  for n in claude-x anthropic-x anthropics-x cc-plugin-x; do
    member alpha "[$(gsub "$n")]"
    asm
    [ "$status" -eq 1 ]
    [[ "$output" == *"reserved"* ]]
  done
}

@test "invalid plugin names fail" {
  for n in 'has space' '-lead' 'a/b' ''; do
    member alpha "[{\"name\":\"$n\",\"source\":{\"source\":\"github\",\"repo\":\"hop-top/a\"}}]"
    asm
    [ "$status" -eq 1 ]
    [[ "$output" == *"name"* ]]
  done
}

@test "malformed entries fail" {
  printf '{not json' >"$ROOT/entries/alpha.json"
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"alpha.json"* ]]
  member alpha '{"name":"a"}'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"array"* ]]
  member alpha '["x"]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"object"* ]]
  member alpha '[{"source":{"source":"github","repo":"hop-top/a"}}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"name"* ]]
  member alpha '[{"name":"a"}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"source"* ]]
  member alpha '[{"name":"a","source":{"source":"npm","package":"x"}}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"github, url or git-subdir"* ]]
  member alpha '[{"name":"a","source":{"source":"github","repo":"nope"}}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"owner/repo"* ]]
  member alpha '[{"name":"a","source":{"source":"git-subdir","url":"https://github.com/h/a.git"}}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"path"* ]]
  member alpha '[{"name":"a","source":{"source":"git-subdir","url":"https://github.com/h/a.git","path":"../x"}}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"path"* ]]
  member alpha '[{"name":"a","source":{"source":"github","repo":"h/a","path":"x"}}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"\"path\""* ]]
  member alpha '[{"name":"a","bogus":1,"source":{"source":"github","repo":"h/a"}}]'
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"\"bogus\""* ]]
}

@test "bad file in entries dir fails; dotfiles ignored" {
  : >"$ROOT/entries/.gitkeep"
  asm; [ "$status" -eq 0 ]
  : >"$ROOT/entries/notes.txt"
  asm; [ "$status" -eq 1 ]; [[ "$output" == *"notes.txt"* ]]
}

@test "failed assemble leaves the committed catalog untouched" {
  member alpha "[$(gsub a-one)]"
  asm
  cp "$ROOT/.claude-plugin/marketplace.json" "$BATS_TEST_TMPDIR/good.json"
  member alpha '[{"name":"a","version":"1","source":{"source":"github","repo":"h/a"}}]'
  asm
  [ "$status" -eq 1 ]
  cmp "$ROOT/.claude-plugin/marketplace.json" "$BATS_TEST_TMPDIR/good.json"
}

@test "--check fails after a hand edit" {
  member alpha "[$(gsub a-one)]"
  asm
  sed -i.bak 's/a-one/a-hand/' "$ROOT/.claude-plugin/marketplace.json"
  asm --check
  [ "$status" -eq 1 ]
  [[ "$output" == *"stale"* && "$output" == *"bin/assemble"* ]]
}

@test "--check fails when entries changed after assemble" {
  member alpha "[$(gsub a-one)]"
  asm
  member alpha "[$(gsub a-one), $(gsub a-two)]"
  asm --check
  [ "$status" -eq 1 ]
}

@test "--check fails when the catalog file is missing" {
  member alpha "[$(gsub a-one)]"
  asm --check
  [ "$status" -eq 1 ]
}

@test "--check does not write" {
  member alpha "[$(gsub a-one)]"
  asm --check
  [ ! -e "$ROOT/.claude-plugin/marketplace.json" ]
}

@test "--check-member passes on equal content regardless of formatting" {
  member alpha "[$(gsub a-one)]"
  python3 -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1])), indent=4))' \
    "$ROOT/entries/alpha.json" >"$BATS_TEST_TMPDIR/published.json"
  asm --check-member alpha "$BATS_TEST_TMPDIR/published.json"
  [ "$status" -eq 0 ]
}

@test "--check-member fails on differing content" {
  member alpha "[$(gsub a-one)]"
  printf '[%s]\n' "$(gsub a-two)" >"$BATS_TEST_TMPDIR/published.json"
  asm --check-member alpha "$BATS_TEST_TMPDIR/published.json"
  [ "$status" -eq 1 ]
  [[ "$output" == *"alpha"* && "$output" == *"differs"* ]]
}

@test "--check-member fails on missing member or file" {
  printf '[]\n' >"$BATS_TEST_TMPDIR/published.json"
  asm --check-member ghost "$BATS_TEST_TMPDIR/published.json"
  [ "$status" -eq 1 ]
  member alpha '[]'
  asm --check-member alpha "$BATS_TEST_TMPDIR/nope.json"
  [ "$status" -eq 1 ]
}

@test "usage errors exit 2" {
  asm --bogus; [ "$status" -eq 2 ]
  asm --check-member alpha; [ "$status" -eq 2 ]
  asm --check --check-member alpha x; [ "$status" -eq 2 ]
}

@test "repository catalog is current" {
  run "$ASM" --check
  [ "$status" -eq 0 ]
}
