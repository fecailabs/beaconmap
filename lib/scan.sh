#!/usr/bin/env bash

bm_iw_binary() {
  if [ -n "${BEACONMAP_IW:-}" ]; then
    printf '%s\n' "$BEACONMAP_IW"
  else
    command -v iw || bm_die 2 "iw not found in PATH (set BEACONMAP_IW to override)"
  fi
}

bm_run_iw() {
  local iface=$1 iwbin
  iwbin=$(bm_iw_binary)
  if [ -z "$iwbin" ]; then
    bm_die 2 "iw not found in PATH (set BEACONMAP_IW to override)"
  fi
  if [ ! -x "$iwbin" ]; then
    bm_die 2 "iw is not executable: $iwbin"
  fi
  "$iwbin" dev "$iface" scan || bm_die 2 "iw scan failed on interface $iface"
}

bm_trim() {
  local s=$1
  s=${s#"${s%%[![:space:]]*}"}
  s=${s%"${s##*[![:space:]]}"}
  printf '%s' "$s"
}

bm_freq_channel() {
  local f=$1
  case "$f" in
    "" | *[!0-9]*) return 0 ;;
  esac
  if [ "$f" -ge 2412 ] && [ "$f" -le 2472 ]; then
    printf '%d' $(( (f - 2412) / 5 + 1 ))
  elif [ "$f" -eq 2484 ]; then
    printf '14'
  elif [ "$f" -ge 5160 ] && [ "$f" -le 5885 ]; then
    printf '%d' $(( (f - 5000) / 5 ))
  fi
}

bm_scan_begin() {
  BM_S_BSSID=""
  BM_S_HIDDEN=1
  BM_S_CHANNEL=""
  BM_S_FREQ=""
  BM_S_SIGNAL=""
  BM_S_SSID=""
  BM_S_PRIVACY=0
  BM_S_RSN=0
  BM_S_WPA=0
  BM_S_PSK=0
  BM_S_SAE=0
  BM_S_BLOCK=""
  BM_S_HAVE=0
}

bm_parse_reset() {
  bm_scan_begin
  BM_SCAN_IFACE=""
}

bm_scan_line() {
  local line=$1 val numval
  case "$line" in
    "BSS "*)
      bm_flush_record
      bm_scan_begin
      val=${line#BSS }
      BM_S_BSSID=${val%%[ (]*}
      BM_S_HAVE=1
      case "$val" in
        *"(on "*)
          val=${val#*"(on "}
          val=${val%%)*}
          if [ -z "$BM_SCAN_IFACE" ]; then
            BM_SCAN_IFACE=$val
          fi
          ;;
      esac
      ;;
    "$BM_TAB"RSN:*)
      BM_S_RSN=1
      BM_S_BLOCK="rsn"
      ;;
    "$BM_TAB"WPA:*)
      BM_S_WPA=1
      BM_S_BLOCK="wpa"
      ;;
    "$BM_TAB"freq:*)
      BM_S_FREQ=$(bm_trim "${line#*:}")
      ;;
    "$BM_TAB"signal\ avg:*) : ;;
    "$BM_TAB"signal:*)
      val=$(bm_trim "${line#*:}")
      val=${val%%' '*}
      val=${val%%.*}
      numval=$val
      case "$numval" in
        -*) numval=${numval#-} ;;
      esac
      case "$numval" in
        "" | *[!0-9]*) : ;;
        *) BM_S_SIGNAL=$val ;;
      esac
      ;;
    "$BM_TAB"capability:*)
      case "$line" in
        *Privacy*) BM_S_PRIVACY=1 ;;
      esac
      ;;
    "$BM_TAB"SSID:*)
      val=${line#*SSID:}
      val=${val# }
      BM_S_SSID=$val
      if [ -n "$val" ]; then
        BM_S_HIDDEN=0
      fi
      ;;
    "$BM_TAB"DS\ Parameter\ set:*)
      val=${line##*channel }
      case "$val" in
        "" | *[!0-9]*) : ;;
        *) BM_S_CHANNEL=$val ;;
      esac
      ;;
    "$BM_TAB$BM_TAB"*)
      if [ "$BM_S_BLOCK" = "rsn" ]; then
        case "$line" in
          *"Authentication suites"*)
            case "$line" in
              *PSK*) BM_S_PSK=1 ;;
            esac
            case "$line" in
              *SAE*) BM_S_SAE=1 ;;
            esac
            ;;
        esac
      fi
      ;;
    "$BM_TAB"?*)
      BM_S_BLOCK=""
      ;;
  esac
}

bm_flush_record() {
  local sec="OPEN"
  if [ "$BM_S_HAVE" -ne 1 ]; then
    return 0
  fi
  if [ "$BM_S_RSN" -eq 1 ] && [ "$BM_S_PSK" -eq 1 ] && [ "$BM_S_SAE" -eq 1 ]; then
    sec="MIXED"
  elif [ "$BM_S_RSN" -eq 1 ] && [ "$BM_S_SAE" -eq 1 ]; then
    sec="WPA3"
  elif [ "$BM_S_RSN" -eq 1 ]; then
    sec="WPA2"
  elif [ "$BM_S_WPA" -eq 1 ]; then
    sec="WPA1"
  elif [ "$BM_S_PRIVACY" -eq 1 ]; then
    sec="WEP"
  fi
  if [ -z "$BM_S_CHANNEL" ] && [ -n "$BM_S_FREQ" ]; then
    BM_S_CHANNEL=$(bm_freq_channel "$BM_S_FREQ")
  fi
  printf '%s%s%s%s%s%s%s%s%s%s%s%s%s\n' \
    "$BM_S_BSSID" "$BM_FS" \
    "$BM_S_HIDDEN" "$BM_FS" \
    "$BM_S_CHANNEL" "$BM_FS" \
    "$BM_S_FREQ" "$BM_FS" \
    "$BM_S_SIGNAL" "$BM_FS" \
    "$sec" "$BM_FS" \
    "${BM_S_SSID//$BM_TAB/ }"
  BM_S_HAVE=0
}

bm_parse_scan() {
  local input=${1:--} line
  bm_parse_reset
  if [ "$input" = "-" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      bm_scan_line "$line"
    done
  else
    bm_require_file "$input"
    while IFS= read -r line || [ -n "$line" ]; do
      bm_scan_line "$line"
    done < "$input"
  fi
  bm_flush_record
}

bm_sort_records() {
  LC_ALL=C sort -t "$BM_FS" -k5,5nr -k1,1
}
