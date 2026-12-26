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

cat > "$TEST_TMP/stubiw.sh" <<'EOF'
#!/usr/bin/env bash
n=$(cat "$BM_TEST_STUB_COUNT")
cat "$BM_TEST_STUB_DIR/round$n.txt"
printf '%d' $(( n + 1 )) > "$BM_TEST_STUB_COUNT"
EOF
chmod +x "$TEST_TMP/stubiw.sh"

export BEACONMAP_IW="$TEST_TMP/stubiw.sh"
export BM_TEST_STUB_COUNT="$TEST_TMP/count"
export BM_TEST_STUB_DIR="$TEST_TMP"

make_round1() {
  {
    printf 'BSS 00:11:22:33:44:55(on wlan0)\n'
    printf '\tTSF: 1000000 usec (0d, 00:00:01.000)\n'
    printf '\tfreq: 2412\n'
    printf '\tsignal: -55.00 dBm\n'
    printf '\tcapability: ESS Privacy (0x0011)\n'
    printf '\tSSID: HomeNet\n'
    printf '\tDS Parameter set: channel 1\n'
    printf '\tRSN:\t * Version: 1\n'
    printf '\t\t * Authentication suites: PSK\n'
    printf 'BSS aa:bb:cc:dd:ee:ff(on wlan0)\n'
    printf '\tTSF: 2000000 usec (0d, 00:00:02.000)\n'
    printf '\tfreq: 2437\n'
    printf '\tsignal: -72.00 dBm\n'
    printf '\tcapability: ESS (0x0001)\n'
    printf '\tSSID: \n'
    printf '\tDS Parameter set: channel 6\n'
  } > "$TEST_TMP/round1.txt"
}

make_round2() {
  {
    printf 'BSS 00:11:22:33:44:55(on wlan0)\n'
    printf '\tTSF: 9000000 usec (0d, 00:00:09.000)\n'
    printf '\tfreq: 2412\n'
    printf '\tsignal: -60.00 dBm\n'
    printf '\tcapability: ESS Privacy (0x0011)\n'
    printf '\tSSID: HomeNet\n'
    printf '\tDS Parameter set: channel 1\n'
    printf '\tRSN:\t * Version: 1\n'
    printf '\t\t * Authentication suites: PSK\n'
    printf 'BSS cc:dd:ee:ff:00:11(on wlan0)\n'
    printf '\tTSF: 9100000 usec (0d, 00:00:09.100)\n'
    printf '\tfreq: 2462\n'
    printf '\tsignal: -70.00 dBm\n'
    printf '\tcapability: ESS Privacy (0x0011)\n'
    printf '\tSSID: newNet\n'
    printf '\tDS Parameter set: channel 11\n'
    printf '\tRSN:\t * Version: 1\n'
    printf '\t\t * Authentication suites: PSK SAE\n'
  } > "$TEST_TMP/round2.txt"
}

make_round1
make_round2

printf '1' > "$BM_TEST_STUB_COUNT"
out=$("$BIN" monitor -i wlan0 -n 2 --interval 0)
rc=$?
assert_rc "monitor exit code" 0 "$rc"

expected=$(cat <<'EOF'
[2] SIGNAL-CHANGE 00:11:22:33:44:55 HomeNet signal=-55 -> -60
[2] NEW cc:dd:ee:ff:00:11 newNet signal=-70
[2] GONE aa:bb:cc:dd:ee:ff (hidden) signal=-72
EOF
)
assert_eq "monitor events exact" "$expected" "$out"

printf '1' > "$BM_TEST_STUB_COUNT"
"$BIN" monitor -i wlan0 -n 2 --interval 0 --json > "$TEST_TMP/events.json"
rc=$?
assert_rc "monitor json exit code" 0 "$rc"

jq -e '.rounds == 2 and .count == 3 and .interface == "wlan0"' "$TEST_TMP/events.json" > /dev/null
assert_rc "monitor json header fields" 0 "$?"

jq -e '.events[0].type == "SIGNAL-CHANGE" and .events[0].round == 2 and .events[0].bssid == "00:11:22:33:44:55" and .events[0].previous == -55 and .events[0].signal == -60' "$TEST_TMP/events.json" > /dev/null
assert_rc "monitor json signal-change event" 0 "$?"

jq -e '.events[1].type == "NEW" and .events[1].bssid == "cc:dd:ee:ff:00:11" and .events[1].ssid == "newNet" and .events[1].signal == -70' "$TEST_TMP/events.json" > /dev/null
assert_rc "monitor json new event" 0 "$?"

jq -e '.events[2].type == "GONE" and .events[2].bssid == "aa:bb:cc:dd:ee:ff" and .events[2].hidden == true and .events[2].signal == -72' "$TEST_TMP/events.json" > /dev/null
assert_rc "monitor json gone event" 0 "$?"

printf '1' > "$BM_TEST_STUB_COUNT"
single=$("$BIN" monitor -i wlan0 -n 1 --interval 0 -q)
assert_rc "monitor single round exit code" 0 "$?"
assert_eq "monitor single round has no events" "" "$single"

printf '1' > "$BM_TEST_STUB_COUNT"
qout=$("$BIN" monitor -i wlan0 -n 2 --interval 0 -q)
assert_contains "quiet mode keeps event lines" "$qout" "[2] NEW cc:dd:ee:ff:00:11 newNet signal=-70"

BEACONMAP_IW="$TEST_TMP/missing-iw" "$BIN" monitor -i wlan0 -n 2 --interval 0 > /dev/null 2> "$TEST_TMP/err.txt"
assert_rc "monitor with broken iw path exits 2" 2 "$?"

"$BIN" monitor -i wlan0 -n 0 --interval 0 > /dev/null 2>&1
assert_rc "monitor rejects zero rounds" 1 "$?"

bm_test_finish
