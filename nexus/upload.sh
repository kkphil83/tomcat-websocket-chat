#!/usr/bin/env bash
# Upload a Maven repository directory (groupId/artifactId/version/...) to a Nexus maven2 hosted repo via HTTP PUT.
#
# Usage:
#   ./upload.sh <SOURCE_DIR> <TARGET_REPO_URL> [USER]
#   e.g. ./upload.sh /d/workspace/nexus-maven-backup/maven-central https://nexus.example.com/repository/maven-imported admin
#
# Password: taken from NEXUS_PASSWORD env var, otherwise prompted (hidden input).
# Options (env vars):
#   INSECURE=1   skip TLS certificate verification (curl -k)
#   DRY_RUN=1    only print what would be uploaded
#
# .sha1/.md5/.sha256/.sha512 files are skipped - Nexus generates checksums on upload.

set -uo pipefail

SRC="${1:-}"
TARGET="${2:-}"
NEXUS_USER="${3:-admin}"

if [[ -z "$SRC" || -z "$TARGET" ]]; then
  echo "Usage: $0 <SOURCE_DIR> <TARGET_REPO_URL> [USER]" >&2
  exit 1
fi
if [[ ! -d "$SRC" ]]; then
  echo "Source directory not found: $SRC" >&2
  exit 1
fi
TARGET="${TARGET%/}"

if [[ -z "${NEXUS_PASSWORD:-}" && "${DRY_RUN:-0}" != "1" ]]; then
  read -r -s -p "Password for ${NEXUS_USER}: " NEXUS_PASSWORD
  echo
fi

CURL_OPTS=(-s -o /dev/null -w "%{http_code}" --retry 3 --retry-delay 2)
[[ "${INSECURE:-0}" == "1" ]] && CURL_OPTS+=(-k)

total=0; ok=0; failed=0
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FAIL_LOG="$SCRIPT_DIR/upload-failed.log"
: > "$FAIL_LOG"

cd "$SRC" || exit 1

while IFS= read -r -d '' f; do
  rel="${f#./}"
  total=$((total + 1))

  if [[ "${DRY_RUN:-0}" == "1" ]]; then
    echo "[dry-run] PUT $TARGET/$rel"
    continue
  fi

  code=$(curl "${CURL_OPTS[@]}" -u "${NEXUS_USER}:${NEXUS_PASSWORD}" --upload-file "$f" "$TARGET/$rel")
  if [[ "$code" == "200" || "$code" == "201" || "$code" == "204" ]]; then
    ok=$((ok + 1))
    printf '[%4d] OK   %s\n' "$total" "$rel"
  else
    failed=$((failed + 1))
    printf '[%4d] FAIL %s (HTTP %s)\n' "$total" "$rel" "$code"
    echo "$code $rel" >> "$FAIL_LOG"
  fi
done < <(find . -type f ! -name 'upload-failed.log' ! -name '*.sha1' ! -name '*.md5' ! -name '*.sha256' ! -name '*.sha512' -print0 | sort -z)

echo "----------------------------------------"
echo "Total: $total   Uploaded: $ok   Failed: $failed"
if [[ $failed -gt 0 ]]; then
  echo "Failed files listed in: $FAIL_LOG"
  echo "Hints: 401=bad credentials, 403=no permission, 400=version policy/redeploy disabled, 405=not a hosted repo"
  exit 2
fi
rm -f "$FAIL_LOG"
