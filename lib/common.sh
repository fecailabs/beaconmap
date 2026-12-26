#!/usr/bin/env bash

export BM_VERSION="${BM_VERSION:-0.1.0}"
export BM_PROG="${BM_PROG:-beaconmap}"
BM_TAB=$(printf '\t')
export BM_TAB
BM_FS=$(printf '\037')
export BM_FS
export BM_OPT_JSON="${BM_OPT_JSON:-0}"
export BM_OPT_QUIET="${BM_OPT_QUIET:-0}"
export BM_OPT_NOCOLOR="${BM_OPT_NOCOLOR:-0}"
export BM_OPT_OUT="${BM_OPT_OUT:-}"
export BM_COLOR="${BM_COLOR:-0}"
export BM_ORIG_PWD="${BM_ORIG_PWD:-}"
export BM_SCAN_IFACE="${BM_SCAN_IFACE:-}"

bm_die() {
  local code=$1
  shift
  printf '%s: %s\n' "$BM_PROG" "$*" >&2
  exit "$code"
}

bm_log() {
  if [ "$BM_OPT_QUIET" -eq 1 ]; then
    return 0
  fi
  printf '%s: %s\n' "$BM_PROG" "$*" >&2
}

bm_valid_interface() {
  case "$1" in
    "" | *[!A-Za-z0-9._-]*) return 1 ;;
  esac
  [ "${#1}" -le 15 ]
}

bm_require_file() {
  if [ -z "$1" ]; then
    bm_die 1 "no input file given (use -f <file>)"
  fi
  if [ ! -f "$1" ]; then
    bm_die 1 "input file not found: $1"
  fi
  if [ ! -r "$1" ]; then
    bm_die 1 "input file not readable: $1"
  fi
}

bm_resolve_path() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s\n' "$BM_ORIG_PWD/$1" ;;
  esac
}

bm_open_output() {
  if [ -z "$BM_OPT_OUT" ]; then
    return 0
  fi
  if ! exec 1>"$BM_OPT_OUT"; then
    bm_die 1 "cannot open output file: $BM_OPT_OUT"
  fi
}

bm_row_fields() {
  IFS=$BM_FS read -r BM_F_BSSID BM_F_HIDDEN BM_F_CHANNEL BM_F_FREQ BM_F_SIGNAL BM_F_SECURITY BM_F_SSID <<< "$1"
}

export BM_F_BSSID BM_F_HIDDEN BM_F_CHANNEL BM_F_FREQ BM_F_SIGNAL BM_F_SECURITY BM_F_SSID
