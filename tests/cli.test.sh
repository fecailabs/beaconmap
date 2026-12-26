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

printf 'BSS 00:11:22:33:44:55(on wlan0)\n\tfreq: 2412\n\tsignal: -55.00 dBm\n\tcapability: ESS Privacy (0x0011)\n\tSSID: HomeNet\n\tDS Parameter set: channel 1\n\tRSN:\t * Version: 1\n\t\t * Authentication suites: PSK\n' > "$TEST_TMP/iwscan.txt"

version=$("$BIN" -version)
rc=$?
assert_rc "version flag exit code" 0 "$rc"
assert_eq "version flag output" "beaconmap 0.1.0" "$version"

version2=$("$BIN" --version)
assert_eq "long version flag output" "beaconmap 0.1.0" "$version2"

"$BIN" -h > "$TEST_TMP/help.txt"
assert_rc "help flag exit code" 0 "$?"
grep -q "Usage:" "$TEST_TMP/help.txt"
assert_rc "help contains usage" 0 "$?"
grep -q "monitor" "$TEST_TMP/help.txt"
assert_rc "help lists monitor mode" 0 "$?"
grep -q "BEACONMAP_IW" "$TEST_TMP/help.txt"
assert_rc "help documents environment override" 0 "$?"

"$BIN" > /dev/null 2>&1
assert_rc "no arguments exits 1" 1 "$?"

"$BIN" bogus > /dev/null 2>&1
assert_rc "unknown mode exits 1" 1 "$?"

"$BIN" scan > /dev/null 2>&1
assert_rc "scan without interface exits 1" 1 "$?"

"$BIN" scan -i "bad iface" > /dev/null 2>&1
assert_rc "scan invalid interface exits 3" 3 "$?"

BEACONMAP_IW="$TEST_TMP/missing" "$BIN" scan -i wlan0 > /dev/null 2>&1
assert_rc "scan without iw exits 2" 2 "$?"

"$BIN" monitor -i wlan0 > /dev/null 2>&1
assert_rc "monitor without rounds exits 1" 1 "$?"

"$BIN" read > /dev/null 2>&1
assert_rc "read without file exits 1" 1 "$?"

"$BIN" bogusmode -i wlan0 > /dev/null 2>&1
assert_rc "unknown mode with flags exits 1" 1 "$?"

"$BIN" read -f "$TEST_TMP/iwscan.txt" --wat > /dev/null 2>&1
assert_rc "unknown flag exits 1" 1 "$?"

"$BIN" read -f > /dev/null 2>&1
assert_rc "flag without value exits 1" 1 "$?"

"$BIN" monitor -i wlan0 -n 2 --interval xx > /dev/null 2>&1
assert_rc "non numeric interval exits 1" 1 "$?"

"$BIN" monitor -i wlan0 -n zz > /dev/null 2>&1
assert_rc "non numeric rounds exits 1" 1 "$?"

"$BIN" monitor -i wlan0 -n 2000 > /dev/null 2>&1
assert_rc "oversized rounds exits 1" 1 "$?"

"$BIN" read -f "$TEST_TMP/iwscan.txt" -o "$TEST_TMP/nodir/out.txt" > /dev/null 2>&1
assert_rc "unwritable output file exits 1" 1 "$?"

"$BIN" read -f "$TEST_TMP/iwscan.txt" --json -q -nc > "$TEST_TMP/out.json"
assert_rc "flag combination exit code" 0 "$?"
jq -e '.count == 1 and .networks[0].ssid == "HomeNet"' "$TEST_TMP/out.json" > /dev/null
assert_rc "flag combination json valid" 0 "$?"

BEACONMAP_IW="$TEST_TMP/missing" "$BIN" read -f "$TEST_TMP/iwscan.txt" > "$TEST_TMP/quietout.txt" 2> "$TEST_TMP/err.txt"
assert_rc "read mode ignores broken iw override" 0 "$?"

bm_test_finish
