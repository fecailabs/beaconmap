#!/usr/bin/env bash

declare -A BM_DIFF_SIG
declare -A BM_DIFF_ROW
BM_DIFF_ORDER=()
declare -A BM_CUR_SIG
declare -A BM_CUR_ROW
BM_CUR_ORDER=()

BM_F_BSSID=""
BM_F_HIDDEN=""
BM_F_SIGNAL=""
BM_F_SSID=""

bm_event_fields() {
  IFS=$BM_FS read -r BM_E_ROUND BM_E_TYPE BM_E_BSSID BM_E_HIDDEN BM_E_SSID BM_E_ARG1 BM_E_ARG2 <<< "$1"
}

export BM_E_ROUND BM_E_TYPE BM_E_BSSID BM_E_HIDDEN BM_E_SSID BM_E_ARG1 BM_E_ARG2

bm_diff_load_prev() {
  local path=$1 row bssid
  BM_DIFF_ORDER=()
  BM_DIFF_SIG=()
  BM_DIFF_ROW=()
  while IFS= read -r row; do
    if [ -z "$row" ]; then
      continue
    fi
    bm_row_fields "$row"
    bssid=$BM_F_BSSID
    BM_DIFF_ORDER+=("$bssid")
    BM_DIFF_SIG[$bssid]=$BM_F_SIGNAL
    BM_DIFF_ROW[$bssid]=$row
  done < <(bm_sort_records < "$path")
}

bm_diff_load_cur() {
  local path=$1 row bssid
  BM_CUR_ORDER=()
  BM_CUR_SIG=()
  BM_CUR_ROW=()
  while IFS= read -r row; do
    if [ -z "$row" ]; then
      continue
    fi
    bm_row_fields "$row"
    bssid=$BM_F_BSSID
    BM_CUR_ORDER+=("$bssid")
    BM_CUR_SIG[$bssid]=$BM_F_SIGNAL
    BM_CUR_ROW[$bssid]=$row
  done < <(bm_sort_records < "$path")
}

bm_emit_event() {
  local round=$1 etype=$2 bssid=$3 hidden=$4 ssid=$5 arg1=$6 arg2=$7
  printf '%s%s%s%s%s%s%s%s%s%s%s%s%s\n' \
    "$round" "$BM_FS" \
    "$etype" "$BM_FS" \
    "$bssid" "$BM_FS" \
    "$hidden" "$BM_FS" \
    "$ssid" "$BM_FS" \
    "$arg1" "$BM_FS" \
    "$arg2"
}

bm_diff_rounds() {
  local round=$1 prevfile=$2 curfile=$3 bssid
  bm_diff_load_prev "$prevfile"
  bm_diff_load_cur "$curfile"
  for bssid in "${BM_CUR_ORDER[@]}"; do
    if [ -z "${BM_DIFF_SIG[$bssid]+x}" ]; then
      bm_row_fields "${BM_CUR_ROW[$bssid]}"
      bm_emit_event "$round" "NEW" "$bssid" "$BM_F_HIDDEN" "$BM_F_SSID" "$BM_F_SIGNAL" ""
    elif [ "${BM_DIFF_SIG[$bssid]}" != "${BM_CUR_SIG[$bssid]}" ]; then
      bm_row_fields "${BM_CUR_ROW[$bssid]}"
      bm_emit_event "$round" "SIGNAL-CHANGE" "$bssid" "$BM_F_HIDDEN" "$BM_F_SSID" "${BM_DIFF_SIG[$bssid]}" "${BM_CUR_SIG[$bssid]}"
    fi
  done
  for bssid in "${BM_DIFF_ORDER[@]}"; do
    if [ -n "${BM_CUR_SIG[$bssid]+x}" ]; then
      continue
    fi
    bm_row_fields "${BM_DIFF_ROW[$bssid]}"
    bm_emit_event "$round" "GONE" "$bssid" "$BM_F_HIDDEN" "$BM_F_SSID" "$BM_F_SIGNAL" ""
  done
}
