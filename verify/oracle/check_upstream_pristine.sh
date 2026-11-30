#!/usr/bin/env bash
# Proves the private upstream copy used by the oracle is master@94aaa613 with
# EXACTLY two additions and nothing else:
#   1. new file zk-pow/src/v4/api/skeptic_oracle.rs, byte-identical to
#      verify/oracle/upstream_hook/skeptic_oracle.rs (forwarders only);
#   2. one added line `pub mod skeptic_oracle;` in zk-pow/src/v4/api/mod.rs.
# Exit 0 = pristine (+hook), nonzero = tampered. Prints the evidence.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM="${UPSTREAM:-/home/user/work/skeptic/pearl}"
EXPECTED_COMMIT="94aaa613ec8196894869c2eff9216460c240eb87"
fail() { echo "PRISTINE CHECK FAILED: $*" >&2; exit 1; }

head="$(git -C "$UPSTREAM" rev-parse HEAD)"
echo "upstream HEAD: $head"
[ "$head" = "$EXPECTED_COMMIT" ] || fail "HEAD is $head, expected $EXPECTED_COMMIT"

# Tracked-file changes vs the commit (index + worktree).
numstat="$(git -C "$UPSTREAM" diff --numstat "$EXPECTED_COMMIT" --)"
echo "git diff --numstat $EXPECTED_COMMIT:"; echo "${numstat:-<none>}"
[ "$numstat" = "$(printf '1\t0\tzk-pow/src/v4/api/mod.rs')" ] || fail "tracked diff is not exactly +1 line in zk-pow/src/v4/api/mod.rs"
added="$(git -C "$UPSTREAM" diff -U0 "$EXPECTED_COMMIT" -- zk-pow/src/v4/api/mod.rs | grep '^+[^+]' || true)"
echo "added line: $added"
[ "$added" = "+pub mod skeptic_oracle;" ] || fail "added line is not 'pub mod skeptic_oracle;'"

# Untracked files (ignored files such as build output are listed too, so nothing hides).
untracked="$(git -C "$UPSTREAM" status --porcelain --untracked-files=all --ignored | grep -v '^ M zk-pow/src/v4/api/mod.rs$' || true)"
echo "untracked/ignored entries:"; echo "${untracked:-<none>}"
[ "$untracked" = "?? zk-pow/src/v4/api/skeptic_oracle.rs" ] || fail "unexpected untracked/ignored files"
cmp -s "$UPSTREAM/zk-pow/src/v4/api/skeptic_oracle.rs" "$HERE/upstream_hook/skeptic_oracle.rs" \
  || fail "skeptic_oracle.rs differs from verify/oracle/upstream_hook/skeptic_oracle.rs"
# The hook must not contain arithmetic: only forwarders. Show its non-comment code for the record.
echo "hook sha256: $(sha256sum "$HERE/upstream_hook/skeptic_oracle.rs" | cut -d' ' -f1)"
echo "PRISTINE: master@$EXPECTED_COMMIT + skeptic_oracle.rs + 1 'pub mod' line, nothing else."
