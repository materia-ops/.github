# .github — org profile & shared config for materia-ops

Small but high-blast-radius repo: files here are consumed org-wide.
This repo is PUBLIC — nothing sensitive, ever.

## Contents
- `renovate/default.json` — org-wide Renovate policy. Each repo's
  config extends it LAST
  (`github>materia-ops/.github//renovate/default`) so it overrides
  upstream presets. A ruleset stops Renovate's bot from pushing directly
  to the default branch of every Renovate-managed repo (the org
  ruleset, or a repository ruleset on a few internal repos), so
  automerge must stay PR-based (`automergeType: "pr"` +
  `platformAutomerge`) — don't reintroduce branch automerge. The preset
  sets how automerge happens, not whether: each repo's own rules decide
  that. The one exception is a rule in the file: it automerges a
  caller's pin of the shared secret scan once the bump PR's checks are
  green, unless the caller's own rules turn that off, as several do.
  That rule rests on every commit on `main` here being one the
  maintainer merged, so nothing automerges in this repo. A caller whose
  Renovate config leaves out the `github-actions` manager gets no bump
  at all, so a scan change does not reach it by itself.
- `renovate/README.md` — why the preset is strict JSON named
  `default.json` (a `.json5` name is never resolved by Renovate) and
  where the policy rationale lives.
- `.renovaterc.json5` — this repo's own Renovate config (it runs on
  home-ops' Renovate workflow): the action pins and the 1Password CLI
  version in the workflows here, as one grouped PR a week. Nothing
  automerges, and a major waits for a tick on the Dependency Dashboard.
- `labels.yaml` — org label set (see its header for the sync contract).
  Deleting an entry deletes that label wherever the sync applies it. The
  sync refuses to run, and touches no repo, when the file yields fewer
  than 10 label names or a null or empty name.
- `.github/workflows/label-sync.yaml` — fans `labels.yaml` out to every
  repo in the org (nightly, and on every `labels.yaml` change). The
  nightly run is not a standing guarantee: GitHub disables scheduled
  workflows in a public repo after 60 days without repository
  activity (commits count, workflow runs do not), so check the workflow
  is still enabled when this repo has been quiet.
- `.github/workflows/label-sync-watchdog.yaml` — report-only check for
  that lapse: reads the Label Sync's state and last successful nightly
  run (a manual one does not count, since it may be a dry run) and
  opens one issue, in the repo that runs it, when the sync is disabled
  or stale. It is a reusable workflow with no schedule of its own — a
  schedule here would lapse with the one it watches — so it only
  guards the sync while an active repo calls it on a schedule. It
  changes nothing; re-enabling the sync stays a manual step. A sync
  that fails for one repo still tries the others and then ends red; one
  that gets no repo list ends red at once. The watchdog reports either
  once the last green nightly run is older than the caller's
  `max_age_days`.
  The run's error names the repos, and its log groups the output by
  repo.
- `.github/workflows/secret-scan.yaml` — reusable, report-only secret
  scan: gitleaks over the calling repo's tree and every commit
  reachable from the scanned ref (`main` or the PR; a pushed branch
  with no PR is not scanned), with gitleaks' default rules plus the
  fleet rules. A finding fails the run
  and names file, line and rule, never the value; nothing is changed.
  The rules are written in the workflow file, so a caller pinned to a
  commit runs exactly that commit's rules, and the caller's own
  `.gitleaks.toml` is not read. To adopt it, copy
  `secret-scan-self.yaml` (this repo's own caller) into the new repo as
  `.github/workflows/secret-scan.yaml`: the Renovate rules written for
  this pin match that file name. Its header comment and the comment
  above `uses:` are about this repo. Replace the `uses:` line with
  `uses: materia-ops/.github/.github/workflows/secret-scan.yaml@<commit SHA> # main`
  (the bare branch name is what lets Renovate move the pin, where that
  repo's config runs the `github-actions` manager); the calling job
  must grant `contents: read`. The optional `runner` input names the
  runner that scans: only a private repo may pass a self-hosted one,
  because a public repo's pull requests run code from strangers. The
  private repos pass `${{ vars.PRIVATE_RUNNER || 'ubuntu-latest' }}`
  (home-ops `docs/cicd.md` describes that runner). A repo
  records an exception in its
  own `.github/secret-scan-exceptions.toml`: nothing but `[[allowlists]]`
  tables, each with exactly `description` (the reason), `targetRules`,
  `regexTarget = "match"` and `regexes` anchored from `^` to `$`. A
  match is excused only when one regex covers the whole of it, and
  crafted regex syntax cannot widen that: gitleaks must accept each
  regex as written. How broad a regex is stays a review question. Keep
  each regex string on one line: a regex reads like the value it
  excuses, so a line of that file holding only regex strings is not a
  finding, while every other line of it is scanned. A file with
  anything but such tables fails the run, as does a root
  `.gitleaksignore`; inline allow comments are ignored.
- `.github/workflows/addon-publish.yaml` — reusable: signs a finished
  addon zip and publishes it to players. It writes `manifest.json` and
  `SHA256SUMS`, signs, verifies with the public key committed in the
  calling repo, then publishes the release there and in that repo's
  public mirror, always `<calling repo>-releases`. Versioning, build, TOC
  stamps and failure issues stay with the caller. Callers pin it by
  commit SHA, so a change here reaches players only through a PR in the
  addon's repo. Renovate proposes bumps to the action pins and the
  1Password CLI version inside it; none of them automerges. A caller's
  bump of its own pin does not open by itself either: each addon repo
  holds it until it is ticked on that repo's Dependency Dashboard, and
  that repo's `docs/CI-CD-WORKFLOW.md` describes the dry run that goes
  with it. The caller:
  - uploads the zip as an artifact of the same run and passes the inputs
    documented in the file, with the signing key's `op://` reference as
    `signing-key-ref`: never write that reference in this public repo;
  - grants `contents: write` and passes both secrets by name. They come
    from the caller's own `ci-main` environment, so a run is possible
    only from a branch that environment admits;
  - can set `dry-run: true`, which does everything except the final
    publish step.
- `tests/addon-publish.sh` — runs the `run:` blocks of that workflow, as
  written, on a fake zip with a throwaway key: a wrong key, a changed
  file and a bad tag must each fail. `addon-publish-test.yaml` runs it on
  every PR. A step that the test covers keeps its `id` and takes its
  values through `env`, never through an expression inside `run`.
- `palette/` — the org's colours, dark and light, and its fonts:
  `palette.json` and `fonts.json` are the source, `build.py` checks the
  contrast of the colours and makes `palette.css` from both. Nothing reads
  them by itself; each place copies the values in its own PR. Its
  `README.md` has the rules for using them.
- `.github/workflows/palette-check.yaml` — runs that check on a PR that
  touches `palette/`.
- `profile/README.md` — the public org profile page.
- `README.md` — the repo's own landing blurb.
- `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`,
  `.github/ISSUE_TEMPLATE/`, `.github/PULL_REQUEST_TEMPLATE.md` —
  org-default community health files; every org repo without its own
  copy inherits these.

## Rules
- Treat every edit as a fleet-wide change: small PRs, Conventional
  Commits (`type(scope):`), merged by the maintainer — a session merges
  only when the maintainer explicitly asks it to land that PR.
- The merge button is squash-only and the squash commit takes the PR
  title, so the PR title must itself be a Conventional Commit.
- Renovate-config edits: keep `default.json` strict JSON (no comments,
  never rename it to `.json5` — see `renovate/README.md`) and re-read
  that README plus the description fields in the file first — the
  constraints they document (org ruleset, no direct pushes, Aqua's IP
  allow list) are why the settings look the way they do.

## Work docs

Code-describing docs (architecture, CI, troubleshooting) live in this
repo. Work-describing docs — decisions, plans, handovers, reviews,
prompts, anything cross-repo — live in the private
`materia-ops/materia-vault` Obsidian vault; its root `AGENTS.md` holds
the note contract.
