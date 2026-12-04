# Atari7800 LLAPI controller profiles

## Status

This Enhanced 1.2 variant extends the published controller-profile source
`MiSTer-LLAPI/Atari7800_MiSTer` at
`9a233ba0ab9508c7d8611882ab7228f533bd9492`. The seven keypad controller types
below are selected automatically from complete LLAPI status reports. The native
Atari7800 pad (type 4) keeps its two-button/HAT profile, USB console controls and
analog-axis complements, and no keypad. No controller-profile menu is added.
The existing `Port1 Input` / `Port2 Input` options still select the peripheral
emulated for the game: use its existing `Auto` header selection or `Keypad` for
an Atari 2600 keypad game. Detecting a physical keypad does not override the
game's input mode. Native inputs, four-paddle routing and player swap remain.

The previous experimental RBF remains available beside the separately named
`Atari7800_LLAPI12_Experimental_20261204.rbf`. Each exact source commit and
binary has its own functional/compiler/timing receipts. This source does not
claim full physical CDC acceptance or successful hardware/controller tests.
A generated experimental RBF does not turn a failed timing gate into a pass.

## Enhanced LLAPI 1.2 transport

`llapi/rtl/llapi_protocol.sv` is the exact Enhanced 1.2 transport already used by
the native Jaguar/Intellivision/Atari 5200 work. Its SHA-256 is
`e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a`.
The project compiles it and `llapi/rtl/llapi_controller_port.sv`; the previous
`rtl/llapi.sv` is removed from this variant and from the compiled file set.

The shared adapter enables immediate repolling, retains the extended poll ACK
on physical port 1 only, and disables automatic mode writes and the command
interface. No rumble, firmware configuration or new controller command support
is claimed. It exports the complete status report and invalidates ownership on
link faults. The adapter preserves all 24 raw buttons and all 72 raw analog/HAT
bits. It normalizes derived direction buttons using the whole HAT byte: only
0–7 are directions, so malformed values such as 16 and 255 remain neutral.
The canonical transport itself is not patched for this integration.

The transport rejects identities `0x00`, `0xf1`, `0xfe` and `0xff`; these release
LLAPI ownership to USB. In particular, the old ambiguous ID-0 activity fallback
is no longer available on the physical LLAPI link. The eight explicit profiles
below retain their mappings. A partial replacement report keeps the previous
complete snapshot coherent until a full replacement arrives or the receive/link
watchdog expires. It cannot publish a new identity with old button or axis data.
Reset and OSD disable flush the transport and existing CDC mailboxes; reconnect
requires a fresh complete report.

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

Ordinary SNES ID 27, Famicom NTT ID 71 and other accepted non-keypad devices
retain the generic gamepad path. They do not inherit an NTT ID 47 keypad. The
1.2 transport's rejected IDs and USB fallback are described above. The decoder
unit tests preserve the old connection-scoped type-0 checks as coverage of an
unchanged mapping function; physical type-0 reports never acquire ownership.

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

The Enhanced 1.2 engine commits identity, buttons and axes together after all
13 bytes. `LLAPI_VALID` identifies that complete snapshot and is gated by the
link-fault signal; `LLAPI_UPDATE` marks publication or fault notification.
A different identity is exposed only with its complete payload. Until then,
the previous coherent report remains valid within the receive watchdog budget.
Truncated reports eventually expire, release held inputs and restore USB.
Reset and OSD disable invalidate both clock domains immediately.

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
**The existence of these constraints is not a physical CDC pass.** Every build
retains its original fitted inventory and timing reports. Full-path delay, clock
uncertainty, synchronizer setup/hold, operating corners and coverage still need
separate review before the physical CDC/stable gates can pass.

## Reproducible verification

With Icarus Verilog and `vvp` installed:

```sh
python3 llapi/tests/run_tests.py --output /tmp/atari-llapi-validation.json
```

Alternatively set `IVERILOG` and `VVP` to their executable paths. The suite checks
36,439 mapping/routing/matrix assertions, including every keypad combination for
every profile, all HAT and X/Y byte values, both players, player swap, Quadtari,
USB ownership, decoder-only connection-scoped type 0, invalid 255 and all four
paddle routes.

The serial test compiles the **literal LLAPI and keypad blocks extracted from
`Atari7800.sv`**, with the actual driver, mailbox and production modules. Its
open-drain peers drive only external pins and confirm outgoing protocol commands.
It covers simultaneous ports, atomic type changes, truncated and unsolicited frames, high invalid
HAT values, OSD flush/reconnect, unsupported identity and timeout while held.
The 112-bit mailbox is also checked with three independent destination-clock
ratios, a stopped destination, rapid invalidation/reconnect and reset.

The shared `tb_llapi12_port` additionally compiles the production 1.2 engine and
adapter in both ACK configurations (83/82 assertions). It checks all raw button
and analog bits, every valid HAT and invalid 16/255, receive-start noise that
must not accumulate into a false start, immediate repoll, the extended ACK
window, rejected identities, coherent partial frames, watchdogs and recovery.
The functional receipt hashes the engine, adapter and actual call-site source;
the runner checks both the exact engine hash and the project's compiled QIP set.

Before a stable release, build this exact branch in Quartus, inspect all timing
and CDC reports, then test the keypad scan, P1/P2/swap, four paddles, analog calibration,
unplug/replug while held, OSD and USB complements on the actual hardware. Record
adapter firmware, physical controller, board variant and RBF hash with results.

## Experimental compilation workflow

The `feature/llapi12-controller-profiles` branch has a workflow that runs the
functional regression first, then compiles the explicit `Atari7800` revision
in a digest-pinned Quartus container. To reproduce the compile locally:

```sh
python3 llapi/build_candidate.py --revision Atari7800 --output /tmp/Atari7800-llapi-build
```

Use a new empty output directory and a clean committed source tree. The helper
records `driver_version: "1.2"`, the canonical driver path/hash, the source
commit/tree, hashes of all tracked inputs, original compiler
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
