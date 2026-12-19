#!/bin/sh
# Normalise the weasel word lists: drop leading whitespace and empty lines,
# sort (byte order) and remove duplicates.
#
# Trailing whitespace is significant (it marks whole-word entries) and is kept.
# The passive lists are ordered regexes and are left alone.
#
# Exits with status 1 if a file was changed, so pre-commit and CI notice.

set -eu
cd "$(dirname "$0")/.."

status=0
for file in weaselwords/*.txt; do
  tmp=$(mktemp)
  sed -e 's/^[[:space:]]*//' -e '/^$/d' "$file" | LC_ALL=C sort -u > "$tmp"
  if ! cmp -s "$file" "$tmp"; then
    cat "$tmp" > "$file"
    echo "normalized $file"
    status=1
  fi
  rm -f "$tmp"
done
exit "$status"
