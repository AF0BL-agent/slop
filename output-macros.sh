#!/bin/sh
find WTF/Account -type f \( -name macros-cache.txt -o -name macros-per-realm-cache.txt \) | LC_ALL=C sort |
while IFS= read -r filepath; do
  # output filename headers
  dir=${filepath%/*}; [ "$dir" = "$prevdir" ] || { printf '%s\n' "$dir"; prevdir=$dir; }
  # print macros in this file, with trailing newlines
  awk '/^END[[:space:]]*$/ && inmacro { inmacro = 0; print ""; next } !inmacro && (/^VER[[:space:]]/ || /^MACRO[[:space:]]/) { if (match($0, /"[^"]*"/)) print substr($0, RSTART + 1, RLENGTH - 2); else print $2; inmacro = 1; next } inmacro { sub(/\r$/, ""); print }' "$filepath"
done
