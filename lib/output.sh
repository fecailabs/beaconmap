#!/usr/bin/env bash

BM_F_BSSID=""
BM_F_HIDDEN=""
BM_F_CHANNEL=""
BM_F_FREQ=""
BM_F_SIGNAL=""
BM_F_SECURITY=""
BM_F_SSID=""
BM_E_ROUND=""
BM_E_TYPE=""
BM_E_BSSID=""
BM_E_HIDDEN=""
BM_E_SSID=""
BM_E_ARG1=""
BM_E_ARG2=""

bm_color_code() {
  if [ "$BM_COLOR" -ne 1 ]; then
    return 0
  fi
  printf '\033[%sm' "$1"
}

bm_display_ssid() {
  if [ "$2" = "1" ]; then
    printf '%s' "(hidden)"
  else
    printf '%s' "$1"
  fi
}

bm_json_escape() {
  local s=$1 out="" i ch
  for ((i = 0; i < ${#s}; i++)); do
    ch=${s:i:1}
    case "$ch" in
      "\\") out+="\\\\" ;;
      '"') out+='\"' ;;
      "$BM_TAB") out+='\\t' ;;
      $'\r') out+='\\r' ;;
      *) out+="$ch" ;;
    esac
  done
  printf '%s' "$out"
}

bm_json_num_or_null() {
  local v=$1
  case "$v" in
    -*) v=${v#-} ;;
  esac
  case "$v" in
    "" | *[!0-9]*) printf 'null' ;;
    *) printf '%s' "$1" ;;
  esac
}

bm_print_table() {
  local file=$1 row
  if [ "$BM_OPT_QUIET" -ne 1 ]; then
    printf '%-7s %-8s %-9s %-17s %s\n' "SIGNAL" "CHANNEL" "SECURITY" "BSSID" "SSID"
  fi
  while IFS= read -r row; do
    if [ -z "$row" ]; then
      continue
    fi
    bm_row_fields "$row"
    printf '%-7s %-8s %-9s %-17s %s\n' \
      "$BM_F_SIGNAL" \
      "$BM_F_CHANNEL" \
      "$BM_F_SECURITY" \
      "$BM_F_BSSID" \
      "$(bm_display_ssid "$BM_F_SSID" "$BM_F_HIDDEN")"
  done < <(bm_sort_records < "$file")
}

bm_json_interface() {
  if [ -n "$1" ]; then
    printf '  "interface": "%s",\n' "$(bm_json_escape "$1")"
  else
    printf '  "interface": null,\n'
  fi
}

bm_print_scan_json() {
  local file=$1 iface=${2:-} row n=0 total
  total=$(wc -l < "$file")
  printf '{\n'
  bm_json_interface "$iface"
  printf '  "count": %d,\n' "$total"
  if [ "$total" -eq 0 ]; then
    printf '  "networks": []\n'
    printf '}\n'
    return 0
  fi
  printf '  "networks": [\n'
  while IFS= read -r row; do
    if [ -z "$row" ]; then
      continue
    fi
    n=$((n + 1))
    bm_row_fields "$row"
    printf '    {\n'
    printf '      "ssid": "%s",\n' "$(bm_json_escape "$BM_F_SSID")"
    if [ "$BM_F_HIDDEN" = "1" ]; then
      printf '      "hidden": true,\n'
    else
      printf '      "hidden": false,\n'
    fi
    printf '      "bssid": "%s",\n' "$(bm_json_escape "$BM_F_BSSID")"
    printf '      "channel": %s,\n' "$(bm_json_num_or_null "$BM_F_CHANNEL")"
    printf '      "frequency": %s,\n' "$(bm_json_num_or_null "$BM_F_FREQ")"
    printf '      "signal": %s,\n' "$(bm_json_num_or_null "$BM_F_SIGNAL")"
    printf '      "security": "%s"\n' "$(bm_json_escape "$BM_F_SECURITY")"
    if [ "$n" -eq "$total" ]; then
      printf '    }\n'
    else
      printf '    },\n'
    fi
  done < <(bm_sort_records < "$file")
  printf '  ]\n'
  printf '}\n'
}

bm_print_events_text() {
  local file=$1 row marker color reset
  reset=$(bm_color_code "0")
  while IFS= read -r row; do
    if [ -z "$row" ]; then
      continue
    fi
    bm_event_fields "$row"
    marker=$BM_E_TYPE
    case "$marker" in
      NEW) color=$(bm_color_code "32") ;;
      GONE) color=$(bm_color_code "31") ;;
      *) color=$(bm_color_code "33") ;;
    esac
    if [ "$BM_E_TYPE" = "SIGNAL-CHANGE" ]; then
      printf '[%s] %s%s%s %s %s signal=%s -> %s\n' \
        "$BM_E_ROUND" "$color" "$marker" "$reset" \
        "$BM_E_BSSID" \
        "$(bm_display_ssid "$BM_E_SSID" "$BM_E_HIDDEN")" \
        "$BM_E_ARG1" "$BM_E_ARG2"
    else
      printf '[%s] %s%s%s %s %s signal=%s\n' \
        "$BM_E_ROUND" "$color" "$marker" "$reset" \
        "$BM_E_BSSID" \
        "$(bm_display_ssid "$BM_E_SSID" "$BM_E_HIDDEN")" \
        "$BM_E_ARG1"
    fi
  done < "$file"
}

bm_print_events_json() {
  local file=$1 iface=${2:-} rounds=$3 row n=0 total
  total=$(wc -l < "$file")
  printf '{\n'
  bm_json_interface "$iface"
  printf '  "rounds": %d,\n' "$rounds"
  printf '  "count": %d,\n' "$total"
  if [ "$total" -eq 0 ]; then
    printf '  "events": []\n'
    printf '}\n'
    return 0
  fi
  printf '  "events": [\n'
  while IFS= read -r row; do
    if [ -z "$row" ]; then
      continue
    fi
    n=$((n + 1))
    bm_event_fields "$row"
    printf '    {\n'
    printf '      "round": %s,\n' "$(bm_json_num_or_null "$BM_E_ROUND")"
    printf '      "type": "%s",\n' "$(bm_json_escape "$BM_E_TYPE")"
    printf '      "bssid": "%s",\n' "$(bm_json_escape "$BM_E_BSSID")"
    printf '      "ssid": "%s",\n' "$(bm_json_escape "$BM_E_SSID")"
    if [ "$BM_E_HIDDEN" = "1" ]; then
      printf '      "hidden": true,\n'
    else
      printf '      "hidden": false,\n'
    fi
    if [ "$BM_E_TYPE" = "SIGNAL-CHANGE" ]; then
      printf '      "previous": %s,\n' "$(bm_json_num_or_null "$BM_E_ARG1")"
      printf '      "signal": %s\n' "$(bm_json_num_or_null "$BM_E_ARG2")"
    else
      printf '      "signal": %s\n' "$(bm_json_num_or_null "$BM_E_ARG1")"
    fi
    if [ "$n" -eq "$total" ]; then
      printf '    }\n'
    else
      printf '    },\n'
    fi
  done < "$file"
  printf '  ]\n'
  printf '}\n'
}
