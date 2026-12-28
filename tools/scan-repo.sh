#!/usr/bin/env bash
# Usage: scripts/scan-branch.sh <repo-path> [branch]
#   branch defaults to whatever's currently checked out.
set -uo pipefail
# Deliberately no -e: each tool below exits nonzero when it FINDS something,
# not only when it crashes — -e would stop the script after the first hit,
# before the rest even run.

REPO="${1:?Usage: scan-branch.sh <repo-path> [branch]}"
BRANCH="${2:-$(git -C "$REPO" branch --show-current)}"
OUT_DIR="$(mktemp -d -t misty-scan-XXXXXX)"
STATUS=0

echo "=== $REPO @ '$BRANCH' -> $OUT_DIR ==="
git -C "$REPO" checkout "$BRANCH" >/dev/null

echo
echo "----------------------------------------"
echo "------ osv-scanner (known CVEs) -------"
echo "----------------------------------------"
osv-scanner scan source --recursive --format table "$REPO" 2>&1 | tee "$OUT_DIR/osv.txt"
[ $? -ne 0 ] && STATUS=1

echo
echo "----------------------------------------"
echo "--------- gitleaks (secrets) ----------"
echo "----------------------------------------"
gitleaks detect --source "$REPO" --report-format json --report-path "$OUT_DIR/gitleaks.json" -v
[ $? -ne 0 ] && STATUS=1

echo
echo "----------------------------------------"
echo "------ semgrep (code-level SAST) ------"
echo "----------------------------------------"
docker run --rm -v "$REPO:/src" semgrep/semgrep semgrep scan --config=p/ci 2>&1 | tee "$OUT_DIR/semgrep.txt"
[ $? -ne 0 ] && STATUS=1

echo
echo "=== Reports: $OUT_DIR ==="
[ "$STATUS" -ne 0 ] && echo "⚠ something flagged — review before running or merging." || echo "✓ clean."
exit "$STATUS"
