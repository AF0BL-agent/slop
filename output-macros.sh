#!/bin/sh
find WTF/Account -type f \( -name macros-cache.txt -o -name macros-per-realm-cache.txt \) | LC_ALL=C sort |
while IFS= read -r filepath; do
  # output filename headers
  dir=${filepath%/*}; [ "$dir" = "$prevdir" ] || { printf '%s\n' "$dir"; prevdir=$dir; }
  # print macros in this file, with trailing newlines
  awk '/^MACRO[[:space:]]/ && !inmacro { inmacro = 1; print $2; next } /^END[[:space:]]*$/ && inmacro { inmacro = 0; print ""; next } inmacro { sub(/\r$/, ""); print }' "$filepath"
done
