REPO="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
ASM="$REPO/bin/assemble"

# Scratch marketplace root: catalog header, empty entries dir.
mkroot() {
  ROOT="$BATS_TEST_TMPDIR/root"
  mkdir -p "$ROOT/entries" "$ROOT/.claude-plugin"
  cp "$REPO/catalog.json" "$ROOT/catalog.json"
}

# gsub NAME: git-subdir entry object.
gsub() {
  printf '{"name":"%s","source":{"source":"git-subdir","url":"https://github.com/hop-top/%s.git","path":"skills/%s"}}' "$1" "$1" "$1"
}

# member NAME JSON: write entries/NAME.json.
member() { printf '%s\n' "$2" >"$ROOT/entries/$1.json"; }

# names: plugin names of the assembled catalog, space separated.
names() {
  python3 -c 'import json,sys; print(" ".join(p["name"] for p in json.load(open(sys.argv[1]))["plugins"]))' \
    "$ROOT/.claude-plugin/marketplace.json"
}

have_claude() { command -v claude >/dev/null 2>&1; }
