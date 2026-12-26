#!/usr/bin/env bash

FAIL=0

bm_test_pass() {
  printf 'ok %s\n' "$1"
}

bm_test_fail() {
  printf 'FAIL %s\n' "$1"
  printf '  got:  [%s]\n' "$2"
  printf '  want: [%s]\n' "$3"
  FAIL=1
}

assert_eq() {
  if [ "$2" = "$3" ]; then
    bm_test_pass "$1"
  else
    bm_test_fail "$1" "$3" "$2"
  fi
}

assert_rc() {
  if [ "$3" -eq "$2" ]; then
    bm_test_pass "$1"
  else
    bm_test_fail "$1" "$3" "$2"
  fi
}

assert_contains() {
  case "$2" in
    *"$3"*) bm_test_pass "$1" ;;
    *) bm_test_fail "$1" "output missing: $3" "$3" ;;
  esac
}

bm_test_finish() {
  exit "$FAIL"
}
