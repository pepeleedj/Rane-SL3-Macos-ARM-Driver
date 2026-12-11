# Changelog

All notable changes to the Rane SL3 macOS ARM Driver project are documented in this file.

## [Unreleased]

### Changed
- `make package` (check-package, check 5) fails on a script with a single quote in the word of a `${NAME:-word}` expansion (any of `-`, `=`, `?` and `+`, with or without the colon) outside a double-quoted part of it: macOS's bash 3.2 reads it as an opening quote, and the script can still parse, as something else.
- `restartcheck.sh` and `dptest.sh` take the loopback as `SL_LOOP_OUT` and `SL_LOOP_IN`, the output played into and the input it comes back on, each alone; `SL_LOOP_CH` still sets both.
- `sl3panel status` gives the box's "Serial Number" (its USB serial string, the same on every SL 3), as the SL 2's panel does.
- `make hwtest` records its results under the names the four Rane drivers share, listed in `tools/hwtest-tests.txt`; `check-package.sh` (check 11) fails if hwtest records a name the list doesn't have. Results from before this change used these names:
  - "Sl3Api, arm64" → "Api framework, arm64" (Sl3Api in the detail)
  - "Sl3Api, x86_64 (Rosetta)" → "Api framework, x86_64 (Rosetta)" (Sl3Api in the detail)
  - "sample rate 48000 -> 44100 -> 48000" (or from 44100) → "sample rate" (the rates in the detail)
  - "LINE/PHONO switches reported" → "input switches reported" (the LINE/PHONO switches in the detail)
  - "thru and rate after the Mac sleeps" → "after the Mac sleeps"
  - "volume and mute survive a replug" → "settings survive a replug"
  - "check with the box unplugged" → "check while unplugged"
  - "the other sample rate" is gone: hwtest runs the tests that depend on the rate at each rate
- `tools/hwtest.sh` has a device block, between two `# ====` rules at its top, as `tools/validate.sh` has: the SL 3's names, USB IDs, channel and deck counts, its three LINE/PHONO switches, the times its header gives, and its phono sensitivity test, with hooks for a device's own tests.
- `tools/hwtest.sh`'s progress labels take their times from the device block (`T_RESTARTS` and the rest, with where each was measured), and say "(not yet timed)" where a key is empty; every SL 3 time is empty until its next run with this hwtest.
- `make hwtest` tests every rate by itself: it sets each of the box's rates in turn and runs the tests that depend on the rate at each (restarts, stale audio at stream start, the glitch tests, IO buffer sizes, and in a debug build the capture packet sizes, the early capture read and the fault hooks), each result's detail starting with its rate, then puts back the rate it found. `make validate` no longer runs a second debug hwtest at the other rate, nor `restartcheck.sh` as an extra check.
- `make hwtest` streams the driver's log to a file for its whole run, synced to disk every second, and its checks read the driver's lines from there, so a crash can't take the last lines; under `make validate` it reads validate's stream instead of starting a second. The driver's log lines the checks look for are declared once, as `LOG_*` keys in hwtest's device block, which validate reads; one a driver doesn't log is reported "not checked".
- `make hwtest` passes its loopback to `restartcheck.sh` and `dptest.sh` as `SL_LOOP_OUT` and `SL_LOOP_IN`.
- `tools/hwtest.sh --help` prints what it tests and how, from its header.
- `make hwtest` checks the channels CoreAudio publishes for the box, 6 in and 6 out, and that a capture stream delivers 6 ("channels", with `devprobe` and `chrec`, as the SL 4's).
- `make hwtest` runs `tools/latency/stopstress.sh` itself, in a debug build, with or without the loopback cable ("stops under stress"); `make validate` no longer runs it as an extra check.
- `make hwtest`, while the box is unplugged in the idle replug, checks that `sl3flash --check` finds no SL 3 ("check while unplugged"; SKIP with no firmware images installed), only when no Rane device is on USB, by `tools/firmware/rane-attached.sh`; `make validate` no longer runs it as a hook, and `make hwtest` builds `sl3flash` for it.
- `tools/latency/bin/startcheck` takes the output and input channels apart (`startcheck <device> <out-ch> <in-ch> [runs]`, the Sixty-series' form), and `make hwtest` gives it the loop's output and input; on the SL 3 they are the same channel.
- `make hwtest`, in step 1, checks that the box runs the firmware `sl3flash` would write ("firmware is the one the flasher would write": `sl3flash --check`, which only reads the box, has nothing to do; SKIP with no firmware images installed, or where the box runs newer firmware than the image); `make validate` no longer runs it as an extra check.
- `make hwtest` runs `tools/latency/ratechange-thru.sh` itself ("thru held across a rate change"); `make validate` no longer runs it as an extra check, and runs none for the SL 3.
- `make hwtest`, on a device without analogue thru (NDECKS_THRU=0), skips "thru held across a stream restart" and leaves thru out of the sleep and replug checks, so the Sixty-series can share it.
- `make hwtest` switches the three decks to USB audio and back to analogue thru with `sl3panel usb` and `sl3panel thru`, the status following each way ("thru switching", from the SL 4).
- `make hwtest --loopback` streams with `sl3panel stream` as the test kit does, the looped-back deck's input carrying its quiet tone every second, and no input NaN ("input peaks", from the SL 4).
- `tools/hwtest.sh`'s body (all but its device block) is the same in the four Rane drivers: `tools/shared.txt` lists it, with the names its device block sets, and `tools/hwtest-tests.txt`, so `check-package.sh` (check 16) fails on a mismatch. Its header names when the steps at the box come in one line, "not yet timed on this model" where the device block has no times, and check 11 asks for that one line.

### Fixed
- The test kit's Serato step found Serato DJ Pro 2.5.5 only under the name "Serato DJ Pro.app", so it skipped a renamed copy; it now finds every copy by its bundle ID, names the 2.5.5 copy in its prompt, and says which versions it found when there is none. The diagnostic lists every copy, with its version (from the SL 2's 398e4b8).

## [1.4.4] — 2026-12-09

### Added
- `tools/shared.txt` lists the files the four Rane drivers share (the shared texts and scripts, the Spanish wrappers, the language snippet, and validate's, the test kit's and the diagnostic's bodies outside their device blocks) with their md5s, and the names each device block must set; `make package` fails when one doesn't match (check-package's check 16).
- The community test kit, in the download: `Test-Kit.command` (in Spanish, `Español/Pruebas.command`) checks the driver on a tester's SL 3 (automatic checks, then a few short questions; how long it takes is not yet timed on this model) and writes one results zip to attach to an "SL 3 test report" issue, with the diagnostic in it; `Diagnostic-Capture.command` (English only) writes one plain-text diagnostic for a Bug report, also before installing. Neither keeps names, serial numbers or personal files, or writes to the box (`docs/COMMUNITY-TESTING.md`, `docs/OPEN-QUESTIONS.md`).
- `sl3panel stream [seconds] [aux|left|right]` plays silence or a quiet tone through the driver, showing each input's level every second.
- `CONTRIBUTING.md`: how to set up, build, install a development build, read the log, test with and without a box, and send a pull request, shared with the other Rane drivers but for its per-device lines. `AGENTS.md` keeps the rules and what's known about the box, and `docs/PHRASES.md` the wording every text shares (`check-package.sh` check 15 fails on a retired phrase). The README points to it.

### Changed
- The download is one folder, `Rane-SL3-Installer`, English first: `README.txt` and the commands `Install`, `Uninstall`, `Control-Panel`, `Update-Firmware`, `Test-Kit` and `Diagnostic-Capture.command` at the top, and in `Español/` the Spanish instructions (`LEEME.txt`) and the Spanish commands (`Instalar`, `Desinstalar`, `Panel-de-Control`, `Actualizar-Firmware`, `Pruebas`), each of which runs its English twin in Spanish. Each set of instructions opens with which one to run. The commands speak the language of their folder, not the Mac's; the installer still follows the Mac's language. `check-package.sh` checks the layout exactly (check 14).
- `README.txt` ("IF MACOS BLOCKS IT"), `LEEME.txt` ("SI MACOS LO BLOQUEA") and the release notes give macOS 15's steps for the first command macOS blocks, as the download isn't signed by Apple: "Done", then "Open Anyway" in System Settings → Privacy & Security, then "Open Anyway" again. macOS 15 dropped right-click → Open, which the instructions gave; it still works on macOS 12 to 14.
- `make validate` (`tools/validate.sh`), which asks for administrator approval once, opens with the setup (the loopback cable and the LEFT (3-4) LINE/PHONO switch) and when you're needed, from a measured run's times, and waits for ENTER; then it checks the setup, from the switch the box reports and the level of a tone through the loopback, and says what to change until it's right. Its steps are lettered phases (`--- Phase M.`), each line with the time it started, and hwtest's are numbered steps on indented dividers (`  == Step N.`), so neither is taken for the other. hwtest says at its start when its steps at the box come (from measured times), with the time on each step's divider.
- Every test run records how long it took, for the times the texts give (`docs/PHRASES.md`, section 2): `make validate` writes `timings.txt` in its run folder (each phase, the steps at the box, the Serato step, the whole run) and ends its summary with them against its device block, with the lines to paste where a time is not yet timed or off by more than a quarter (the steps at the box timed from the first change made there, not from the first prompt, and the whole run without the wait for someone to reach the box, which is shown apart); hwtest writes `hwtest-timings.txt` (each step, test and progress label, and the steps at the box), and its summary lists any test whose label says "(not yet timed)" with the seconds it took; the test kit's results hold `steps.txt` (each step's key, section, status and seconds, the Sixty-series kit's field names) and `timings.txt` (the whole run, the time at the box from the tester's first change to the last step, the first prompt's time and the wait between them, with the Sixty-series kit's names), and its summary a Time line; the diagnostic's report ends with its run time. `tools/timings.sh` reads a run folder, the Sixty-series kit's `results.json`, a tester's results or hwtest's timings and gives each time as the texts would, with its source, and what to change where a text's time is missing or off by more than a quarter.
- `make hwtest ARGS="--loopback"` checks the loopback's gain first (a tone through the cable, on the driver's meters: no cable, or the LEFT (3-4) LINE/PHONO switch on PHONO, fails it), and `tools/hwtest.sh --check-setup` checks only the setup, which `make validate` runs before it installs anything.
- hwtest checks its 1000 status reads after its two replugs, once the steps at the box are over (">>> That's all the steps at the box."), not between the replugs, where the person waited for them.

### Fixed
- `sl3panel` with no SL 3 on USB says "No SL 3 connected." without calling CoreAudio, so it never waits on a slow coreaudiod or adds to its load; the output and exit code are as before (from the SL 2's bf3e6bc).
- Playback: a channel whose data from a client isn't audio (not a number, or beyond +24 dBFS) is silenced for that IO buffer, before the volume and the meters, not clipped to a full-scale buzz; the driver logs one line at stream stop if it muted any. Serato DJ Pro 2.5.5, left running across a rate change, has sent such data (seen on the SL 4). `make mixtest` checks it on the host (from the SL 2's f46a944).
- The install, uninstall and firmware commands, `README.txt`, `LEEME.txt` and the README say to approve it when macOS asks (with your Mac's password or Touch ID), not to type a password: with Touch ID set up for `sudo`, there is no password to type.
- The instructions, the test kit and hwtest give only times measured in real runs: hwtest's progress lines take each test's time from a validation run's driver log ("IO buffer sizes" took 57 s, not "about 2 min"), and the kit, not yet timed on this model, says so instead of "about 10 minutes".
- The Spanish instructions (`Español/LEEME.txt`) and the Spanish messages of the install, uninstall, firmware and control panel commands are written with their accents and ¿.
- Installing and uninstalling restart the Mac's audio with AirPlay's helper, which can otherwise keep it busy and the Mac slow (every app that uses audio, the keyboard and mouse with them) after the audio restarts.
- `Install.command` and `Uninstall.command` no longer stop silently, having done nothing, when run with no terminal type (TERM unset or `dumb`, as under sudo from a script or over ssh): clearing the screen there failed, and the scripts stop at any failure. Every command now carries on if the screen can't be cleared.
- The download's commands and the test kit run macOS's own bash (`/bin/bash`), never the first bash on PATH (Homebrew's bash 5, on some Macs), which `check-package.sh` never parsed or ran them with; and each command's closing "Press ENTER" ends with exit status 0 when there's no input, as when run from a script. Check 13 checks both.
- The test kit's wait for the SL 3 to be connected took up to twice the time its prompt gave, because bash 3.2's `read` returns the same status when its second runs out as at the end of its input; it now counts the seconds gone.

## [1.4.3] — 2026-12-04

### Added
- `make validate` (`tools/validate.sh`): a whole validation pass in one terminal window with one sudo prompt, which asks for the loopback cable (LEFT (3-4) Out L to LEFT (3-4) In L) at the start, before its sudo prompt. It captures the driver's log itself, installs the debug build and then the release package, runs hwtest at both rates and the extra checks (`restartcheck.sh`, `stopstress.sh`, `ratechange-thru.sh`, `sl3flash --check`), checks the installed package against its payload, ends with the steps at the box, and prints one summary to paste. hwtest also checks 1000 status reads after a replug, and runs `sl3flash --check` while the box is unplugged.
- `make flashargstest` checks `sl3flash`'s argument rules on a build that reads no image and touches no device, and `make flashimagetest` checks that `sl3flash --update` refuses an image that isn't Rane's known build. A script that runs `sl3flash` or `sl3dump` for test first checks that no Rane device is attached (`tools/firmware/rane-attached.sh`), and stops if it can't tell.

### Changed
- The version is kept only in `VERSION`: `make install` stamps it into the installed driver's Info.plist, as the package and the control panel build already do, so a release changes only `VERSION` and the CHANGELOG.
- Every buffer the driver and `sl3flash` hand to USB comes from IOUSBHost's `ioDataWithCapacity:`, as Apple recommends, instead of the heap: capture's per stream, the HID interface's for the connection, and `sl3flash`'s for loading Rane's bootstrap. `make check-kernel-buffers` (run by `make plugin`) checks for heap IO buffers, as well as the transaction lists' alignment.
- The SL 3 Control Panel app runs on macOS 12, as the driver does (it needed macOS 13). On macOS 12 its rows and columns are laid out without macOS 13's form styles, and its window can be made larger than the panel.
- The installer and the scripts in the download speak English or Spanish, following the Mac's language (System Settings → General → Language & Region), and the download carries the instructions in English too (`README-INSTRUCTIONS.txt`, beside `LEEME-INSTRUCCIONES.txt`). The scripts keep their names. `make package` checks both languages (`tools/check-package.sh`; `docs/LOCALISATION.md`).
- `sl3flash` asks for a typed "yes" before changing the box (`--yes` skips it; `Firmware-SL3.command` passes it after its own question), writes only Rane's known images and bootstrap unless given `--force`, takes `--check` (`--dry-run` still works), doesn't write older firmware over a newer known build on a box on the bootstrap, and removes a backup it couldn't write, saying why (`sl3dump` too).
- `sl3flash` writes the box only when told to by name: `--update` writes the firmware, and with no action it prints its usage and does nothing. It takes exactly one action (`--update`, `--check` or `--backup-only`), and `--force` and `--yes` go only with an action that can change the box.
- `make hwtest`: the steps at the box come last with no separate gate (the first switch waits up to 15 minutes for someone to come), each prompt leads with its instruction, and a step nobody does is reported as not tested rather than failed. A new test checks that the decks stay on USB audio across a stream stopped and restarted. It stops early for a box with no firmware or running Rane's loader, watches the driver's own host process, and ends with each failure's reason, what wasn't tested and why, and the test configuration. `restartcheck.sh` says "not run" with no box.
- `meters` takes the channel count from the driver's meter data and reports data it can't read as an error instead of silence, and `chrec` keeps up to 32 channels (it kept 8).
- A debug build logs, at each stream stop, whether a transfer still queued after the first abort was queued late or completed late.
- `make package` checks that every CHANGELOG entry is one line, and that every binary in the package is built for both architectures and macOS 12.0 and signed in every slice.

### Fixed
- The Terminal tools in `/usr/local/bin` (`sl3panel`, `sl3dump`, `sl3flash`) are signed in both slices: their x86_64 slice was unsigned (the linker signs only arm64), as in 1.4.2 and earlier.
- When a stream stops, the driver aborts its USB transfers a second time once its own work has finished, so a transfer queued in the moment the stream stopped is never left behind when the audio interfaces are released.
- A second SL 3 attached with no firmware (in its bootloader) no longer stops the working one from streaming, or its thru and rate being set when it connects.
- The driver sends Rane's firmware loader nothing but the two queries that identify it, when the box is running the loader (during a firmware recovery).
- The decks no longer pass thru for a few hundred ms when a client stops and restarts its stream (Serato DJ Pro 2.5.5 does at launch and after a replug): thru at a stop waits 1 s, and a stream starting in that time cancels it. After a replug, the decks' routing goes to the box as soon as it is open and its firmware version read, before the rest of its status.
- `sl3flash` doesn't load Rane's bootstrap into a box with no firmware when the driver isn't there to talk to it (the box was left on the bootstrap until power-cycled), and says whether there is no box, no driver or no answer.
- The docs give the box's power-up routing by power source (every deck on USB audio on USB power alone; Aux on USB and the Left and Right decks on thru on external power), which the engine doc had reversed, and record the rate at power-up as an open question (the firmware sets 44.1 kHz; one user's box read 48 kHz). The driver sets both at connect either way.

## [1.4.2] — 2026-12-03

A fix release, recommended for everyone. The driver hands macOS a small list for each USB audio transfer. If one of those lists happened to straddle a boundary between two pages of memory, macOS could crash (a kernel panic) a few seconds after audio started. Which list straddles a boundary depends on how each build happened to be laid out, so whether a build was affected was down to chance. This was found with the SL 2 driver, which shares this driver's audio engine: one of its test builds crashed every time. No SL 3 release has been seen to crash, but:
- **On Intel Macs,** 1.4.0 and 1.4.1 have a list placed exactly the way that crashed. It isn't known whether macOS on Intel Macs has the same fault.
- **On Apple silicon,** their lists are placed in a way that hasn't crashed.

1.4.2 places every list so that it can't straddle a boundary, and the build checks this.

### Fixed
- No isochronous transaction list crosses a memory page: one that did could panic macOS in Apple's XHCI driver. Each list is a 256-byte block aligned to 256 bytes, which `make plugin` and `make hwtest` check (`tools/check-txlists.sh`). On Intel Macs, 1.4.0 and 1.4.1 have a list placed the way that panicked (whether Intel Macs' XHCI driver has the same fault isn't known); on Apple silicon their lists are placed the way that hasn't.

## [1.4.1] — 2026-12-02

### Fixed
- The installer removes Rane's own SL 3 driver if it is installed (its kext, System Settings pane, settings daemon and preferences), which kept its daemon running against this driver's Sl3Api; and it refuses a macOS older than 12, where the driver can't load.
- `sl3flash` and `sl3dump` report a backup that didn't fully reach the disk as failed, and `sl3flash` no longer writes the box after such a backup; a box already running Rane's firmware loader gets the loader's messages from `sl3flash`.
- No stale audio at stream start: the box sends the end of the previous stream's audio again when capture restarts; the driver discards a stream's first millisecond of capture, and ignores packets that aren't whole frames of a size the box uses, as Rane's driver does.

### Changed
- `make hwtest` checks for stale audio at stream start at both rates (`startcheck`) and fails on a capture packet that isn't live audio; its load test now loads memory as well as the cores (`memload`, which reports the bandwidth it applied).

## [1.4.0] — 2026-11-17

The SL 2 driver's work (pepeleedj/Rane-SL2-Macos-ARM-Driver v1.3.0) ported to the SL 3, and tested on an SL 3 with firmware 2.31 and 2.50 (debug build; the release build's box-only tests and a glitch test too): `make hwtest ARGS="--loopback"` 24 of 24; Serato DJ Pro 2.5.5 with turntables. An 8.5 ms DVS round trip at Serato's 1 ms (48-frame) buffer. What is still open is listed in `docs/SL3-AUDIO-ENGINE.md`.

### Added
- **The SL 2 driver's low-latency engine** in `SL3Device.driver`: deep-scheduled late-write playback, a timeline that follows the box's clock, capture placed on the timeline with gaps filled, the early capture read (adapted to the SL 3's packed 24-bit samples), input health and the input safety offset setting (`sl3panel safety`), stream teardown on the USB queue, and a debug build (`make plugin DEBUG=1`) with test hooks (`sl3dbg`).
- **Output volume and mute**, master and per channel (6), in the driver.
- **Settle check:** thru and the sample rate are set again 2 s after the box is opened and 4 s after the Mac wakes, as firmware 2.31's DSP boot (after configuration and after every USB suspend) puts the decks on USB audio and the rate at 44.1 kHz. Confirmed after a Mac sleep.
- **Routing kept across a replug mid-stream:** the decks come back as they were, so Serato keeps their modes (they came back in THRU, sending timecode to the mixer); thru if no stream restarts within 5 s.
- **SL 3 Control Panel.app** (macOS 13+): each deck's LINE/PHONO switch, thru and phono sensitivity, level meters (with a note to choose the SL 3 as input while nothing streams), overload flags, output volume, sample rate, input safety offset, and the firmware version in red when older than 2.50.
- **Firmware tools** (`tools/firmware/`): `extract-sl3-firmware.py` (from Rane's `RaneSL3_2.0.1f2.pkg`), `sl3flash` (over USB, with a backup first and verification before the EEPROM is marked bootable; used to update an SL 3 from 2.31 to 2.50; it won't write older firmware than the box runs without `--force`, and `--backup-only` saves the EEPROM without writing), and `sl3dump` (EEPROM backup and verify).
- **`Installer/Firmware-SL3.command`**: downloads Rane's own SL 3 driver (2.0.1f2) from the Internet Archive, checks it is the original, and updates the box to firmware 2.50 with `sl3flash`; the control panel's "Update Firmware…" (and "Restore Firmware…" for a box with no firmware) runs it in Terminal.
- **`docs/RELEASING.md`**: how a maintainer cuts a release; the README downloads from the latest release.
- **Tests:** `make hwtest` (the hardware tests in one run), `tools/latency/` (round-trip latency and glitch tests), `sl3apitest` (Sl3Api as Serato DJ Pro 2.5.5 calls it).
- **`make package`**: the installer package and zip built from source, with no Rane binaries.
- **Docs:** `docs/SL3-AUDIO-ENGINE.md` (design, bug catalogue), `docs/SL3-COMMANDS.md` (the box's protocol, from its firmware and Rane's driver), `AGENTS.md`.

### Changed
- `Sl3Api.framework` matches Rane's 2.0.1f2 export for export (handles, return codes, signatures, callbacks from the box's reports).
- `sl3panel` works through the driver, so it works while the driver runs.
- 48 kHz by default (Rane's default, and Serato's for the SL 3); the chosen rate is remembered.
- The reported latency measured on the SL 3 (input device latency 44 frames).
- `sl3panel status` shows the box's own sample rate beside the driver's.
- Device UID `com.rane.sl3.hal.device` (the HAL's saved settings for the old UID don't carry over).
- The early capture read finds arrived frames against a per-position fill template, which audio (even clipped) doesn't match, in place of a single repeated mark byte.
- The box's interfaces are no longer offered to other drivers, and the driver takes the HID interface back if macOS's HID driver holds it (as after a userspace reboot with the box attached).
- The installer's background is the control panel's icon, drawn at build time.

### Removed
- The 0x37 heartbeat: the SL 3's firmware doesn't check it (confirmed on 2.31 and 2.50).
- Rane's "SL 3 Audio Control Panel" System Settings pane from the installer (the app replaces it).
- The OpenSL3 bridge (`sl3bridge`) and its diagnostic tools.

### Fixed
- `docs/PROTOCOL.md`'s errors, in its replacement `docs/SL3-COMMANDS.md`: `0x17` makes the box unbootable (it was listed as a version query); the rate and control bytes reset at power-up.
- The channel order in the instructions: 1–2 Aux, 3–4 Left deck, 5–6 Right deck.
- `install-sl3.sh` installs the driver's `Info.plist` with its binary, so the bundle's version is the installed driver's.
- From a code review (none seen on the hardware): playback switched off again before its buffers are freed at a stop; a box replugged before its removal was handled is closed and reopened; HID reads retry after a refused enqueue and back off after errors; a box reply can't reach the next command after a timeout; the status packet is copied consistently; a stale StopIO from before an unplug can't stop a new stream; a rate change while streaming sends the rate once; Sl3Api doesn't wait 2 s per call with a box with no firmware; one definition of the status packet (`plugin/SL3Status.h`).
- From the SL 2's 1.4.1: a second unplug soon after a replug no longer leaves the decks on thru at the next replug; the settle check keeps a routing a client chose instead of putting every deck back on thru; the box's configuration is reset only when another driver holds its HID interface; boot mode after a removal comes from the open box; `sl3flash` refuses `--dry-run` with `--backup-only`; hwtest reads `SL_LOOP_CH`.

## [1.3.0] - 2026-11-10

- Deep-scheduled playback with late writes from WriteMix, CoreAudio volume and mute controls, hot-plug reconnect (pepelee, with Ben XO). The Stems DSP hooks were removed from the driver afterwards.

## OpenSL3 history

- `sl3rec` reports the dominant frequency of each channel (for example a 1 kHz timecode carrier), to check that input runs at the right rate.
- README: recommend 44.1 kHz in Mixxx (its vinyl control can start at 44.1 kHz while the device runs at 48 kHz); troubleshooting for a stuck AirPlay helper.
- README: install from the release download by moving the driver into place; remove the old driver first when upgrading.

## [1.0.1] - 2026-10-09

- Project renamed to OpenSL3 (previously sl3-bridge).
- Builds target macOS 12 and later. The 1.0.0 release download was built for macOS 27 only.

## [1.0.0] - 2026-10-09

The Core Audio driver (`SL3Device.driver`) is now the way to use the SL3; the bridge is kept and documented in `docs/BRIDGE.md`.

- README rewritten around the driver; bridge documentation moved to `docs/BRIDGE.md`.
- `sl3bridge` sets the box to 44.1 kHz at start, so a box left at 48 kHz (by the Core Audio driver or Rane's driver) no longer runs off speed.
- `SL3Device.driver`: 44.1 and 48 kHz, chosen in Audio MIDI Setup or the app and remembered. The driver now sets the box's rate at every start, so a box left at another rate (for example by Rane's driver) no longer runs off speed.
- `sl3ctl set-rate 44100|48000` sets the box's sample rate (vendor command `0x31`). The rate survives power cycles.
- `SL3Device.driver`: hot-plug. Apps using the SL3 keep the device through an unplug (the decks fall back to thru) and resume when it is plugged in again; when nothing uses it, an unplugged SL3 disappears from Core Audio until it is back.
- `SL3Device.driver`: fixed coreaudiod spinning at high CPU (and Core Audio apps hanging) after a few device start/stop cycles.
- New `sl3plugtest` tool (built by `make device-plugin`): loads the driver outside Core Audio, checks every property and cycles IO start/stop.
- `make device-plugin`: Core Audio driver (`SL3Device.driver`) that makes the SL3 a 6-in/6-out device running on its own clock, with no bridge, BlackHole or resampling. About 18 ms in and 22 ms out plus the app buffer; restarts the USB streams if they stop.
- New test tools: `sl3rec` (input levels, channel correlation, callback timing), `sl3tone` (sine on all outputs), `sl3loop` (round-trip latency through a loopback cable).
- `make probe-plugin`: experimental Core Audio plug-in (`SL3Probe.driver`) that only checks whether a HAL plug-in can open the SL3 through IOUSBHost. It publishes no device.
- Lower default latency: about 24 ms in and 29 ms out, down from 33 and 45.
- New options to tune the ring buffers and USB transfer sizes (`--out-target`, `--cap-pkts`, `--cap-xfers`, `--play-pkts`, `--play-xfers`).
- Status output shows the estimated latency and USB packet rates.
- New `sl3usbtiming` tool compares isochronous capture timing between IOUSBHost and libusb.
- Experimental `sl3bridge-iousbhost` build: same bridge on Apple's IOUSBHost framework instead of libusb (audio streams and control channel), with no libusb dependency. It measures the SL3 and loopback clocks from hardware timestamps and sets the resampling ratios from them, which keeps the output ratio steadier.

## [0.1.0] - 2026-10-09

First release.

- `sl3bridge`: passes all six SL3 inputs and outputs to and from BlackHole 16ch, with clock-drift correction.
- Switches the SL3's decks out of analog thru while running, and back to thru on exit.
- Reconnects automatically if the SL3 is unplugged or loses power.
- Diagnostic tools: `sl3probe`, `sl3play` and `sl3ctl`.
- Protocol notes in `docs/PROTOCOL.md`.
