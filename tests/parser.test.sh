#!/usr/bin/env bash
set -u

case "$0" in
  */*) cd -- "${0%/*}" || exit 1 ;;
esac

source ../lib/common.sh
source ../lib/scan.sh
source ../lib/output.sh
source ./assert.sh

TEST_TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TEST_TMP"' EXIT

make_iwscan() {
  {
    printf 'BSS 00:11:22:33:44:55(on wlan0) -- associated\n'
    printf '\tTSF: 1000000 usec (0d, 00:00:01.000)\n'
    printf '\tfreq: 2412\n'
    printf '\tsignal: -55.00 dBm\n'
    printf '\tsignal avg: -54.00 dBm\n'
    printf '\tbeacon interval: 100 TU\n'
    printf '\tcapability: ESS Privacy RadioMeasure (0x1011)\n'
    printf '\tSSID: HomeNet\n'
    printf '\tDS Parameter set: channel 1\n'
    printf '\tRSN:\t * Version: 1\n'
    printf '\t\t * Group cipher: CCMP\n'
    printf '\t\t * Pairwise ciphers: CCMP\n'
    printf '\t\t * Authentication suites: PSK\n'
    printf '\t\t * Capabilities: 1-PTKSA-RC 1-GTKSA-RC (0x0000)\n'
    printf '\tSupported rates: 1.0* 2.0* 5.5* 11.0*\n'
    printf 'BSS aa:bb:cc:dd:ee:ff(on wlan0)\n'
    printf '\tTSF: 2000000 usec (0d, 00:00:02.000)\n'
    printf '\tfreq: 2437\n'
    printf '\tsignal: -72.00 dBm\n'
    printf '\tbeacon interval: 100 TU\n'
    printf '\tcapability: ESS (0x0001)\n'
    printf '\tSSID: \n'
    printf '\tDS Parameter set: channel 6\n'
    printf '\tSupported rates: 1.0* 2.0* 5.5* 11.0*\n'
    printf 'BSS 11:22:33:44:55:66(on wlan0)\n'
    printf '\tTSF: 3000000 usec (0d, 00:00:03.000)\n'
    printf '\tfreq: 5180\n'
    printf '\tsignal: -67.50 dBm\n'
    printf '\tbeacon interval: 100 TU\n'
    printf '\tcapability: ESS Privacy (0x0011)\n'
    printf '\tSSID: SecureNet\n'
    printf '\tDS Parameter set: channel 36\n'
    printf '\tRSN:\t * Version: 1\n'
    printf '\t\t * Group cipher: CCMP\n'
    printf '\t\t * Pairwise ciphers: CCMP\n'
    printf '\t\t * Authentication suites: SAE\n'
    printf '\t\t * Capabilities: 1-PTKSA-RC 1-GTKSA-RC (0x0000)\n'
  } > "$1"
}

make_iwscan "$TEST_TMP/iwscan.txt"
bm_parse_scan "$TEST_TMP/iwscan.txt" > "$TEST_TMP/records.txt"
assert_rc "parser exit code" 0 "$?"

rowcount=$(wc -l < "$TEST_TMP/records.txt")
rowcount=${rowcount// /}
assert_eq "record count" "3" "$rowcount"

homenet=$(grep '^00:11:22:33:44:55' "$TEST_TMP/records.txt")
IFS=$BM_FS read -r bss hid ch frq sig sec ssid <<< "$homenet"
assert_eq "homenet bssid" "00:11:22:33:44:55" "$bss"
assert_eq "homenet not hidden" "0" "$hid"
assert_eq "homenet channel" "1" "$ch"
assert_eq "homenet frequency" "2412" "$frq"
assert_eq "homenet signal" "-55" "$sig"
assert_eq "homenet security" "WPA2" "$sec"
assert_eq "homenet ssid" "HomeNet" "$ssid"

hidden=$(grep '^aa:bb:cc:dd:ee:ff' "$TEST_TMP/records.txt")
IFS=$BM_FS read -r bss hid ch frq sig sec ssid <<< "$hidden"
assert_eq "hidden bssid" "aa:bb:cc:dd:ee:ff" "$bss"
assert_eq "hidden flag" "1" "$hid"
assert_eq "hidden channel" "6" "$ch"
assert_eq "hidden signal" "-72" "$sig"
assert_eq "hidden security" "OPEN" "$sec"
assert_eq "hidden ssid empty" "" "$ssid"

secure=$(grep '^11:22:33:44:55:66' "$TEST_TMP/records.txt")
IFS=$BM_FS read -r bss hid ch frq sig sec ssid <<< "$secure"
assert_eq "securenet signal" "-67" "$sig"
assert_eq "securenet security" "WPA3" "$sec"
assert_eq "securenet channel" "36" "$ch"

assert_eq "hidden ssid renders as (hidden)" "(hidden)" "$(bm_display_ssid "" 1)"
assert_eq "named ssid renders verbatim" "HomeNet" "$(bm_display_ssid "HomeNet" 0)"

order=""
while IFS= read -r row; do
  IFS=$BM_FS read -r first rest <<< "$row"
  order+="$first "
done < <(bm_sort_records < "$TEST_TMP/records.txt")
assert_eq "sort order by signal desc" "00:11:22:33:44:55 11:22:33:44:55:66 aa:bb:cc:dd:ee:ff " "$order"

printf 'BSS 22:22:22:22:22:22(on wlan0)\n\tfreq: 2437\n\tsignal: -40.00 dBm\n\tcapability: ESS Privacy (0x0011)\n\tSSID: MixedNet\n\tRSN:\t * Version: 1\n\t\t * Authentication suites: PSK SAE\n' > "$TEST_TMP/mixed.txt"
bm_parse_scan "$TEST_TMP/mixed.txt" > "$TEST_TMP/mixed.rec"
mixed=$(cat "$TEST_TMP/mixed.rec")
IFS=$BM_FS read -r bss hid ch frq sig sec ssid <<< "$mixed"
assert_eq "mixed security label" "MIXED" "$sec"

printf 'BSS 33:33:33:33:33:33(on wlan0)\n\tfreq: 2412\n\tsignal: -80.00 dBm\n\tcapability: ESS Privacy (0x0011)\n\tSSID: OldNet\n\tWPA:\t * Version: 1\n\t\t * Authentication suites: PSK\n' > "$TEST_TMP/wpa1.txt"
bm_parse_scan "$TEST_TMP/wpa1.txt" > "$TEST_TMP/wpa1.rec"
wpa1=$(cat "$TEST_TMP/wpa1.rec")
IFS=$BM_FS read -r bss hid ch frq sig sec ssid <<< "$wpa1"
assert_eq "wpa1 security label" "WPA1" "$sec"
assert_eq "wpa1 channel derived from freq" "1" "$ch"

printf 'BSS 44:44:44:44:44:44(on wlan0)\n\tfreq: 5180\n\tsignal: -65.00 dBm\n\tcapability: ESS Privacy (0x0011)\n\tSSID: WepNet\n' > "$TEST_TMP/wep.txt"
bm_parse_scan "$TEST_TMP/wep.txt" > "$TEST_TMP/wep.rec"
wep=$(cat "$TEST_TMP/wep.rec")
IFS=$BM_FS read -r bss hid ch frq sig sec ssid <<< "$wep"
assert_eq "wep security label" "WEP" "$sec"
assert_eq "channel derived from 5g freq" "36" "$ch"

printf 'BSS 55:55:55:55:55:55(on wlan0)\n\tfreq: 2462\n\tsignal: -75.00 dBm\n\tcapability: ESS (0x0001)\n' > "$TEST_TMP/nossid.txt"
bm_parse_scan "$TEST_TMP/nossid.txt" > "$TEST_TMP/nossid.rec"
nossid=$(cat "$TEST_TMP/nossid.rec")
IFS=$BM_FS read -r bss hid ch frq sig sec ssid <<< "$nossid"
assert_eq "missing ssid line treated as hidden" "1" "$hid"

bm_test_finish
