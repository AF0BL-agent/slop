#!/bin/sh
find WTF/Account -type f \( -name macros-cache.txt -o -name macros-per-realm-cache.txt \) | LC_ALL=C sort |
while IFS= read -r f; do
  d=${f%/*}; [ "$d" = "$p" ] || { printf '%s\n' "$d"; p=$d; }
  awk '/^MACRO[[:space:]]/ && !m { m = 1; print $2; next } /^END[[:space:]]*$/ && m { m = 0; print ""; next } m { sub(/\r$/, ""); print }' "$f"
done
