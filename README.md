# beaconmap

Wireless access point surveyor parsing iw scan output for authorised wireless
assessments (Shell).

beaconmap wraps `iw dev <iface> scan`, turns the raw scan text into a sorted
table of access points with security classification, and can diff consecutive
scan rounds to surface networks that appear, disappear, or change signal
strength. It also parses saved iw output offline, which makes the whole tool
testable without any wireless hardware.

## Scope

beaconmap is for authorised security testing and research only. Only use it
against wireless networks you own or are explicitly permitted to assess.
Scanning networks without authorisation is illegal in most jurisdictions.

## Features

- `scan`: one iw scan parsed into a table sorted by signal strength.
- `monitor`: repeated scans with NEW, GONE and SIGNAL-CHANGE diff events.
- `read`: offline parsing of saved iw scan output (pipeline mode).
- `check`: verify the iw binary and interface names before a survey.
- Security classification from RSN/WPA information elements: OPEN, WPA1,
  WPA2, WPA3, MIXED (WPA2/WPA3 transition, PSK plus SAE) and WEP
  (privacy bit without RSN/WPA data).
- Hidden networks are reported as `(hidden)`.
- Text tables or `--json` output for both surveys and diff events.
- Deterministic exit codes for scripting: 0 success, 1 usage or input error,
  2 iw missing or scan failed, 3 invalid interface name.

## Requirements

- bash 4.4 or newer
- iw on PATH, or the path set in `BEACONMAP_IW`
- jq (only needed for the test suite)
- root or CAP_NET_ADMIN for live scans, since iw scan requires it on most
  drivers

## Install

```bash
git clone https://github.com/fecailabs/beaconmap && cd beaconmap
bin/beaconmap -h
```

## Usage

```bash
bin/beaconmap scan -i wlan0
bin/beaconmap monitor -i wlan0 -n 5 --interval 4
bin/beaconmap read -f iwoutput.txt --json
bin/beaconmap check -i wlan0
```

### Modes

| Mode      | Purpose                                                     |
| --------- | ----------------------------------------------------------- |
| `scan`    | run one iw scan on the interface and print the AP table     |
| `monitor` | run repeated scans and report NEW, GONE, SIGNAL-CHANGE      |
| `read`    | parse saved iw scan output from a file, no hardware needed  |
| `check`   | verify the iw binary is present and the interface name sane |

### Flags

| Flag               | Description                                       |
| ------------------ | ------------------------------------------------- |
| `-i <iface>`       | wireless interface name                           |
| `-n <rounds>`      | monitor rounds, 1 to 1000                         |
| `--interval <sec>` | seconds between monitor rounds, 0 to 3600, default 4 |
| `-f <file>`        | saved iw scan output for `read`                   |
| `-o <file>`        | write output to file instead of stdout            |
| `--json`           | JSON output instead of text                       |
| `-q`               | quiet: drop table headers and info messages       |
| `-nc`              | disable colour even on a terminal                 |
| `-h`               | help                                              |
| `-version`         | print version                                     |

### Environment

`BEACONMAP_IW` overrides the iw lookup. Set it to a wrapper script that
prints canned iw output to drive beaconmap entirely from fixtures:

```bash
BEACONMAP_IW=/path/to/stub bin/beaconmap monitor -i wlan0 -n 2 --interval 0
```

### Survey output

```text
SIGNAL  CHANNEL  SECURITY  BSSID             SSID
-55     1        WPA2      00:11:22:33:44:55 HomeNet
-67     36       WPA3      11:22:33:44:55:66 SecureNet
-72     6        OPEN      aa:bb:cc:dd:ee:ff (hidden)
```

### Monitor output

```text
[2] SIGNAL-CHANGE 00:11:22:33:44:55 HomeNet signal=-55 -> -60
[2] NEW cc:dd:ee:ff:00:11 newNet signal=-70
[2] GONE aa:bb:cc:dd:ee:ff (hidden) signal=-72
```

### JSON output

`--json` on `scan` and `read` emits one document with an interface name, a
count and a networks array:

```json
{
  "interface": "wlan0",
  "count": 1,
  "networks": [
    {
      "ssid": "HomeNet",
      "hidden": false,
      "bssid": "00:11:22:33:44:55",
      "channel": 1,
      "frequency": 2412,
      "signal": -55,
      "security": "WPA2"
    }
  ]
}
```

`--json` on `monitor` emits the same shape with rounds and an events array,
where each event carries `round`, `type`, `bssid`, `ssid`, `hidden` and
`signal` (plus `previous` for SIGNAL-CHANGE events).

## Layout

| Path            | Role                                          |
| --------------- | --------------------------------------------- |
| `bin/beaconmap` | dispatcher: flags, modes, exit codes          |
| `lib/common.sh` | shared helpers and record field splitting     |
| `lib/scan.sh`   | iw runner and iw scan output parser           |
| `lib/diff.sh`   | monitor round diffing and event records       |
| `lib/output.sh` | text table and JSON rendering                 |

## Development

The test suite runs entirely offline against fixture iw output, including
monitor mode, which uses a stub iw script through `BEACONMAP_IW`.

```bash
shellcheck bin/beaconmap lib/*.sh tests/*.sh
bash tests/runtests.sh
```

Continuous integration runs `bash -n` over every shell file, shellcheck over
the dispatcher and all libraries plus tests, and the test suite.

## License

MIT, see [LICENSE](LICENSE).
