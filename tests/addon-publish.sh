#!/usr/bin/env bash
# Tests .github/workflows/addon-publish.yaml: takes its `run:` blocks out of the
# file as written and runs them on a fake zip, with a signing key made here and
# a stand-in for gh. No network, no secrets, nothing published.
# Usage: tests/addon-publish.sh (needs yq, jq, openssl, unzip, python3)
# shellcheck disable=SC2016
set -euo pipefail

workflow=$(cd "$(dirname "$0")/.." && pwd)/.github/workflows/addon-publish.yaml
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
failures=0

pass() { echo "ok    $1"; }
flunk() {
  echo "FAIL  $1"
  sed 's/^/      | /' "$root/output"
  failures=$((failures + 1))
}

# --- The shipped steps, a throwaway key pair, a second key, a fake gh ---

mkdir "$root/steps" "$root/bin" "$root/src"
for id in check manifest sign verify plan publish; do
  id=$id yq -e '.jobs.publish.steps[] | select(.id == strenv(id)) | .run' "$workflow" > "$root/steps/$id"
  if grep -qF '${{' "$root/steps/$id"; then
    echo "step $id holds an expression, so this test would not run what ships" >&2
    exit 1
  fi
done

for key in release other; do
  openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$root/$key.pem"
  openssl pkey -in "$root/$key.pem" -pubout -out "$root/$key.pub"
done

cat > "$root/bin/gh" <<'GH'
#!/usr/bin/env bash
if [ "$1" = api ]; then
  case "$4" in
    repos/materia-ops/fake-wotlk/*) status=$CALLER_STATUS ;;
    repos/materia-ops/fake-wotlk-releases/*) status=$MIRROR_STATUS ;;
  esac
  echo "HTTP/2.0 $status Whatever"
  [ "$status" = 200 ]
else
  echo "$GH_TOKEN: $*" >> "$RUNNER_TEMP/gh.log"
fi
GH
chmod +x "$root/bin/gh"

mkdir -p "$root/src/Fake" "$root/src/Fake_Options" "$root/src/Stray"
touch "$root/src/Fake/Fake.toc" "$root/src/Fake_Options/Fake_Options.toc" "$root/src/Stray/notes.txt"

# --- Helpers ---

# A fresh workspace, laid out as the checkout and download steps leave it.
workspace() {
  work=$(mktemp -d "$root/work.XXXX")
  mkdir -p "$work/temp" "$work/caller/tools" "$work/dist"
  cp "$root/release.pub" "$work/caller/tools/release-key.pub"
  signing_key=$root/release.pem
  tag=v1.2.3 zip=Fake-335-v1.2.3.zip folders=true
  key_ref=op://vault/item/field has_signing=true has_app=true
  caller_status=200 mirror_status=404
  (cd "$root/src" && python3 -m zipfile -c "$work/dist/$zip" Fake Fake_Options)
}

# Runs the named steps in order, as the runner would, and stops at a failure.
steps() {
  local id
  : > "$root/output"
  for id in "$@"; do
    last=$id
    (cd "$work" && env -i PATH="$root/bin:$PATH" \
      TAG="$tag" ZIP="$zip" PUBLIC_KEY=tools/release-key.pub \
      SIGNING_KEY_REF="$key_ref" HAS_SIGNING_TOKEN="$has_signing" HAS_APP_TOKEN="$has_app" \
      INCLUDE_FOLDERS="$folders" SIGNING_KEY="$(cat "$signing_key")" \
      GITHUB_REPOSITORY=materia-ops/fake-wotlk MIRROR_REPO=materia-ops/fake-wotlk-releases \
      CALLER_TOKEN=caller MIRROR_TOKEN=mirror DRY_RUN=false TITLE=Title NOTES=Notes \
      CALLER_STATUS="$caller_status" MIRROR_STATUS="$mirror_status" \
      CALLER_ACTION="$(sed -n 's/^caller=//p' "$work/temp/output" 2> /dev/null)" \
      MIRROR_ACTION="$(sed -n 's/^mirror=//p' "$work/temp/output" 2> /dev/null)" \
      RUNNER_TEMP="$work/temp" GITHUB_OUTPUT="$work/temp/output" GITHUB_STEP_SUMMARY="$work/temp/summary" \
      bash --noprofile --norc -eo pipefail "$root/steps/$id") >> "$root/output" 2>&1 || return 1
  done
}

passes() { # <what> <step>...
  local what=$1
  shift
  if steps "$@"; then pass "$what"; else flunk "$what (step $last failed)"; fi
}

# The reason is checked too: a step that fails for another reason proves nothing.
fails() { # <what> <expected step> <expected text> <step>...
  local what=$1 step=$2 text=$3
  shift 3
  if steps "$@"; then
    flunk "$what: was accepted"
  elif [ "$last" != "$step" ] || ! grep -qF -- "$text" "$root/output"; then
    flunk "$what: step $last failed, wanted $step with '$text'"
  else
    pass "$what"
  fi
}

same() { # <what> <expected> <actual>
  if [ "$2" = "$3" ]; then
    pass "$1"
  else
    printf 'wanted:\n%s\ngot:\n%s\n' "$2" "$3" > "$root/output"
    flunk "$1"
  fi
}

# --- A good release ---

workspace
passes "a good zip is signed and verified" check manifest sign verify
same "the manifest lists tag, zip and folders" \
  '{"tag":"v1.2.3","zip":"Fake-335-v1.2.3.zip","folders":["Fake","Fake_Options"]}' "$(jq -c . "$work/dist/manifest.json")"
same "the checksums cover the zip and the manifest" \
  $'Fake-335-v1.2.3.zip\nmanifest.json' "$(awk '{print $2}' "$work/dist/SHA256SUMS")"
same "the signing key is gone from the disk" "" "$(find "$work" -name '*.pem')"

workspace
folders=false
(cd "$root/src" && python3 -m zipfile -c "$work/dist/$zip" Fake Stray)
passes "include-folders: false accepts any zip layout" check manifest sign verify
same "include-folders: false leaves folders out" \
  '{"tag":"v1.2.3","zip":"Fake-335-v1.2.3.zip"}' "$(jq -c . "$work/dist/manifest.json")"

# --- A wrong key ---

workspace
signing_key=$root/other.pem
fails "a wrong signing key" verify "Verification failure" check manifest sign verify

workspace
cp "$root/other.pub" "$work/caller/tools/release-key.pub"
fails "a wrong committed public key" verify "Verification failure" check manifest sign verify

workspace
signing_key=/dev/null
fails "an empty signing key" sign "private key" check manifest sign verify

# --- Files changed after signing ---

for file in Fake-335-v1.2.3.zip manifest.json; do
  workspace
  steps check manifest sign
  echo changed >> "$work/dist/$file"
  fails "$file changed after signing" verify "$file: FAILED" verify
done

workspace
steps check manifest sign
echo changed >> "$work/dist/Fake-335-v1.2.3.zip"
(cd "$work/dist" && sha256sum Fake-335-v1.2.3.zip manifest.json > SHA256SUMS)
fails "a changed zip with matching new checksums" verify "Verification failure" verify

# --- Bad inputs ---

for bad in "" 1.2.3 V1.2.3 v1.2 v1.2.3.4 v1.2.3-rc1 fake-v1.2.3 $'v1.2.3\nv1.2.3' 'v1.2.3;id'; do
  workspace
  tag=$bad zip=Fake-335-$bad.zip
  fails "the tag '${bad//$'\n'/\\n}'" check "not exactly vX.Y.Z" check
done

for bad in Fake-335-v1.2.4.zip Fake-335-v1.2.3.rar ../Fake-335-v1.2.3.zip -v1.2.3.zip '*-v1.2.3.zip'; do
  workspace
  zip=$bad
  fails "the zip name '$bad'" check "the zip is not named" check
done

workspace
key_ref=not-a-reference
fails "a signing-key-ref that is no reference" check "not an op:// reference" check
if grep -q not-a-reference "$root/output"; then flunk "the refused signing-key-ref was printed"; fi

workspace
has_signing=false
fails "a missing signing token" check "OP_ADDON_RELEASE_TOKEN is empty" check
workspace
has_app=false
fails "a missing App token" check "OP_CI_SERVICE_ACCOUNT_TOKEN is empty" check

# --- Bad artifacts ---

workspace
touch "$work/dist/extra.txt"
fails "an artifact with a second file" manifest "does not hold exactly" check manifest

workspace
echo "not a zip" > "$work/dist/$zip"
fails "a file that is no zip" manifest "not a readable zip" check manifest

workspace
(cd "$root/src" && python3 -m zipfile -c "$work/dist/$zip" Fake Stray)
fails "a folder without its .toc" manifest "'Stray' is not an addon folder" check manifest

# --- Publishing ---

files="Fake-335-v1.2.3.zip SHA256SUMS SHA256SUMS.sig manifest.json"

workspace
passes "an existing release here, none in the mirror" check manifest sign verify plan publish
same "files replaced here first, then the mirror release created" \
"caller: release upload v1.2.3 $files --repo materia-ops/fake-wotlk --clobber
mirror: release create v1.2.3 $files --repo materia-ops/fake-wotlk-releases --title Title --notes Notes" \
  "$(cat "$work/temp/gh.log")"

workspace
caller_status=404 mirror_status=200
passes "no release here, one in the mirror" check manifest sign verify plan publish
same "the release created here first, then the mirror's files replaced" \
"caller: release create v1.2.3 $files --repo materia-ops/fake-wotlk --title Title --notes Notes
mirror: release upload v1.2.3 $files --repo materia-ops/fake-wotlk-releases --clobber" \
  "$(cat "$work/temp/gh.log")"

workspace
mirror_status=502
fails "GitHub failing during the lookup" plan "HTTP status: 502" check manifest sign verify plan publish
same "nothing written after a failed lookup" "" "$(cat "$work/temp/gh.log" 2> /dev/null || true)"

# --- What only the workflow file can show ---

same "a dry run skips the publish step, and no other step is conditional" \
  'publish: ${{ !inputs.dry-run }}' \
  "$(yq '.jobs.publish.steps[] | select(has("if") or has("continue-on-error")) | .id + ": " + .if' "$workflow")"
same "publish is the last step and verify comes before it" \
  "verify plan publish" \
  "$(yq '.jobs.publish.steps[] | select(.id == "verify" or .id == "plan" or .id == "publish") | .id' "$workflow" | tail -n 3 | paste -sd' ')"
same "the last step is publish" publish "$(yq '.jobs.publish.steps[-1].id' "$workflow")"
same "only the publish step writes to a release" publish \
  "$(yq '.jobs.publish.steps[] | select((.run // "") | test("gh release")) | .id' "$workflow")"

if [ "$failures" -ne 0 ]; then
  echo "$failures failed"
  exit 1
fi
echo "all passed"
