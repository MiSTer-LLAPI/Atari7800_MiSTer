# Atari7800 LLAPI controller profiles

## Status

This branch extends the existing LLAPI core at
[`d28695c4457242486f195028e81c8ff17fa5aa6a`](https://github.com/MiSTer-LLAPI/Atari7800_MiSTer/tree/d28695c4457242486f195028e81c8ff17fa5aa6a).
The seven keypad controller types below are selected automatically from complete
LLAPI status reports. The native Atari7800 pad (type 4) has its own two-button/HAT
profile, with USB console controls and analog-axis complements and no keypad.
No new controller-profile menu is required. The existing
`Port1 Input` / `Port2 Input` options still select the peripheral emulated for the
game: use its existing `Auto` header selection or `Keypad` for an Atari 2600
keypad game. Detecting a physical keypad does not override the game's input mode.

Functional simulations pass. **Quartus compilation, fitting, full-core timing,
physical CDC measurements and hardware/controller tests remain pending.** No new
RBF or Update All release is produced by these source changes. The existing
adapter protocol and timing constants are retained; this is not an upgrade to
the separate Enhanced 1.2 driver.

## Controller mappings

Raw button numbers below are zero-based. The manufacturer's type IDs are pinned
in [DeviceBuddy](https://github.com/ulao/DeviceBuddy/blob/ebebde02951e61784d5d69d52e54f45d07fdb6ca/bliss_box_api.js),
and the keypad positions follow the version 3/4 section of
[Ulao's mapping table](https://docs.google.com/spreadsheets/d/1Bk3j5kaKfV1tOfzCq3GLKFsff027RdmwOuSfBLM3Ims/edit?usp=sharing).
Mapping a named physical action to the Atari console is a target-specific choice.
`USB` means the same physical player's USB input supplies that missing action.

| Controller | Type | Fire1 | Fire2 | Pause/B&W | Select | Console Reset/Start |
|---|---:|---|---|---|---|---|
| Jaguar | 11 | A: raw7 | B: raw1 | Pause: raw5 | Option: raw4 | USB |
| Coleco | 1 | Left: raw0 | Right: raw1 | USB | USB | USB |
| Coleco SAC | 34 | Yellow: raw0 | Red: raw1 | USB | USB | USB |
| Intellivision | 14 | Bottom left: raw0 | Top: raw1 | USB | USB | USB |
| Atari 5200 | 6 | Top: raw0 | Bottom: raw1 | Pause: raw5 | USB | Start: raw4 |
| Atari keypad | 43 | USB | USB | USB | USB | USB |
| SNES NTT Data | 47 | B: raw0 | A: raw1 | USB | Select: raw4 | Start: raw5 |
| Atari7800 pad (no keypad) | 4 | Left: raw0 | Right: raw1 | USB | USB | USB |

The seven keypad profiles use this independent twelve-bit keypad:

| Raw buttons | Atari keypad positions |
|---|---|
| 8–16 | 1–9 |
| 17 | `*`, Intellivision Clear, or Atari keypad position 10 |
| 18 | `0`, or Atari keypad position 11 |
| 19 | `#`, Intellivision Enter, or Atari keypad position 12 |

Numeric inputs never become console Select, Start, Pause, difficulty switches,
Halt or host core-reset requests. Jaguar C, SAC Purple/Blue, Intellivision's third
action, the Atari 5200 Reset key and unused NTT action/extra keys have no added
Atari action. They do not gain undocumented chords. SAC spinner/rotary support
is not implemented. Missing console and paddle/difficulty/Halt functions remain
available from USB. A released LLAPI-owned action stays released even if the
same USB action is held; USB only fills the functions the profile does not own.

Jaguar, Coleco, SAC and NTT directions use HAT 0–7, including diagonals. Every
other HAT value is neutral. Atari keypad supplies no movement or analog axes;
its same-player USB controller supplies both. Digital profiles retain same-player
USB analog axes. Atari 5200 and Intellivision use the first X/Y bytes, with strict
thresholds `<50` and `>200`; equality is neutral. Those axes also retain all eight
bits after unsigned-to-signed conversion for the core's existing analog paths.

The Atari 5200 orientation and Start/Pause order remain provisional: the global
table and [DeviceBuddy layout](https://github.com/ulao/DeviceBuddy/blob/ebebde02951e61784d5d69d52e54f45d07fdb6ca/controllers/atari5200.layout)
disagree. This implementation uses the same explicit contract selected for the
Jaguar integration; physical captures must settle the installed firmware's
behaviour. The Intellivision disc is reduced to eight digital directions for the
Atari joystick input. No claim is made that this digital input emulates a
sixteen-position Intellivision disc or that the thresholds are calibrated.

Ordinary SNES ID 27, Famicom NTT ID 71 and other existing non-keypad devices retain the
legacy generic gamepad path. They do not inherit an NTT ID 47 keypad. Type 255 is
always invalid. Ambiguous legacy Atari type 0 activates only after an input is
observed and loses that activation on invalidation/reset; it cannot authorize a
later type 255 or steal a USB slot after a disconnect.

## Ports, USB, paddles and the keypad matrix

The former top-level wiring sent P2 through the first physical port's empty
secondary-paddle channel and crossed second-port buttons with analog axes. The
new routing uses physical LLAPI port1 for P1 and port2 for P2, then applies the
existing player swap to the complete joystick/keypad pair.

| Input candidate | Source when present | USB fallback |
|---|---|---|
| 0 | Physical LLAPI port1, first controller/paddle | USB0 |
| 1 | Physical LLAPI port2, first controller/paddle | USB1 |
| 2 | Physical LLAPI port1, second Atari paddle | USB2 |
| 3 | Physical LLAPI port2, second Atari paddle | USB3 |

The existing paddle chooser still assigns inputs by movement. All four paddle
axes/buttons are retained. Type 41 keeps dial/slider offsets of 127; single-dial
types 7/68/61/42 keep their offset of 128. Quadtari's secondary selection still uses
channels2/3. Primary LLAPI keypads do not leak into those secondary players.

Each keypad connects its twelve keys to the four scanned rows and three input
columns of the existing Atari 2600 interface. Held LLAPI keys combine active-low
row signals, independently for each port. The existing PS/2 keypad mapping and
its priority remain intact; keyboard and LLAPI columns combine as pulled-up,
active-low inputs. The existing Atari peripheral-mode switch determines when
those columns are visible to the game.

The original raw Down + Start + button0 OSD shortcut is retained and now requires
a valid report. It is not inferred from numeric keys. USB/menu controls remain
available when a physical controller cannot produce that shortcut. Existing
LLAPI USER_IO ownership and the existing disabled SNAC output path are unchanged.
Unused USER_IO outputs 3/6 are explicitly released instead of left unassigned.

## Complete reports and clock-domain transfer

The legacy driver used to publish identity after byte0 and buttons/axes after
byte12. It now commits identity, buttons and axes together after all 13 bytes.
`LLAPI_VALID` identifies that complete report; `LLAPI_UPDATE` marks publication.
A different identity revokes the old validity while the remainder arrives.
Truncated transfers, communication timeout, reset and OSD disable invalidate the
report. No pin waveform constants, adapter commands or firmware settings change.

Each complete 112-bit record crosses a request/acknowledge mailbox into the core
clock domain before profile decoding or USB composition. A pending invalidation
is delivered before a rapid reconnect. Resets assert together and release through
separate synchronizers. The small MIT mailbox and pin-only simulation peer are
shared with the concurrent Coleco implementation.

The mailbox explicitly preserves raw report registers. Quartus 20 can omit
fanout-free registers from its timing netlist even when `noprune` retains the
physical registers. A preserved destination-clock parity observer consumes every
captured report bit with feedback and an update enable. It does not feed gameplay
or the mailbox handshake. The exact SDC inventory requires this observer, so
currently unused analog bytes have real fanout for the fitted CDC checks.
The new QIP settings preserve mailbox registers and keep register retiming,
duplication and asynchronous pipelining outside this module. The additive SDC
requires exact endpoints and applies an 8 ns physical net bound to 108 nonconstant
payload bits plus validity per port and both handshake directions: 222 net
constraints in total. The four permanently-zero button bits 31:28 need no physical
registers. Existing platform clock groups and core constraints are unchanged.
**These constraints are unverified on a fitted design and are not a physical CDC
pass.** Full-path delay, clock uncertainty, synchronizer setup/hold, operating
corners, net coverage and ordinary full-core timing still require Quartus reports.

## Reproducible verification

With Icarus Verilog and `vvp` installed:

```sh
python3 llapi/tests/run_tests.py --output /tmp/atari-llapi-validation.json
```

Alternatively set `IVERILOG` and `VVP` to their executable paths. The suite checks
36,439 mapping/routing/matrix assertions, including every keypad combination for
every profile, all HAT and X/Y byte values, both players, player swap, Quadtari,
USB ownership, connection-scoped type 0, invalid 255 and all four paddle routes.

The serial test compiles the **literal LLAPI and keypad blocks extracted from
`Atari7800.sv`**, with the actual driver, mailbox and production modules. Its
open-drain peers drive only external pins and confirm outgoing protocol commands.
It covers simultaneous ports, atomic type changes, truncated and unsolicited frames, high invalid
HAT values, OSD flush/reconnect, unsupported identity and timeout while held.
The 112-bit mailbox is also checked with three independent destination-clock
ratios, a stopped destination, rapid invalidation/reconnect and reset.

Before distribution, build this exact branch in Quartus, inspect all timing and
CDC reports, then test the keypad scan, P1/P2/swap, four paddles, analog calibration,
unplug/replug while held, OSD and USB complements on the actual hardware. Record
adapter firmware, physical controller, board variant and RBF hash with results.

## Experimental compilation workflow

The `feature/llapi-controller-profiles` branch has a workflow that runs the
functional regression first, then compiles the explicit `Atari7800` revision
in a digest-pinned Quartus container. To reproduce the compile locally:

```sh
python3 llapi/build_candidate.py --revision Atari7800 --output /tmp/Atari7800-llapi-build
```

Use a new empty output directory and a clean committed source tree. The helper
records the source commit/tree, hashes of all tracked inputs, original compiler
reports, generated build ID, and any newly generated RBF. A fresh RBF is retained
even if compilation or timing later fails; stale or empty files are never accepted.
The workflow uploads this evidence on failure as well as success.

`compile_and_timing_passed` requires a successful compiler result, a fresh RBF
and finite, nonnegative setup, hold, recovery, removal and minimum-pulse-width
slack in every reported row. It does **not** establish full-path CDC acceptance:
`physical_cdc_passed`, `candidate_accepted` and `stable_accepted` remain false
until the separate physical and hardware work is complete. These original
project clock/corner settings do not automatically cover every runtime mode.
The workflow does not publish to Update All or replace a stable core.

The build-evidence regression can be run with:

```sh
python3 -m unittest discover -s llapi/tests -p test_build_gates.py -v
```
