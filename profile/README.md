# materia-ops

Materia Ops builds and runs **Materia**: a GitOps-managed Kubernetes cluster and
the World of Warcraft 3.3.5a services and tooling that run on it. Every public
repository here is either the source of something we operate or the release
mirror an updater pulls from.

| Repository | What it is |
|---|---|
| [home-ops](https://github.com/materia-ops/home-ops) | Source: the GitOps repository the cluster reconciles from |
| [wow-realmchat](https://github.com/materia-ops/wow-realmchat) | Source and signed releases of RealmChat (RealmChat key) |
| [allthethings-wotlk-releases](https://github.com/materia-ops/allthethings-wotlk-releases), [droprate-wotlk-releases](https://github.com/materia-ops/droprate-wotlk-releases), [tradeskillmaster-wotlk-releases](https://github.com/materia-ops/tradeskillmaster-wotlk-releases) | Release mirrors for the WoW addons (WoW addon realm key) |
| [materia-core-releases](https://github.com/materia-ops/materia-core-releases) | Release feed for Materia Core; its source is private (Materia Core key) |
| [.github](https://github.com/materia-ops/.github) | This profile and the org-wide defaults |

The key named in brackets is the one that verifies that repository's releases —
see the fingerprints below.

## What you can verify about the code here

We would rather you check than trust us. Each statement below is enforced by an
org policy or a mechanism you can inspect — not a convention we ask people to
remember.

**Workflow actions are pinned to immutable references.** Every `uses:` in every
workflow resolves to a full-length commit SHA — or, for container actions, an
image digest — never a moving tag like `@v4`. GitHub's org-wide SHA-pinning
policy enforces this, so it cannot quietly drift.

**Default branches only move through pull requests.** Force-pushes and branch
deletions are blocked across the organization, and no public repository's
default branch takes a direct push — our own automation opens a pull request
like everyone else. This is an organization ruleset with no bypass, so it holds
even for an owner's token.

**Secrets never touch git — or GitHub.** Application and infrastructure secrets
live in 1Password and reach the cluster through External Secrets. GitHub Actions
hold only a small set of narrowly-scoped 1Password *fetch tokens* — no signing
keys, SSH keys, or app credentials sit in repository or organization settings;
workflows read what they need from 1Password at run time. The tokens are kept
as deployment-environment secrets rather than plain repository secrets, each
environment gated by a default-branch (or release-tag) restriction or a required
reviewer, so a pull-request branch cannot read them unattended. Each token
reaches only the vault its job needs, so a compromised workflow can't get at
cluster credentials or another app's release-signing key.

**End-user releases are signed.** Every release publishes a checksum manifest
over its assets (`SHA256SUMS`; `SHA256SUMS.txt` on Materia Core releases) and a
matching `.sig` — an RSA-SHA256 signature over that file. The
verifying public key is committed in each release mirror (`release-key.pub`;
`materia-release-key.pub` on Materia Core releases), next to the source, and
pinned inside the shipped updater, which checks the signature before
installing anything, so a compromised mirror cannot hand a client a tampered
build. You can check any release yourself:

```sh
sha256sum --ignore-missing -c SHA256SUMS
openssl dgst -sha256 -verify release-key.pub -signature SHA256SUMS.sig SHA256SUMS
```

Materia Core releases use different file names:

```sh
sha256sum --ignore-missing -c SHA256SUMS.txt
openssl dgst -sha256 -verify materia-release-key.pub -signature SHA256SUMS.txt.sig SHA256SUMS.txt
```

Key fingerprints (SHA-256 of the committed PEM), so the key you fetch from a
mirror can be checked against this page: WoW addon realm key
`486c1a237944ea9c7341eff0956dca5898b5502f48a8bc96126fc889af9b6b49`,
Materia Core key
`e7246c9cf5c343687cb43bc8e3340d196ead3e36f35045dc21bc9a03d4979c96`,
RealmChat key (committed as `src/RealmChat/release-key.pub` in the public
wow-realmchat repo)
`80f63cf419809fe9acdefe4b4e3d1b1da20cdb400b2bc823c74a3bcd2b571fe1`.

**Dependencies are updated by a bot, deliberately.** Repositories that build or
deploy something, the WoW addons included, use Renovate. (Release mirrors carry
no dependencies.)

## Provenance and reporting

`materia.wtf` is a verified domain for this organization, and releases, images,
and updater feeds are published only from repositories here. Anything sourced
from another domain or organization, however it is named, is not ours.

Please report security issues privately through GitHub's private vulnerability
reporting on the affected repository, rather than opening a public issue.
