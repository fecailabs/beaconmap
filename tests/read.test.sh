#!/usr/bin/env bash
set -u

case "$0" in
  */*) cd -- "${0%/*}" || exit 1 ;;
esac

source ./assert.sh

ROOT=$(CDPATH='' cd -- .. && pwd)
BIN="$ROOT/bin/beaconmap"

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

out=$("$BIN" read -f "$TEST_TMP/iwscan.txt")
rc=$?
assert_rc "read mode exit code" 0 "$rc"

expected=$(cat <<'EOF'
SIGNAL  CHANNEL  SECURITY  BSSID             SSID
-55     1        WPA2      00:11:22:33:44:55 HomeNet
-67     36       WPA3      11:22:33:44:55:66 SecureNet
-72     6        OPEN      aa:bb:cc:dd:ee:ff (hidden)
EOF
)
assert_eq "read table matches fixture" "$expected" "$out"

qout=$("$BIN" read -f "$TEST_TMP/iwscan.txt" -q)
qexpected=$(cat <<'EOF'
-55     1        WPA2      00:11:22:33:44:55 HomeNet
-67     36       WPA3      11:22:33:44:55:66 SecureNet
-72     6        OPEN      aa:bb:cc:dd:ee:ff (hidden)
EOF
)
assert_eq "quiet mode drops header" "$qexpected" "$qout"

"$BIN" read -f "$TEST_TMP/iwscan.txt" --json > "$TEST_TMP/out.json"
assert_rc "json mode exit code" 0 "$?"

jq -e '.count == 3' "$TEST_TMP/out.json" > /dev/null
assert_rc "json count field" 0 "$?"

jq -e '.interface == "wlan0"' "$TEST_TMP/out.json" > /dev/null
assert_rc "json interface derived from fixture" 0 "$?"

jq -e '.networks[0].ssid == "HomeNet" and .networks[0].security == "WPA2" and .networks[0].signal == -55 and .networks[0].channel == 1 and .networks[0].frequency == 2412 and .networks[0].hidden == false' "$TEST_TMP/out.json" > /dev/null
assert_rc "json first network fields" 0 "$?"

jq -e '.networks[1].ssid == "SecureNet" and .networks[1].security == "WPA3" and .networks[1].channel == 36' "$TEST_TMP/out.json" > /dev/null
assert_rc "json wpa3 network fields" 0 "$?"

jq -e '.networks[2].hidden == true and .networks[2].ssid == "" and .networks[2].security == "OPEN"' "$TEST_TMP/out.json" > /dev/null
assert_rc "json hidden network fields" 0 "$?"

stdout=$("$BIN" read -f "$TEST_TMP/iwscan.txt" -o "$TEST_TMP/outfile.txt")
rc=$?
assert_rc "output file mode exit code" 0 "$rc"
assert_eq "output file mode stdout empty" "" "$stdout"

fileout=$(cat "$TEST_TMP/outfile.txt")
assert_contains "output file holds table" "$fileout" "HomeNet"

"$BIN" read -f "$TEST_TMP/does-not-exist.txt" > /dev/null 2> "$TEST_TMP/err.txt"
assert_rc "read missing file exit code" 1 "$?"
grep -q "input file not found" "$TEST_TMP/err.txt"
assert_rc "read missing file message" 0 "$?"

"$BIN" read -f "$TEST_TMP/iwscan.txt" -nc > /dev/null
assert_rc "no colour flag accepted" 0 "$?"

bm_test_finish
