# skillset

Claude Code plugin marketplace shared by every hop-top tool. One catalog, `hop-top`; each
project contributes its own plugins, no project repository is a marketplace.

## Use

```sh
claude plugin marketplace add hop-top/skillset
claude plugin install <plugin>@hop-top
claude plugin update <plugin>@hop-top
```

Inside a session: `/plugin marketplace update hop-top` refreshes the catalog. Browse with
`/plugin`.

## Join

A project joins with one file here; a release changes nothing here.

1. In the project repository: a plugin directory with `.claude-plugin/plugin.json`. The
   manifest `name` equals the entry `name`; the manifest owns `version`.
2. Here: `entries/<project>.json`, an array of plugin entries. Generate it from the project;
   do not type it twice.
3. Run `bin/assemble`; commit `entries/` and `.claude-plugin/marketplace.json`.

Entry shape:

```json
{
  "name": "<plugin>",
  "description": "Use when ...",
  "source": {
    "source": "git-subdir",
    "url": "https://github.com/<org>/<repo>.git",
    "path": "<dir>"
  }
}
```

Optional: `homepage`, `repository`, `license`, `keywords`, `category`, `tags`, `author`,
`displayName`.

Rules, enforced by `bin/assemble`:

- `name` unique across members; not starting `claude-`, `anthropic-`, `anthropics-`,
  `cc-plugin-` (reserved by Claude Code).
- `source` an object: `github` (`repo`), `url` (`url`), `git-subdir` (`url`, `path`).
  No relative paths: members live in other repositories.
- Git URLs `https://`; a public clone needs no credentials.
- No `version`, `ref`, `sha`: the plugin manifest is the version authority.
- No component keys (`skills`, `hooks`, `commands`, ...): components live in the plugin.

## Maintain

```sh
bin/assemble                           # write .claude-plugin/marketplace.json
bin/assemble --check                   # fail when the committed catalog is stale
bin/assemble --check-member <m> <file> # fail when entries/<m>.json differs from a
                                       # member's published entries file
bin/validate                           # claude plugin validate --strict (catalog non-empty)
bin/smoke-install <plugin>...          # install into a scratch config; one skill each
bats tests
```

Never edit `.claude-plugin/marketplace.json` by hand. `bin/smoke-install` clones the
members' repositories over the network; it never touches your own Claude Code
configuration. It exits 2 when `claude` is not on `PATH`. `SKILLSET_ROOT` points it at
another catalog checkout.

## License

MIT.
