#!/usr/bin/env bash
# Generated from addon-tools/templates/check-patterns.sh. Edit it there, then run sync.py.
#
# Fails when a tolerated pattern spreads. Lower a limit whenever you remove a
# use, so the count can only go down.
failed=0
limit() { # limit <max> <regex> <how to fix it>
  local hits count
  hits=$(git grep -nE "$2" -- '*.lua' ':!tests' ':!:(icase)*libs/*')
  count=$(printf '%s' "$hits" | grep -c '')
  if [ "$count" -gt "$1" ]; then
    printf '%s\nFAIL: %s found, limit %s. %s\n' "$hits" "$count" "$1" "$3"
    failed=1
  fi
}

limit 0 'C_Timer\.After\(0(\.0+)?,' \
  'Prefer the event that says the data is ready over waiting a frame.'

exit $failed
