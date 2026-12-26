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

printf '#!/usr/bin/env bash\nexit 0\n' > "$TEST_TMP/stubiw.sh"
chmod +x "$TEST_TMP/stubiw.sh"

BEACONMAP_IW="$TEST_TMP/stubiw.sh" "$BIN" check > "$TEST_TMP/out.txt" 2> "$TEST_TMP/err.txt"
assert_rc "check with valid stub iw exits 0" 0 "$?"

checkout=$(cat "$TEST_TMP/out.txt")
assert_contains "check reports iw path" "$checkout" "iw: $TEST_TMP/stubiw.sh"

BEACONMAP_IW="$TEST_TMP/stubiw.sh" "$BIN" check -i wlan0 > "$TEST_TMP/out.txt" 2> "$TEST_TMP/err.txt"
assert_rc "check valid interface exits 0" 0 "$?"

checkout=$(cat "$TEST_TMP/out.txt")
assert_contains "check reports interface valid" "$checkout" "interface: wlan0 (name valid)"

BEACONMAP_IW=/nonexistent/iw "$BIN" check > /dev/null 2> "$TEST_TMP/err.txt"
assert_rc "check missing iw path exits 2" 2 "$?"

grep -q "iw binary not found or not executable: /nonexistent/iw" "$TEST_TMP/err.txt"
assert_rc "check missing iw message" 0 "$?"

BEACONMAP_IW=/nonexistent/iw "$BIN" check -i wlan0 > /dev/null 2> "$TEST_TMP/err.txt"
assert_rc "check missing iw before interface exits 2" 2 "$?"

BEACONMAP_IW="$TEST_TMP/stubiw.sh" "$BIN" check -i "bad name" > /dev/null 2> "$TEST_TMP/err.txt"
assert_rc "check invalid interface name exits 3" 3 "$?"

grep -q "invalid interface name: bad name" "$TEST_TMP/err.txt"
assert_rc "check invalid interface message" 0 "$?"

BEACONMAP_IW="$TEST_TMP/stubiw.sh" "$BIN" check -i "wlan0!" > /dev/null 2>&1
assert_rc "check rejects punctuation interface" 3 "$?"

BEACONMAP_IW="$TEST_TMP/stubiw.sh" "$BIN" check -i "0123456789abcdef0" > /dev/null 2>&1
assert_rc "check rejects oversized interface name" 3 "$?"

mkdir -p "$TEST_TMP/emptybin"
ln -s "$(command -v rm)" "$TEST_TMP/emptybin/rm"
env PATH="$TEST_TMP/emptybin" /bin/bash "$BIN" check > /dev/null 2> "$TEST_TMP/err.txt"
assert_rc "check without iw in PATH exits 2" 2 "$?"

grep -q "iw not found in PATH" "$TEST_TMP/err.txt"
assert_rc "check no iw message" 0 "$?"

BEACONMAP_IW="$TEST_TMP/stubiw.sh" "$BIN" check -i wlan0 -q > "$TEST_TMP/out.txt" 2> "$TEST_TMP/err.txt"
assert_rc "check honours quiet flag" 0 "$?"

BEACONMAP_IW="$TEST_TMP/stubiw.sh" "$BIN" check -i wlan0 -o "$TEST_TMP/check.txt" > /dev/null
assert_rc "check honours output file" 0 "$?"

grep -q "name valid" "$TEST_TMP/check.txt"
assert_rc "check output file holds result" 0 "$?"

bm_test_finish
