# Open questions: what an SL 3 still has to answer

The driver has been tested on one SL 3 (firmware 2.31, then 2.50). Much of what it relies on was read from Rane's
driver and firmware, or inferred from them. This document lists every fact that is still open, one row per
question, with how a run answers it. It is the specification of the community test kit
(`docs/COMMUNITY-TESTING.md`): the kit is built from this table.

- **IDs** are `AREA-NN`. An ID is stable: a new question takes the next free number in its area, and an
  answered question keeps its ID, moves to "Answered" below, and its answer goes where "Used in" says.
- **Current belief** keeps the docs' evidence tags: [read] (from Rane's binaries or the firmware),
  [inferred], [measured] (on a box), [reported] (by a user, with the issue), [unknown].
- **Used in** gives each place, `file:line`, where the answer would change the code or a doc.
- **Kit step** names the steps of the community test kit (`tools/kit/sl3kit.sh`) that answer it. Its
  results file has one line per step, with the step, the question IDs and what was seen, and its
  configuration line has the driver's version.
- **How a run answers it** starts with one of:
  - `auto:` a run measures it with no help;
  - `guided:` the tester does one simple thing, or answers one question, and the run records the evidence;
  - `special (…):` it needs a setup most testers don't have: a USB 1.1 hub, a loopback cable, an Intel Mac,
    a firmware update, or a box on firmware 2.31. A firmware update is never asked of a tester, and is done
    only by the maintainers, as an approved step;
  - `unsafe:` it needs a box with no firmware (an interrupted update) or Rane's loader running on one. It is
    never asked of a tester, and stays open;
  - `none:` no tester's run can answer it: static analysis, or a maintainer's own build or tools.

## USB: the link and the identity

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| USB-01 | How does a box with no firmware (boot byte `C0`, after a failed update) enumerate: `1CC5:0001`, bcdDevice `0000`, no strings, the FX2's default single interface? | As the FX2's default device [inferred: FX2 behaviour and the EEPROM header; not observed] | `docs/SL3-COMMANDS.md:264-269`, `docs/SL3-COMMANDS.md:378`, `docs/SL3-AUDIO-ENGINE.md:368`, `docs/SL3-AUDIO-ENGINE.md:854`, `AGENTS.md:76`, `plugin/SL3Device.m:1849`, `tools/validate.sh:31`, `tools/hwtest.sh:135` | unsafe: it needs a box left with no firmware | — |
| USB-02 | What does `0x0a` answer: 0 unconfigured, 1 full speed, 2 high speed? And at full speed (a USB 1.1 hub), does the box offer only its HID interface, with no audio? | The values [read: the firmware]; 2 at high speed [measured: one box]; HID only at full speed [read] | `docs/SL3-COMMANDS.md:346`, `plugin/SL3Device.m:709`, `tools/sl3panel.m:99` | auto: `sl3panel`'s "USB Link" against the speed the Mac's USB registry gives. special (USB 1.1 hub), optional: the same through such a hub | `auto.usb`; the USB 1.1 hub isn't asked |
| USB-03 | Is the box's USB identity the same on every SL 3: product `SL 3`, `1CC5:0001`, bcdDevice `0x0000` when running, serial string `SL3.01.00`? | Yes [read: the firmware's descriptors; measured: one box] | `docs/SL3-COMMANDS.md:345`, `AGENTS.md:75`, `plugin/SL3Device.m:711` | auto: the USB registry. The serial is recorded only as "`SL3.01.00`" or "other", never its value | `auto.usb` |

## BOX: what the box does and reports

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| BOX-01 | Is input PD4 low exactly when the box's power supply is plugged in, so "Ext. Power" reads 1 then, and the box powers up with Aux on USB and Left and Right on thru (and every deck on USB without it)? | The routing by PD4 [read: `0x2274`, table `0x242C`]; PD4 low = external power [inferred from the read: the flag keeps the audio side powered through suspend, `0x052E`, `0x1BA1`; the board's wiring not seen]; one box powered up the external-power way [reported: #2, power source not stated] | `docs/SL3-COMMANDS.md:169`, `docs/SL3-COMMANDS.md:183-195`, `docs/SL3-AUDIO-ENGINE.md:375-379`, `plugin/SL3Device.m:2423-2425`, `tools/sl3panel.m:109` | guided: "is the SL 3's power supply plugged in?"; `sl3panel`'s "Ext. Power". The routing at power-up isn't asked: the driver routes the box as soon as it is open | `auto.status`, `guided.power` |
| BOX-02 | What rate does the box come up at: 44.1 kHz, as the firmware sets it, or the last one set? | 44.1 kHz [read: `0x2259`]; one box on 2.50 read 48 kHz before any `0x31` [reported: #2] | `docs/SL3-COMMANDS.md:95`, `docs/SL3-COMMANDS.md:179`, `docs/SL3-AUDIO-ENGINE.md:855-859`, `AGENTS.md:80-82`, `plugin/SL3Device.m:2449` | none: the driver sets the rate at every connect, before anything else can read it; a maintainer's build that reads `0x30` first. No behaviour depends on it | — |
| BOX-03 | Are the six overload flags the six inputs, in channel order? | Probably [inferred]; flag 3 is the Left deck's left input [measured: one box] | `docs/SL3-COMMANDS.md:143`, `docs/SL3-COMMANDS.md:414-415`, `docs/SL3-AUDIO-ENGINE.md:862-864`, `tools/sl3panel.m:108` | special (loopback cable): a deck's output looped to its input, with that deck on thru, sets the flag of the input looped; one input at a time | — (not in the kit) |
| BOX-04 | With the audio side unpowered (PD1 low: no host, or unconfigured), is every deck on analogue thru? | Yes [inferred, consistent with the OpenSL3 project's probing] | `docs/SL3-COMMANDS.md:211-215` | none: it is the state with no driver; a tester's run has the driver loaded | — |
| BOX-05 | Do the right-hand channels (2, 4, 6) carry audio both ways, as the left ones do? | Yes [inferred: one routing for each deck's pair; only the left ones measured, with a loopback cable] | `docs/SL3-AUDIO-ENGINE.md:853-854`, `AGENTS.md:65-66` | special (loopback cable): the cable on each deck's Out R to In R. The kit's tone plays on both channels of a pair, so a tester's ear can't tell the right one alone | — (not in the kit) |

## CTL: the control bytes

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| CTL-01 | What are control bytes 4–7 of each deck's block (two 0–127 values at 96, two flags at 0)? | Passed to the DSP only, meaning [unknown]; one may be a level | `docs/SL3-COMMANDS.md:165-168`, `docs/SL3-COMMANDS.md:365-366`, `docs/SL3-AUDIO-ENGINE.md:860-861` | none: the DSP program isn't decoded; a maintainer's experiment | — |

## HID: the command protocol

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| HID-01 | Does Rane's kext never send `0x37`, and does Sl3Api send it only when Serato calls `sl3_driver_timer`? | Yes [read: Rane's kext and Sl3Api, medium confidence] | `docs/SL3-COMMANDS.md:300`, `docs/SL3-COMMANDS.md:307`, `docs/SL3-COMMANDS.md:359`, `tools/Sl3Api.m:575` | none: static analysis. The box ignores `0x37` either way (answered below) | — |

## FMT: the sample format

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| FMT-01 | Is there any byte of a capture frame that is constant, that a check could rely on? | No [read: the slot has no padding, medium confidence] | `docs/SL3-COMMANDS.md:371-372` | none: an analysis of a capture by the maintainers | — |

## FW: firmware and the firmware tools

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| FW-01 | What firmware do boxes in the field run: 2.31, 2.50, others? | 2.31 [measured: one box] and 2.50 [read: Rane's last driver]; others [unknown] | `AGENTS.md:67-69`, `docs/SL3-COMMANDS.md:387` | auto: `sl3panel`'s "Firmware Ver" | `auto.status` |
| FW-02 | Does `sl3flash` restore a box with no firmware (Rane's bootstrap loaded into RAM, then the image written)? | Yes [inferred: Rane's updater's sequence, read; untested] | `docs/SL3-AUDIO-ENGINE.md:865-868`, `tools/firmware/README.md:62-63`, `AGENTS.md:46` | unsafe: it needs a box with no firmware | — (never in the kit) |
| FW-03 | Do `Installer/Firmware-SL3.command` and the control panel's "Update Firmware…" and "Restore Firmware…" update a box end to end? | Yes [inferred: they run `sl3flash --update`, which updated a box from 2.31 to 2.50, measured] | `docs/SL3-AUDIO-ENGINE.md:866-868` | special (firmware update): the maintainers only, on a box running 2.31 | — (never in the kit) |
| FW-04 | Does Rane's kext treat a box on the FX2's default descriptors as its "C0 mode"? | Yes [inferred: its check is for the missing vendor interface] | `docs/SL3-COMMANDS.md:322` | none: static analysis; Rane's kext doesn't load on this Mac | — |
| FW-05 | Is the box's DSP a Freescale DSP56300-family part on I2C at `0x5C`? | Yes [inferred: the address and the boot data's instruction words] | `docs/SL3-COMMANDS.md:39-42` | none: the chip's marking means opening the box, which isn't asked | — |

## LDR: a second box, or Rane's loader

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| LDR-01 | With a second SL 3 attached in its bootloader, does the working one still stream, and get thru and the rate at connect? | Yes [read: the gates test the open box since bug catalogue entry 33] | `docs/SL3-AUDIO-ENGINE.md:745-754` | unsafe: the second box must have no firmware | — (never in the kit) |
| LDR-02 | Does the driver send Rane's loader only `0x01` and `0x0a` at connect, and never route it? | Yes [read: catalogue entries 34 and 35] | `docs/SL3-AUDIO-ENGINE.md:756-763`, `plugin/SL3Device.m:2016-2020` | unsafe: it needs the loader running on a box with no firmware | — (never in the kit) |
| LDR-03 | Does `make hwtest` stop early, saying why, for a box with no firmware or on the loader? | Yes [read] | `tools/hwtest.sh:79`, `tools/hwtest.sh:213-216`, `tools/hwtest.sh:247` | unsafe: as LDR-01 and LDR-02 | — (never in the kit) |

## SERATO: Serato DJ Pro 2.5.5

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| SERATO-01 | What makes one capture millisecond go missing now and then with Serato DJ Pro 2.5.5? | [unknown]; not HID traffic [measured]; two capture completions out of order would show as this [inferred, not followed] | `docs/SL3-AUDIO-ENGINE.md:869-873` | guided: Serato playing for a while; the driver's log of capture gaps over the run | `guided.serato` |

## ENG: the audio engine

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| ENG-01 | What caused the two glitchy runs? | [unknown]; not reproduced | `docs/SL3-AUDIO-ENGINE.md:852` | special (loopback cable): hwtest's glitch tests on many setups, each with its configuration; the kit has no loopback step | — (not in the kit) |
| ENG-02 | After a slow DSP boot at connect (firmware 2.31), does the settle check put back the routing and the rate? | Yes [read; measured after a Mac sleep, not at connect] | `docs/SL3-AUDIO-ENGINE.md:853`, `plugin/SL3Device.m:2405` | special (firmware 2.31): the driver's "had lost the decks' routing: put back" line after a connect | — (not in the kit) |
| ENG-03 | Would shorter transfers or a smaller write guard save up to ~1 ms of output latency? | Possibly [inferred]; untested | `docs/SL3-AUDIO-ENGINE.md:874-875` | none: a maintainer's build | — |
| ENG-04 | Is a playback transaction list fatal only when 192 bytes or more lie before a page boundary? | [inferred: every build checked]; moot, as no list crosses a page now | `docs/SL3-AUDIO-ENGINE.md:716` | none | — |

## SYS: the Mac

| ID | Question | Current belief | Used in | How a run answers it | Kit step |
|---|---|---|---|---|---|
| SYS-01 | Does the driver work on other Macs, macOS versions (12 and later), USB ports and hubs than the setups tested? | Yes [inferred] | `README.md:25`, `Installer/package/Distribution.xml:11-13` | auto: every run records the Mac, macOS, the link and the hub depth with its results | `auto.mac`, `auto.stream`, `guided.tone`; every record has the configuration |
| SYS-02 | Does the driver work on an Intel Mac? | Yes [inferred: every binary has an Intel slice, built for macOS 12; Sl3Api's measured under Rosetta] | `README.md:11`, `Makefile:2`, `docs/RELEASING.md:56` | special (Intel Mac): a whole run | `special.intel` (the whole run) |
| SYS-03 | Does each macOS load the driver in a host process of its own ("Core Audio Driver (SL3Device.driver)")? | Yes on macOS 27 [measured]; older macOS [unknown] | `tools/latency/driver-host.sh:6-10` | auto: whether that process exists, with the macOS version | `auto.host` |
| SYS-04 | Does the installer show its title in the Mac's language (Spanish or English)? | Yes [inferred: Installer uses the lookup measured with `installer -pkginfo`] | `docs/LOCALISATION.md:22-29` | guided: "was the installer's window in your Mac's language?" | `guided.installer` |

## Answered

Kept for their IDs and where the answer is recorded:

- Each deck's thru is its output-source control byte, 8, 14 or 20, 1 = USB audio, 0 = thru (`AGENTS.md:72-73`;
  also reported by an SL 3 user, #2).
- The channels: 1-2 Aux, 3-4 Left, 5-6 Right, on the left channel of each pair (`AGENTS.md:65-66`).
- The box doesn't check the `0x37` heartbeat (`AGENTS.md:77-78`).
- The power-up routing by PD4, from the firmware (`docs/SL3-COMMANDS.md:183-195`); BOX-01 asks that PD4 is the
  power supply.
- Rane's header's check value is the payload's CRC-32 (`docs/SL3-COMMANDS.md:260-263`).
- Odd-length capture packets: none on the SL 3 (`docs/SL3-AUDIO-ENGINE.md:700-701`).
- The 1 s thru wait holds with Serato DJ Pro 2.5.5 on an SL 3: no thru restore while it ran, one after it quit
  (the 1.4.3 validation run, 2026-12-04, PR #34).

## Counts

| Area | Rows | auto | guided | special | unsafe | none |
|---|---|---|---|---|---|---|
| USB | 3 | 2 | 0 | 0 | 1 | 0 |
| BOX | 5 | 0 | 1 | 2 | 0 | 2 |
| CTL | 1 | 0 | 0 | 0 | 0 | 1 |
| HID | 1 | 0 | 0 | 0 | 0 | 1 |
| FMT | 1 | 0 | 0 | 0 | 0 | 1 |
| FW | 5 | 1 | 0 | 1 | 1 | 2 |
| LDR | 3 | 0 | 0 | 0 | 3 | 0 |
| SERATO | 1 | 0 | 1 | 0 | 0 | 0 |
| ENG | 4 | 0 | 0 | 2 | 0 | 2 |
| SYS | 4 | 2 | 1 | 1 | 0 | 0 |
| **All** | **28** | **5** | **3** | **6** | **5** | **9** |

A row is counted by the first way its answer column gives. USB-02 also has an optional special step (a USB 1.1
hub).
