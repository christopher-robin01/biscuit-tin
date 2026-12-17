#!/bin/sh
# "Donation" in user-facing copy is an App Store rejection: guideline
# 3.2.2(iv) bars in-app fundraising outside registered nonprofits, while a
# developer tip under 3.1.1 is fine. The only difference is the word.
#
# Comment lines are skipped on purpose — TipJar.swift explains this rule in
# prose, and a check that trips over its own documentation is noise.
#
# Run before a submission, or from CI. Deliberately NOT a git hook.
set -e
swift=$(grep -rnE 'donat(e|ion|ions)' Sources/ 2>/dev/null \
        | grep -vE ':[[:space:]]*(///?|/\*|\*)' || true)
html=$(grep -rinE 'donat(e|ion|ions)' design/project/*.dc.html 2>/dev/null || true)
hits="$swift$html"
if [ -n "$hits" ]; then
  echo 'FAIL: "donation" in user-facing copy — use "tip" (App Store 3.2.2(iv))' >&2
  printf '%s\n' "$swift" "$html" | grep -v '^$' >&2
  exit 1
fi
echo 'ok: no fundraising language in app copy'
