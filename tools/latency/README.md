# Latency and glitch test tools

These tools measure what a DJ feels: the round trip from a deck input, through the computer, back out to
the deck output, and whether that audio ever breaks up. They come from the SL 2 driver, where they took
the estimated DVS round trip from ~105 ms to 12.2 ms measured at a 128-frame IO buffer and 9.3 ms at a
64-frame one, with no glitches under load. The SL 3 driver shares that engine: on an SL 3 it measures
11.8 ms at a 128-frame IO buffer and 8.5 ms at Serato's 48 frames (48 kHz; see "Expected results" and
`docs/SL3-AUDIO-ENGINE.md`, "Results").

The measurement tools work with any CoreAudio device. `dptest.sh`, `restartcheck.sh` and `logq.sh` take
the device name, the driver's log subsystem and the loopback from environment variables: `SL_LOOP_OUT` and
`SL_LOOP_IN`, the output played into and the input it comes back on, which hwtest sets; or `SL_LOOP_CH`,
one channel for both (default 3). `restartcheck.sh` takes the driver's bundle too (the other tools take the
device name and channels as arguments):

```
SL_DEVICE="SL 3" SL_LOG_SUBSYSTEM=com.rane.sl3 SL_LOOP_CH=3 SL_DRIVER_BUNDLE=SL3Device.driver tools/latency/restartcheck.sh
```

`tools/hwtest.sh` reads `SL_LOOP_CH` too (3, the Left deck's left channel, if unset), so the loopback can
go on any channel, out to in on the same one.

The log lines the scripts look for are the SL 3 driver's (the same as the SL 2 driver's), so they need
adapting for another driver.

## Setup

1. Build the tools: `make latency` (into `tools/latency/bin/`).
2. Connect a **loopback cable** from Left Deck Out L to Left Deck In L: channel 3 on the SL 3 (channels
   1-2 are Aux, 3-4 the Left deck, 5-6 the Right deck). Use nothing else on that output: the tools send
   clicks and a loud tone into it.
3. Set the Left deck's LINE/PHONO switch to **LINE**. A line-level signal into the phono preamp clips,
   and the glitch test then reports a glitch at its first analysed sample.

   The cable can stay in after the tests. With nothing streaming the deck is on analogue thru, which
   makes a loop through the cable; that is harmless, though the box's overload light comes on (overload
   flag 3, the Left deck's left input).
4. Install the driver build under test: `make install` (add `DEBUG=1` for the driver's counters and
   `sl3dbg`), which builds it and runs `sudo tools/install-sl3.sh`. The script replaces the binary inside
   the installed driver, so the release package (`Installer/RaneSL3-macOS-Universal.pkg`) must be
   installed first. Run the script directly for its other options: `--api` also installs a built Sl3Api
   (`make api`), saving the previous one; `--restore-api` puts that back.

## Running everything

`make hwtest` runs the SL 3's hardware tests in one go (`tools/hwtest.sh`) and ends with a PASS / FAIL /
SKIP summary; the full output goes to a log file it names. It runs them in the order that needs the
fewest physical steps:

1. with only the box attached: the driver's status, Sl3Api as Serato DJ Pro 2.5.5 calls it (`sl3apitest`,
   both slices), that the box runs the firmware `sl3flash` would write (`sl3flash --check`, which only
   reads the box), the channels CoreAudio publishes and a capture stream delivers, sample-rate switching,
   every deck between USB audio and thru (`sl3panel usb` and `thru`), the decks held on USB audio across a
   stream restart and across a rate change (`ratechange-thru.sh`), the input safety offset setting, the
   early capture read working, and the phono sensitivity;
2. with `ARGS="--loopback"`, which says the loopback cable is in (the tests play clicks and a loud tone
   into Left Deck Out): the loopback's gain (a tone through the cable, read on the driver's meters: no cable,
   or the LEFT (3-4) LINE/PHONO switch on PHONO, fails it) and the input peaks of `sl3panel stream`; then at
   each of the box's rates, which hwtest sets in turn and puts back after: `restartcheck.sh`, `startcheck`
   (no stale audio at stream start), a 30 s glitch test (with no 0x37 heartbeat sent), IO buffer sizes from
   32 to 512 frames (recording the round trip at each), and with a debug build `dptest.sh`, the capture
   packet sizes, the early capture read under a 20 ms stall and the `sl3dbg` fault hooks (a USB stall,
   errored capture packets); then once the output volume and mute (it puts your volume and mute back
   afterwards) and the level meters. With a debug build, with or without the cable, `stopstress.sh`;
3. steps for someone at the box: flipping each deck's LINE/PHONO switch, sleeping and waking the Mac
   (thru and the rate set again afterwards), and unplugging and replugging while idle (with `sl3flash
   --check` finding no box while it is unplugged) and while a (silent) stream runs. They all come last,
   and the loopback cable can stay in. There is no separate gate: the first step, the AUX (1-2) switch,
   waits up to `HWTEST_GATE_WAIT` (default 900 s) for someone to walk to the box, and if nobody flips it,
   every step at the box is skipped. Each later step waits up to `HWTEST_WAIT` (default 300 s) until it
   sees the change, so nothing needs typing. A step nobody does is reported as SKIP with the reason, not as
   a failure. `ARGS="--no-physical"` skips the steps at the box.
   Each instruction is two lines: the instruction first, `>>> <text>`, then
   `    (waits up to <n> s for the change; <id>)`. It's the format the SL and Sixty test scripts share, so a
   watcher can grep for `>>>`. The prompts name the LINE/PHONO switches as the box labels them: AUX (1-2),
   LEFT (3-4), RIGHT (5-6). The summary at the end gives the counts, each failure with its reason, what
   wasn't tested and why, and the test configuration (box, firmware, rate, link, hubs, build, macOS).

Run it in a Terminal window, so the steps show as they come up. A release build skips the tests that
need the debug build's counters and hooks; run it again with a debug build to cover those.

## Tools

| Tool | What it does | Pass |
|---|---|---|
| `bin/rtlat <device> <out-ch> <in-ch> [clicks] [buffer]` | Round-trip latency. Plays clicks, finds them in the input, and reports the latency the HAL's timestamps don't account for ("hidden") and the estimated DVS round trip | every click found; hidden latency close to the driver's reported total |
| `bin/sinetest <device> <out-ch> <in-ch> <seconds> [buffer]` | Glitch test. Plays a continuous 997 Hz sine and checks every captured sample against the sine recurrence: any dropout, repeat, skip or click breaks it. Analysis starts after the first second | "0 glitches, 0 level drops" |
| `dptest.sh <seconds>` | `sinetest` idle, then under `memload`, plus the driver's counters from its log (debug build) and the load `memload` applied | prints PASS |
| `bin/memload [-t threads] [-m MB-per-thread] [-s seconds]` | A memory-bandwidth load: one thread per core, each copying over buffers far larger than the cache, so the memory system is loaded, not only the cores. At most a quarter of the Mac's memory, and 8 GB, so it never swaps. Runs until stopped (or for the seconds given) and prints the load it applied: "memload: N threads x M MB: X GB/s for S s" | — |
| `stopstress.sh [streams]` | Streams stopped while the early capture read runs: 50 (or the number given) 1 s capture streams, each with a 20 ms USB stall from the debug build's hook just before it ends. Every stream must record, and the driver's host process must survive them all. Debug build only; "not run" (exit 2) on a release build or with no device. hwtest runs it as "stops under stress" | prints PASS |
| `ratechange-thru.sh` | The decks' routing across a sample-rate change mid-stream: a 6 s stream, the rate changed 2 s in, the routing read back throughout must never show thru, and the stream must record to its end; then the rate put back, and thru within 5 s. The driver's log must show the stream restarted, both rate changes, and one thru restore after the stream's last stop. It reads the rate once and puts it back (`SL_PANEL`, `SL_THRU_PATTERN` (an extended regex), `SL_NDECKS`, `SL_RATES`, `SL_LOG_SUBSYSTEM` for another device). hwtest runs it as "thru held across a rate change" | prints PASS |
| `restartcheck.sh` | Three streams in a row: each must start cleanly and find all its clicks, and the driver's host process must survive them (`SL_DRIVER_BUNDLE`, default `SL3Device.driver`). What each stop left behind must pass `tools/stoplog.sh`, the rule `make validate` uses. It reads the rate once, at the start. With no device or no driver host it says "not run" (exit 2) | prints PASS |
| `driver-host.sh <bundle>` | Prints the pid of the process CoreAudio runs a HAL driver in, "Core Audio Driver (<bundle>)", e.g. `driver-host.sh SL3Device.driver`. A crash in the driver restarts that process, not coreaudiod, so the survival checks (`hwtest.sh`, `restartcheck.sh`) watch it. On a macOS that runs no such processes at all, it prints coreaudiod's pid (the driver is hosted there) and says so on stderr. Exits 1 if the driver has no host (it isn't loaded) | a pid |
| `bin/startcheck <device> <out-ch> <in-ch> [runs]` | Stale audio at stream start: a stream that plays a tone on output <out-ch>, then a silent one recorded on input <in-ch> through the loopback; any signal in the silent one is the earlier stream's audio sent again when capture restarted. It fails, saying why, if a channel isn't one of the device's, IO doesn't start, the silent stream records too little, or the tone doesn't reach the input (no loopback between those channels) | "0 of N" |
| `bin/sl3dbg stall <ms> \| errpkts <n>` | Debug build only: test hooks that stall the driver's USB queue or error capture packets on demand. (The input safety offset is a setting in every build: `sl3panel safety <ms>`.) | — |
| `bin/chtone <device> <seconds> <ch...>` | A 440 Hz tone on chosen output channels, the way Audio MIDI Setup's test tone plays it | heard on each channel |
| `bin/chrec <device> <seconds> <out.wav>` | Starts IO from cold and records the input, reporting when signal first appears and any dropouts | no dropouts |
| `envelope.py <wav>` | Peak level of a `chrec` recording in 100 ms windows | — |
| `bin/devprobe <device>` | Dumps the HAL properties that output-device pickers check | — |
| `bin/setrate <device> [rate]` | Prints or sets a device's sample rate | — |
| `bin/volctl <device> [get \| <dB> [channel] \| main <0..1> \| mute \| unmute]` | Prints or sets a device's output volume and mute through the properties Audio MIDI Setup uses: `<dB>` sets the main volume, or with a channel number that channel's; `main` sets the virtual main volume the way the volume keys do. Note that `rtlat` reads quieter clicks one to three frames later (its fixed threshold catches the converters' pre-ringing sooner on a loud click), so compare latency at the same click level | — |
| `bin/meters <device> [seconds]` | Reads the SL 3 driver's level meters (`sl3m`, what the control panel shows) for a while and prints each input and output channel's highest peak in dB. They move only while an app is streaming | — |
| `ratetest.sh <device> <rate> <back>` | Speaks a sentence on the device and switches its rate mid-sentence | speech continues at the right pitch |
| `logq.sh [minutes] [lines]` | The driver's log, with coreaudiod's and Audio MIDI Setup's relevant lines | — |

Also in `tools/`: `install-sl3.sh` installs a driver build and restarts coreaudiod and the processes that
go stale when it restarts; `restart-audio.sh` does the restart alone.

## Expected results

On an SL 3 (firmware 2.31), 128-frame buffer:

- `restartcheck.sh`: three streams, each "DVS round trip est. 11.8 ms (4/4 clicks)" at 48 kHz (12.4 ms at
  44.1 kHz), then PASS.
- `rtlat "SL 3" 3 3 20 48` (Serato's 48 frames at 48 kHz): "DVS round trip est. 8.5 ms".
- `dptest.sh 30` (debug build): "0 glitches" idle and loaded, `memload`'s GB/s for the loaded run, then PASS.
- `DBG capture packet sizes`: 5 and 6 frames at 44.1 kHz; at 48 kHz 6, with about 0.5% of 5s and 7s.

The SL 2 driver (the same engine) at 44.1 kHz, for comparison:

- `restartcheck.sh`: three streams, each "DVS round trip est. 12.2 ms (4/4 clicks)" at a 128-frame
  buffer, then PASS.
- `rtlat "SL 2" 1 1 20 64` (a 64-frame buffer): "DVS round trip est. 9.3 ms".
- `dptest.sh 60` (debug build): "0 glitches" idle and loaded, then PASS.
- The debug build's `DBG dp` counters (`logq.sh`): late 0, unscheduled flat after start-up, enqueue refused
  0, resyncs 0, sent − captured within ±2, rewritten samples 0. Its `DBG early read` lines: completion
  found 0 different, SILENCE (not captured yet) 0, least margin above 0.5 ms.
- `sl3dbg stall 100` during a `sinetest`: one gap, shorter than the stall (the 64 one-millisecond capture
  transfers already queued keep receiving audio, so only the rest is lost: about 40 ms for a 100 ms stall),
  the driver logs "Capture: N ms not captured", and the stream carries on. `sl3dbg stall 20`: no gap (the
  early capture read covers it). `sl3dbg errpkts 20`: a gap of about 3 ms, sent − captured within ±2.

