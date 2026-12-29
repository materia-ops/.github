# Org-wide Renovate policy for materia-ops

`default.json` is the shared preset every Renovate-managed repo extends
**last**, so it overrides upstream presets. (Not every repo here runs
Renovate: a few have no dependency bot at all.)

```json5
extends: [
  // the repo's own upstream presets first: "config:recommended", or a
  // version-pinned preset such as "github>home-operations/renovate-presets#<tag>"
  "config:recommended",
  "github>materia-ops/.github//renovate/default",
]
```

The upstream entries and their pins belong to each consuming repo — read that
repo's Renovate config for the current ones rather than copying a version
from here.

Why it exists: a ruleset stops Renovate's bot from pushing directly to the
default branch of every Renovate-managed repo (the org ruleset with no bypass,
or on a few internal repos a repository ruleset that only a few people can
bypass), so upstream `:automergeBranch` presets would be rejected at push.
This preset forces every automerge through
a PR that Renovate then auto-merges (the ruleset requires 0 approvals, so it
stays hands-off). It only sets *how* an automerge happens; whether a given
update automerges at all is decided by each repo's own `automerge` rules.
The one exception is the pin of the shared secret scan in a caller's
`.github/workflows/secret-scan.yaml`: the preset automerges it once the bump
PR's checks are green, unless the caller's own rules override that (several
set `automerge: false` and merge it by hand), for the reasons in that rule's
description.

Why it is strict JSON named `default.json`, not json5: renovate resolves an
extensionless `github>owner/repo//path/default` preset by fetching
`default.json` (falling back to `renovate.json`) — a `default.json5` file is
never tried and every consumer aborts with "Cannot find preset's package"
(this outage happened 2026-07-18). Comments live here instead.
