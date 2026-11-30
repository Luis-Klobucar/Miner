#!/usr/bin/env bash
# Install the verifier-skeptic oracle hook into the PRIVATE upstream copy:
#   + zk-pow/src/v4/api/skeptic_oracle.rs   (one new file, forwarders only)
#   + one line `pub mod skeptic_oracle;` appended to zk-pow/src/v4/api/mod.rs
# Then runs check_upstream_pristine.sh. Idempotent.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM="${UPSTREAM:-/home/user/work/skeptic/pearl}"
EXPECTED_COMMIT="94aaa613ec8196894869c2eff9216460c240eb87"

if [ ! -d "$UPSTREAM/.git" ] && [ ! -f "$UPSTREAM/.git" ]; then
  echo "creating private worktree $UPSTREAM at $EXPECTED_COMMIT" >&2
  git -C /home/user/upstream/pearl worktree add --detach "$UPSTREAM" "$EXPECTED_COMMIT"
fi
head="$(git -C "$UPSTREAM" rev-parse HEAD)"
[ "$head" = "$EXPECTED_COMMIT" ] || { echo "upstream copy at $head, expected $EXPECTED_COMMIT" >&2; exit 2; }

cp "$HERE/upstream_hook/skeptic_oracle.rs" "$UPSTREAM/zk-pow/src/v4/api/skeptic_oracle.rs"
MOD="$UPSTREAM/zk-pow/src/v4/api/mod.rs"
grep -qx 'pub mod skeptic_oracle;' "$MOD" || echo 'pub mod skeptic_oracle;' >> "$MOD"
exec "$HERE/check_upstream_pristine.sh"
