# Changelog

## 0.1.0 - 2026-12-26

Initial release.

### Added

- `scan` mode: parse one iw scan into a signal-sorted AP table with security
  classification (OPEN, WPA1, WPA2, WPA3, MIXED, WEP) and hidden network
  rendering.
- `monitor` mode: diff consecutive scan rounds and report NEW, GONE and
  SIGNAL-CHANGE events with round numbers.
- `read` mode: offline parsing of saved iw scan output.
- `check` mode: verify the iw binary and interface name validity.
- `--json` output for surveys and monitor events, `-o` file output, `-q`
  quiet mode and `-nc` no-colour mode.
- `BEACONMAP_IW` environment override enabling fully offline operation and
  hardware-free testing.
- Deterministic exit codes: 0 success, 1 usage or input error, 2 iw missing
  or scan failed, 3 invalid interface name.
- Offline fixture-based test suite plus shellcheck and `bash -n` gates in CI.
