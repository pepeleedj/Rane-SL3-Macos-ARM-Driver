# SL 3 audio engine: low-latency streaming design, measurements and bug catalogue

This document describes how the SL 3 HAL plug-in (`plugin/SL3Device.m`) moves audio between CoreAudio and the
box, and how it handles the box coming and going and talking to clients (Serato, Rane's control panel). The
driver is the SL 2 driver's engine (pepeleedj/Rane-SL2-Macos-ARM-Driver, `docs/SL2-AUDIO-ENGINE.md` there)
with the SL 3's hardware in its place: the design, the reasoning and the SL 2's bug catalogue apply as they
stand, and this document gives the SL 3's differences and its own catalogue. The SL 3's protocol is in
`docs/SL3-COMMANDS.md`.

> **Fixing a playback or capture bug? Start here.**
> 1. Build and install a debug driver: `make install DEBUG=1`, and the test tools: `make latency`.
> 2. Connect a loopback cable from Left Deck Out L to Left Deck In L (channel 3), with the Left deck's
>    LINE/PHONO switch on **LINE** (`tools/latency/README.md`).
> 3. Run `tools/latency/restartcheck.sh` and `tools/latency/dptest.sh 60`. Both print PASS or FAIL. The driver's
>    counters should read as in [Testing](#testing).
> 4. Reproduce stalls and errors on demand with `tools/latency/bin/sl3dbg` (stall the USB queue, error capture
>    packets), and read the driver's log with `tools/latency/logq.sh`.
> 5. The [bug catalogue](#bug-catalogue) gives each past bug's symptom and regression test; the SL 2's
>    catalogue covers the shared engine.

## Results

Measured on an SL 3 running firmware 2.31, through one USB hub, with a loopback cable from Left Deck Out L
to Left Deck In L (channel 3, line level), debug build, `make hwtest ARGS="--loopback"` (2026-11-17):

| SL 3 | IO buffer | Unreported latency | Est. DVS round trip | Glitches |
|---|---|---|---|---|
| 48 kHz | 32 / 45 / **48** / 64 frames | 3.0 ms | 7.8 / 8.4 / **8.5** / 9.1 ms | — |
| 48 kHz | 128 / 256 / 512 frames | 3.0 ms | 11.8 / 17.2 / 27.8 ms | none in 30 s idle and 30 s with every core busy (`dptest.sh`) |
| 44.1 kHz | 32 / 45 / 48 / 64 frames | 3.1 ms | 8.1 / 8.7 / 8.8 / 9.5 ms | — |
| 44.1 kHz | 128 / 256 / 512 frames | 3.1 ms | 12.4 / 18.3 / 29.9 ms | none in a 10 s check |

48 frames at 48 kHz is Serato's IO buffer for the SL 3, so Serato DJ Pro gets an **8.5 ms** DVS round trip.
The early read's least margin was 1.17 ms at the 1.5 ms input safety offset, through a 20 ms completion
stall. Glitches were seen in two 30 s runs out of about twenty (18 and 101, residuals 0.01–0.19 against a
0.4 tone) while other work ran on the Mac, with every driver counter clean (no late writes, nothing
unscheduled, sent − captured within 2, no early-read differences); they couldn't be reproduced with
every core busy, during a full rebuild, or after click tests, and a later 8-minute hwtest run was clean.
Their cause is open; nothing the driver measures moved.

The box runs with no `0x37` heartbeat: 30 s glitch tests at full level, decks on USB audio throughout.

**Confirmed on the hardware** (one SL 3, 2026-11-17; debug build unless stated):
- **On firmware 2.31**: the round trip at every IO buffer from 32 to 512 frames at both rates, the latency
  to report, the early read's margin, that the box takes predicted OUT packet sizes (sent − captured within
  2), no heartbeat needed, the packet sizes (5/6 frames at 44.1 kHz; 6 at 48 kHz with about 0.5% of 5s and
  7s as the box corrects its clock), the channel order (a loopback on each deck: 1 = Aux L, 3 = Left Deck L,
  5 = Right Deck L, each with an 11.8–11.9 ms round trip at 128 frames and a clean 20 s glitch test).
- Each deck's LINE/PHONO report (`0x38`; the box doesn't debounce, so readings can flicker for ~0.2 s while
  a switch moves), unplug and replug idle and mid-stream (every deck back on thru, volume and mute kept,
  coreaudiod unaffected), every deck switched to USB and back through Sl3Api.
- **The settle check after a Mac sleep**: the USB suspend turned the box's yellow light off, and after the
  wake the driver logged "a deck was on USB audio with nothing streaming: back to thru" and "the box was at
  44100 Hz: set to 48000 Hz", as the 2.31 firmware's DSP boot predicts. `make hwtest` has a step for it
  (skipped while something holds a PreventSystemSleep assertion, as Internet Sharing does).
- **The release build** (`make install`): on firmware 2.50 the box-only tests pass, a 60 s glitch test is
  clean, the round trip at 48 frames / 48 kHz is 8.6 ms (the debug build's), and it logs no `DBG` lines.
- **Firmware 2.50**: the box tested was updated from 2.31 with `sl3flash` (verified against Rane's image,
  phono sensitivities kept). On 2.50 the full `make hwtest ARGS="--loopback"` passes, 24 of 24 (the same
  round trips as on 2.31: 8.5 ms at 48 frames / 48 kHz; the Mac sleep step included), and the `0x39` thru
  report arrives.

**No stale audio at stream start** (entry 30, fixed; an SL 3 on firmware 2.50 through two USB hubs, a Mac
with an Apple M5 Pro (Mac17,9) on macOS 27.0.1, 2026-12-02): before the fix (the 1.4.0 driver), every
silent stream after one that played a tone began with some of it: 10–11 frames in 10 of 10 at 48 kHz,
6–11 frames in 5 of 5 at 44.1 kHz. With the first capture transfer discarded, debug build: `startcheck`
0 of 10 at each rate; 40 two-second streams at each rate all clean, sent − captured max 1–2 frames, no
odd packets; the round trips at every IO buffer size within 0.1 ms of the table above; `make hwtest
ARGS="--loopback --no-physical"` 20 of 20. Release build: the same `hwtest` 14 of 14 (the debug-only
tests skipped), with the same round trips; and the full `make hwtest ARGS="--loopback"`, physical steps
included, 19 of 19 (each deck's LINE/PHONO switch, thru and the rate after a Mac sleep, replugs idle
and mid-stream, volume and mute kept across a replug).

For comparison, the same engine on the SL 2 (loopback Left Deck Out L to In L, line level, 44.1 kHz unless
noted):

- **Unreported latency** is the delay beyond what the HAL's timestamps account for, found by playing clicks
  and locating them in the captured input (`tools/latency/rtlat.c`).
- **Estimated DVS round trip** adds the HAL's own per-cycle gap (safety offsets and IO buffers). It
  approximates input jack → application → output jack, for an application that responds in the same IO cycle.

| SL 2 driver | IO buffer | Unreported latency | Est. DVS round trip | Glitches under load |
|---|---|---|---|---|
| Baseline, before the latency work | 128 frames | 76 ms | ~105 ms | — |
| Deep schedule + early capture read, measured | 128 frames | 2.9 ms | **12.2 ms** | none in 10 min, idle and all cores loaded |
| Deep schedule + early capture read, measured | **64 frames** | 2.9 ms | **9.3 ms** | none in 150 s with six x264 encodes running |
| Deep schedule + early capture read, 48 kHz, release build | 64 / 128 frames | 2.8 ms | **8.9 / 11.6 ms** | none in a 30 s check, idle |
| Deep schedule + early capture read, release build: Serato's 1 ms | **45 frames** | 2.8 ms | **8.3 ms** | none in 60 s idle and 150 s with six x264 encodes |

The two boxes come out within a few tenths of a millisecond of each other: the SL 3's own part of the round
trip (its FIFOs, DSP and converters) is 73–74 frames at either rate.

**Serato's "USB buffer size" is the CoreAudio IO buffer size.** Serato DJ Pro (2.5.5, from its code) turns
the setting into frames, rounded to the device's alignment (Serato's description of the SL 3 gives 48 frames,
at 48 kHz, the only rate it uses for the SL 3), and sets `kAudioDevicePropertyBufferFrameSize` through
PortAudio, restarting its stream. It tells neither Sl3Api nor the box. So it is the "IO buffer" in the tables
here, which counts twice in the round trip; the input safety offset (counted once) is separate from it.

## Background

**The HAL timeline.**
- A HAL plug-in does not push audio on its own schedule. The HAL drives IO and keeps a sample timeline.
- The plug-in's `GetZeroTimeStamp` tells the HAL which host time corresponds to which sample, in periods
  (16384 samples here; `AudioServerPlugIn.h` requires at least 10923).
- The HAL expects successive answers to lie on a straight line. If one falls off it, the HAL logs
  `clockResetReason: TimeStampOutOfLine` and resets its clock, which is an audible gap.
- WriteMix gives the driver output audio for timeline positions; ReadInput asks for input at timeline positions.

**USB.**
- The SL 3 is a USB 2.0 high-speed device with isochronous endpoints: OUT 0x06 (asynchronous) and IN 0x82
  (implicit feedback). Both have `wMaxPacketSize` 126, which is 7 frames of 18 bytes (6 channels of packed
  24-bit samples) per 125 µs microframe; at 44.1 kHz the box sends 5 or 6 frames a microframe, at 48 kHz 6.
  On a full-speed (USB 1.1) link the box offers only its HID interface, and there is no audio.
- The driver uses `IOUSBHostPipe` transaction-list transfers of 8 packets, which is 1 ms each.
- *Implicit feedback* means the box tells the host how many frames to send by how many it sends: OUT
  packet sizes should follow IN packet sizes.

**Completion latency.**
- USB completions are delivered on a dispatch queue in the driver's process. The kernel can hold them before
  any thread is woken: stalls of 5–11 ms about once a minute were measured here, and other projects report
  up to 30 ms under load.
- Real-time scheduling cannot be obtained for those threads from user space. `thread_policy_set` is refused
  on GCD threads with `KERN_POLICY_STATIC`, and joining a CoreAudio workgroup is refused for non-real-time
  threads. Even real-time threads see the same delays, because the delay comes before wake-up.
- Any design that must react to a completion within a few ms will drop out under some conditions.

## Design

### 1. Timeline clock (`clk_*`)

- **The timeline is a line:** sample `g_clk_sample` at host time `g_clk_host`, advancing one sample every
  `g_clk_tpf` host ticks.
  - It starts when streaming starts and never jumps.
  - It is published under a sequence lock, because `GetZeroTimeStamp` reads it on the HAL's IO thread.
    Readers on the IO thread are bounded: after 64 tries they use the last good copy rather than spin.
- **`clk_track` keeps it on the box's clock.** Every 2048 captured frames it re-anchors the line where it is,
  so the line stays continuous. It sets the rate to the box's measured average plus a correction that pulls
  the line onto the box's real captured-frame count over 2 s. (On the SL 2, which runs about −105 ppm
  against nominal 44.1 kHz, the tracker holds the phase error under 2 frames; the SL 3's to be measured.)
- **Times are bus times.**
  - A capture transfer's frame number gives its time on the bus, through a (microframe, host time)
    reference from `currentMicroframeWithTime:`. This is refreshed at most every 0.5 ms and read through a
    bounded sequence lock (`dp_ref_*`; `usb_frame_time` and `dp_frame_at` convert both ways).
  - Completion `timeStamp`s are not used. They record when the stack processed the transfer, which can be
    many ms after the bus.
  - The `frameNumberWithTime:` and microframe counters were checked to agree.

### 2. Capture

- **Placement on the timeline:**
  - The first captured frame goes at the timeline position matching its bus time (`g_cap_base`). Every
    later frame follows it contiguously in the input ring.
  - Capture publishes how far it has written (`g_cap_head`). ReadInput reads the ring at the HAL's input
    sample time, and returns silence for any position capture has not written yet, or wrote so long ago that
    the ring may have wrapped over it. A late capture therefore costs a short gap, never old audio.
- **Frames the host doesn't receive are filled with silence.** The box clocks a frame of audio whether or not
  the host gets it. An errored packet, or USB frames with no capture request queued (see below), are filled
  with silence at the box's measured rate (carrying the fraction of a frame to the next fill) and counted as
  captured. The ring, the clock tracker and the playback steering then all count what the box clocked.
- **A stream's first capture transfer (1 ms) is discarded.** When capture starts (alternate setting 1),
  the box's FX2 commits two IN packets of its buffer's stale contents itself (90 and 108 bytes, 5 and 6
  frames; `docs/SL3-COMMANDS.md`, "Audio streaming"): the end of the previous stream's audio, which
  clients would hear again at the start of the next stream. The driver selects alternate setting 1 at
  every stream start; Rane's kext selects it once, when it loads. On the SL 4, whose FX2 does the same, a
  packet of an odd length or one longer than the transfer asked for (`kIOReturnOverrun`) sometimes
  follows within the same millisecond. The timeline is placed on the first live packet after that, by
  its bus time, so the discard doesn't add latency (measured unchanged on the SL 3 and SL 4). Throughout a
  stream, a packet that isn't whole frames within one frame of the nominal count (5 or 6 at 44.1 kHz,
  5–7 at 48 kHz) is treated as errored and filled with silence at the nominal size (`cap_bytes_live`),
  the frame counts Rane's kext takes as audio; the early reader leaves such a packet to the completion.
  Entry 30 below.
- **Capture survives a long completion stall.** Each of the 64 capture transfers is re-queued from its own
  completion. After a stall longer than 64 ms, the next frame has passed: the request is re-anchored
  `DP_START_LEAD` frames ahead of the bus, and the frames skipped are filled when the next completion
  arrives (logged as "Capture: N ms not captured").
- **ReadInput doesn't wait for completions (the early read).**
  - Completions are delivered late: capture handlers ran at most 1.5 ms after their frame's bus start
    99.99% of the time, but up to 7.6 ms idle, and 12–18 ms with the Mac swapping. An input that
    waited for them would need a safety offset that long, and a longer stall would still leave a gap.
  - The data itself is on time. The controller writes each packet into the transfer's buffer during the
    packet's own microframe: measured, every packet was in memory before its microframe ended, with
    heap and `ioDataWithCapacity:` buffers alike.
  - So ReadInput, on the HAL's real-time IO thread, reads the packets that have arrived since the last
    completion out of the queued buffers and places them in the ring itself (`cap_read_early`), once
    their microframe has been over for one more microframe (a packet can be caught part-written during
    its own).
  - A packet's frame count is only reported with its completion, so each buffer is filled from a template
    before it is queued, and the early reader finds where the written part of a packet ends by counting
    the bytes at the end of its slot that still match the template. Each 24-bit sample slot in the
    template holds `0x7EPPPP` or `0x81PPPP`: the top byte alternates between the ends of the range from
    channel to channel and from frame to frame, and the low 16 bits are the sample's position in the
    buffer plus one. The top bytes stay one step in from full scale, so audio clipped at `0x7FFFFF` or
    `0x800000` doesn't match them. A whole frame of real audio matching it would need all six channels
    at alternating near-full-scale values, at the exact values for that position; silence, ordinary
    audio, clipping and test tones don't come near. (Simulated: silence, a sine, full-scale noise and a
    clipped square wave, 200 000 packets each, gave no miscounts; full-scale noise put 0.3% of packets
    on the off-boundary path.) The SL 2 marks with `0xFF` and counts frames by the pad byte of each
    sample, which is always 0 there; the SL 3's samples are packed in 3 bytes, with no pad.
  - If the written part ends on a frame boundary, that is the frame count. If not (a frame caught
    part-written, or the last frame's last bytes happen to match the template, which takes a channel-6
    sample just short of full scale), the packet is counted from the kernel's `completeCount` if the
    kernel has filled it in, or left to the completion. A packet
    with no frames is left to the completion (missing or errored), as is one the kernel has already marked
    errored in the transaction list, which it updates in our array 0–2 ms after the microframe, or one
    whose `completeCount` disagrees with the template.
  - The early reader starts from the completions' progress (the next USB frame, and the timeline position
    of its first frame) and places frames where the completion will. The completion stays in charge: it
    writes the same frames again and keeps the clock tracking, steering, meters and silence fills. If it
    placed frames differently, the early reader's position for that frame no longer matches and it
    starts again from the completion's.
  - A buffer is tagged with its USB frame while queued and 0 while it is refilled. The early reader checks
    the tag before and after each packet, so a refilled buffer never reaches the ring.
- **The input safety offset is 1.5 ms by default.** Measured on the SL 3 (firmware 2.31): the least margin was
  1.17 ms idle and 0.75 ms over long runs, through a 20 ms completion stall with no gap. The SL 2's figures:
  - On the SL 2, with the early read, the least margin (how far ahead of the read the captured frames
    reached) was the offset less about 0.35 ms idle, and less 0.75–0.9 ms under load. At 1 ms the margin
    under load fell to 0.23 ms; at 1.5 ms it stayed 0.6–0.73 ms (5 min idle, 5 min all cores busy, six
    x264 encodes). The margin depends on the Mac's USB controller and on the settle time, not on the box,
    so the same figure is expected on the SL 3; `DBG early read`'s least margin will show it.
  - It is a setting (`sl3i`, 0.5–20 ms; the SL 3 Control Panel and `sl3panel safety <ms>` set it), kept in
    the plug-in's storage, which the HAL keeps across restarts.
  - The HAL only reads safety offsets when it sets the device up, so the setting changes only with nothing
    streaming. The driver then takes the device out of the device list for half a second, which sets it up
    again (`relist_device`). The value the property reports changes only at that moment, so it is always
    the value the HAL is using.
- **Where the early read doesn't work, the driver says so.**
  - Each stream judges the early read once it has a second of capture and ReadInput has asked for half a
    second of it (`early_read_judge`; an app that only plays doesn't read input, and leaves it unjudged).
    It works if it placed frames and the completions found under 1% of them different. This needs no
    signal at the inputs: silence is all zero bytes, distinct from the marks.
  - If it doesn't work (a USB controller that copies the data in only at completion, or a box that writes
    its packets differently from what the marks expect), the driver logs it and reports it in the status,
    and the SL 3 Control Panel asks for an
    input safety offset of 8 ms, which covers completion delivery. The driver doesn't change the setting by
    itself: applying it takes the device out of the device list for a moment, which apps holding it idle
    (or the system's default output) would see as the device going away. Changing the setting has the next
    stream judge afresh. `sl3dbg noearly 1` *(debug)* switches the early reader off to test this.
- **Input health is reported.** The status (`sl3s`) carries the offset in use, the early read's judgement,
  the IO cycles in which input wasn't captured in time (ReadInput returned silence) since the device was set
  up (the box connected, or the offset changed: dropouts at another offset say nothing about this one),
  and how many USB hubs the box is behind (its ancestors in the I/O Registry that are USB
  devices). The SL 3 Control Panel warns about the first three and shows the hub count. A high-speed hub
  adds no latency that matters here (it forwards packets within microseconds, inside the 125 us
  microframe schedule); the SL 2's figures were measured through two.

### 3. Playback: deep schedule with late writes (`dp_*`)

**The approach.**
- 128 transfers of 1 ms are kept queued ahead, in buffers from `-[IOUSBHostObject ioDataWithCapacity:]`,
  zero-filled when submitted.
- WriteMix writes each sample straight into the queued transfer that will carry it, while that transfer is
  still at least 1 USB frame (1 ms, `DP_WRITE_GUARD_FRAMES`) from starting.
- Completions only queue new transfers at the far end of the schedule. So a stall in completion delivery does
  not interrupt the audio unless it outlasts the queue: about 120 ms at small IO buffers (the 128 ms queued,
  less how far ahead the HAL writes, about two IO buffers plus the safety offset).

**Why late writes work.**
- The controller reads a transfer's buffer when the transfer starts, not when it is submitted. Apple DTS
  describes this as the intended use of the isochronous API (developer forums thread 853369), while noting
  that exactly when a controller reads the buffer is implementation-specific.
- It was verified on the SL 2: 59,473 transfers were written 1–2 frames before their start, with 0 missed,
  and the tone written into them came through continuously. It is the Mac's controller that reads the
  buffer, so the same holds for the SL 3; `dptest.sh`'s `late` and glitch counts confirm it.

**The schedule ring.**
- `g_dp_sched[512]` is indexed by USB frame. For each queued frame it holds the timeline position of its
  first sample, each packet's sample offset, its cumulative sent count and its buffer.
- An entry is published, with its frame number as a sequence-lock tag, only after its enqueue succeeds.
- WriteMix finds a sample's frame by estimating from the **newest published frame** (`g_dp_newest`) and
  stepping. It takes no locks and makes no IOKit calls.

**Timing budget.**
- A schedule's first frame (`dp_anchor`) carries the timeline position `DP_OUT_LATENCY_MS` (1.5 ms) before
  that frame's start. Every sample then plays 1.5 ms after its timeline position.
- The HAL writes each sample `DP_OUT_SAFETY_MS` (2 ms) ahead of "now". Together these 3.5 ms cover the up-to-
  1 ms span of positions within a frame plus the 1 ms guard, leaving 1.5 ms of margin for a late IO thread.

**Packet sizes.**
- Sizes are fixed when a transfer is queued, about 128 ms before it plays, so they cannot be copied from
  capture packets.
- They are predicted from the clock tracker's rate and steered so that the cumulative frames sent through
  each USB frame equal the cumulative frames captured through it (`dp_track_capture`, over about 1 s). The
  captured count includes silence-filled frames (see Capture).
- The SL 2 accepts predicted sizes, and the sent − captured difference stays within ±2 frames. Rane's SL 3
  kext copied each capture packet's size to the next OUT packet; the SL 3 accepts predicted sizes too
  (measured on firmware 2.31 and 2.50: sent − captured within 2, `dptest.sh`).

**Refusals and recovery.**
- A refused enqueue publishes nothing. Its timeline positions move to the next frame, so the audio stays
  continuous, and it is not counted as sent, so the steering makes up the frames the box missed.
- A slot is never lost: after 4 refusals it is retried 2 ms later.
- If the schedule runs dry, it re-anchors 8 frames ahead of the bus (`DP_START_LEAD`). That only happens
  when it reaches less than 4 frames ahead (`DP_DRY_LEAD`), after a stall of nearly the schedule's length.

**Several clients.**
- When a second application plays to the device, the HAL calls WriteMix from more than one IO thread in
  turn. The calls never overlap and never repeat a timeline position: each carries the full mix for its
  stretch.
- So WriteMix overwrites; it does not mix. This was measured on the SL 2 with Serato and a second client
  playing together, and both were heard.

**Stream start and stop.**
- Each stream has a generation number (`g_stream_gen`), bumped when it starts and when it stops. Every USB
  completion and retry carries the generation it was queued in and does nothing once it has moved on, so
  work left over from a stopped stream never touches the next one.
- `dp_stop` switches the schedule off and waits for any WriteMix still inside `dp_write`.
- `usb_release_audio` aborts the pipes, waits for the USB queue (`dispatch_sync`), and aborts them again:
  a handler that checked the generation just before the stop can queue one more transfer after the first
  abort, and nothing can queue one after the wait. It then frees the buffers and pipes **on the USB
  queue**, so no completion handler is still using them, then puts the interfaces back to alternate
  setting 0 and destroys them. The playback and capture buffers come from their interfaces'
  `ioDataWithCapacity:` (`dp_alloc`, `cap_alloc`) and keep them claimed until they are freed; the
  capture buffers are freed only once the early read is out of them (`cap_release`). Every failure path
  of `usb_open_all` uses the same function.

### 4. Reported properties

| Property | Value |
|---|---|
| Output device latency | 1.5 ms |
| Output safety offset | 2 ms |
| Input device latency | 44 frames (measured on the SL 3) |
| Input safety offset | 1.5 ms (the default setting; 8 ms recommended where the early read doesn't work) |
| Output stream latency | 32 frames |
| Input stream latency | 0 |
| Zero-timestamp period | 16384 frames |

The output latency and safety offsets come from the design (the 1 ms transfers and write guard). The input
device latency is the SL 3's own, from `rtlat`: the box adds 73–74 frames beyond the output latency, so with
the output stream's 32 frames the input device reports 44. The total, 142 frames at 44.1 kHz and 148 at
48 kHz, is a few frames over the measured 138–139 and 143–146, on the safe side.

### 4a. Output volume (`vol_*`)

The SL 3 has no known volume control of its own: Rane's software sets no level, and among the control bytes
the box passes to its DSP none is known to be a level (bytes 4 and 6 of each deck's block, 0–127, power-up
value 96, are unidentified; worth testing). So, as on the SL 2, the driver scales the samples itself: a
master **Output Volume** and **Output Mute**, which the menu-bar slider and the volume keys use, and a
**volume for each of the six output channels**, shown per channel in Audio MIDI Setup. All run from −64 to
0 dB, with the bottom silent, on CoreAudio's standard volume curve (`docs/SL2-AUDIO-ENGINE.md`, §4a, in the
SL 2 driver, gives the curve). A channel's gain is the master's times its own; without the master the volume
keys would move only channels 1–2, the Aux deck.

- **Where:** in `ProcessMix`, on the mix of all clients, just before WriteMix. It adds no buffering and moves
  no timing. At 0 dB, unmuted, no sample is touched. A change of level ramps over 5 ms for the full range.
- **Every client follows it, Serato included.** The HAL saves the volume and mute per device and sets them
  again when the device reappears.

### 5. Sample-rate changes

- Rates change through `RequestDeviceConfigurationChange` / `PerformDeviceConfigurationChange`.
- `0x31` from a client over `sl3h` to the other supported rate is routed the same way: the box only gets it
  from Perform, so the HAL's rate and the box's change together.
- The zero-timestamp seed is bumped, so the HAL resyncs.
- **48 kHz by default**, as Rane's driver set it, and the rate Serato DJ Pro 2.5.5's description of the SL 3
  asks for. The chosen rate is kept in the plug-in's storage. The firmware resets the box to 44.1 kHz at
  power-up, though one box on 2.50 read 48 kHz before any `0x31` ("Still open"), so the driver sets the rate
  at every connect, whatever the box comes up at.

### 6. Connect, disconnect and status

- **The device is listed only while a box is attached.** A box with no firmware running keeps the device
  listed, so clients can read `boot_mode` from the status.
- **A box with no firmware** (its EEPROM marked not bootable, after an unfinished firmware update) enumerates
  as the EZ-USB's default device with the same vendor and product IDs, and the same `bcdDevice` (0x0000), as
  the running firmware: the SL 2's test (`bcdDevice` 0x0100 vs 0x0000) can't tell them apart. Only the
  firmware's descriptors carry strings, so the driver treats a box with no product string as having no
  firmware (`svc_has_firmware`) and never opens it. (Inferred from the EZ-USB's behaviour; not observed.)
  Rane's firmware loader (the bootstrap, loaded by `sl3flash` onto such a box) enumerates exactly like the
  firmware and answers `0x01` with 2.25: the driver reports it as boot mode, sends it nothing at connect, and
  won't stream from it.
- **Opening the box at connect**, as on the SL 2: open once and keep it; look again for the HID interface
  every 100 ms for up to a second; retry a refused first open.
- **At connect, with nothing streaming,** the three decks are put on analogue thru, or as before a replug
  mid-stream, and the box is given the driver's rate. (The box powers up with every deck on USB audio on USB
  power alone (input PD4 high), and with the Aux deck on USB audio and the Left and Right decks on thru on
  external power (PD4 low) [read: `0x2274`, table `0x242C`; docs/SL3-COMMANDS.md, "Control bytes"]. One box
  powered up the second way [reported by an SL 3 user, #2]; its power source wasn't stated, but the
  firmware gives that routing only on external power.) The routing goes as soon as the HID pipes are open and the
  firmware version (`0x01`) shows the box isn't running Rane's firmware loader, before the rest of the
  status: the loader enumerates exactly like the firmware, so only its version tells them apart. Then the
  link speed is checked (`0x0a`): at full speed the log says so.
- **Thru at stream stop** waits 1 s (`STOP_WAIT_MS`), and a stream starting within it cancels it, as a
  replug mid-stream waits 5 s for the stream to restart (`RESUME_WAIT_MS`): entry 35.
- **Status.** At open the driver enables the box's unsolicited reports (`0x36`; the box clears this at every
  enumeration and drops reports raised while it is off), then reads the control bytes (`0x32`) and the
  overload flags (`0x35`). The reports keep them current: `0x38` each deck's LINE/PHONO switch (one physical
  switch per deck), `0x39` each deck's output source and the external-power input, `0x34` the six overload
  flags. The `sl3s` status carries them per deck, in the box's order Aux, Left, Right.
- **Unplugging while streaming**, and **StartIO failing without a box**: as on the SL 2.

### 7. The HID path for clients (`sl3h`, `sl3s`, `sl3q`, `sl3m`, `sl3i`)

- **`sl3h`:** writing a 64-byte command sends it to the box and keeps the reply for the calling process; the
  next read returns it once, and a read never sends anything. The driver tags each request with its own
  sequence number and puts the client's tag back in the reply. Every command waits for its reply except
  `0x06`, which gets none; a reply of `0xFF` with the request's tag means the box refused the command. No
  opcode is blocked (Rane's software has no gate either), so EEPROM-writing commands can be sent: see
  `docs/SL3-COMMANDS.md`.
- **`sl3q`:** the box's unsolicited reports (`0x34`, `0x38`, `0x39`) and the driver's own events (`0x4F`:
  sample rate), kept in a ring of 256 with a read position per client process.
- **`sl3s`:** the status: the SL 2's fields (connected, streaming, rate, version, serial, LINE/PHONO and thru
  per deck, frame counts, boot mode, debug build, input health), then the SL 3's: the overload flags, the
  external-power input and the USB state. Fields are only ever added at the end. The serial is the USB serial
  string, `SL3.01.00` on every SL 3 (the box has no per-unit serial).
- **`sl3i`:** the input safety offset setting, in microseconds. Writing it is refused while a stream runs.
- **`sl3m`:** level meters per client process: the peak of each of the 6 inputs as captured and 6 outputs as
  sent (after the volume) since that client's last read.
- **No heartbeat.** The driver doesn't send `0x37`. The OpenSL3 driver sent one every 100 ms, believing the
  box plays USB audio only while it gets one; the firmware has no watchdog or timer that could act on it,
  Rane's kext never sends it, and the same belief proved false on the SL 2. `make hwtest`'s glitch test runs
  with none. It is sent only when a client asks (Serato's hardware check, below).

### 8. Sl3Api (`tools/Sl3Api.m`)

- A replacement for Rane's `Sl3Api.framework` 2.0.1f2, the library Serato DJ Pro 2.5.5, Rane's "SL 3 Audio
  Control Panel" and its `Sl3SettingsService` load. Newer Serato versions don't load it.
- Every exported function matches Rane's (compared with its disassembly) in arguments, results and return
  codes: 0 ok, 1 the reply was for another command, 2 unknown parameter, 4 no box / no driver / no reply,
  8 a handle that isn't open or a bad argument. (Rane's Sl3Api has no separate "not connected" code: the
  SL2Api's 12 doesn't exist here.) Handles are 1, 2, 3… never reused; callbacks are per handle.
- Serato 2.5.5 imports seven: `sl3_open` (once, when it sees the box on USB; it never calls `sl3_close`),
  `sl3_close`, `sl3_driver_timer` (its genuine-hardware check: an 8-byte `0x37` challenge, compared with its
  own computation; it ignores the return code and doesn't retry), `sl3_get_usb_port_status` (it reads only the
  first word), `sl3_get_audio_controls` and `sl3_set_audio_controls` (each deck's output source, one byte at
  offset 14, 20 or 8 for its decks Left, Right, Aux; byte = !thru), and `sl3_set_thrustate_callback`.
- The box's reports are polled from `sl3q` every 15 ms and passed to every open handle's callbacks on Sl3Api's
  own queue: `0x34` overload (6 bytes), `0x38` LINE/PHONO (3), `0x39` output sources (4). Sl3Api notices the
  box coming and going and calls the port-status callback with `{1, 0}` / `{0, 0}`.
- While the box is in the USB registry and the driver is loaded but hasn't opened it yet, a command waits up
  to 2 s for it (SL 2 catalogue entry 43; Serato checks once and doesn't retry).
- `sl3_get_parameter(0)` reads the rate from the box (`0x30`); `sl3_set_parameter(0, rate)` sets it through
  CoreAudio. The buffer-milliseconds calls keep the control panel's latency value and report the driver's real
  output latency plus safety offset.
- Firmware update and `sl3_set_alt_product_id` (`0x1a`, re-enumerate as product ID 0x0003) are deliberately
  not implemented, and `sl3_is_C0_device` stays 0, so the control panel never starts an update.
  `tools/firmware/sl3flash` does that with safeguards.
- Every exported call is logged at debug level:
  `log stream --level debug --predicate 'subsystem == "com.rane.sl3api"'`.
- `sl3apitest` (`make apitest`) loads the framework from Serato's path and checks the seven calls as Serato
  makes them. Run it as `arch -x86_64 ./sl3apitest` (Serato 2.5.5 is Intel-only) as well as natively.
- **Tested with Serato DJ Pro 2.5.5** and three turntables with control vinyl, on an SL 3 with firmware 2.31
  (2026-11-17): the box is recognised with all three decks; the hardware check passes (Serato opens the
  library, checks the port status, sends the challenge, then opens a second handle, registers its thru
  callback and reads each deck's output source); REL and ABS follow the records on every deck; thru per
  deck; the 1 ms USB buffer (48 frames, an 8.5 ms DVS round trip); timecode at −9 to −11 dBFS on every
  input; a replug with Serato open is picked up again with the decks in their mode (§ bug catalogue 13);
  quitting Serato puts every deck back on thru. During one 5-minute session one millisecond of capture was
  missed (filled with silence, one 3-frame input dropout), during a burst of `0x34` overload reports.

## Platform facts worth knowing

- Real-time priority for USB completion threads is not available from user space, and would not help anyway.
- Completion delivery stalls happen about once a minute, of 5–11 ms, and they are worst when the Mac is idle.
- `ioDataWithCapacity:` buffers keep their interface claimed. Release them before the next stream claims it.
- The HAL reads safety offsets only at device setup. Neither `PropertiesChanged` nor a no-op configuration
  change refreshes them; taking the device out of the device list and putting it back does.
- A HAL plug-in can keep settings across restarts in the storage the HAL keeps for it (`WriteToStorage`,
  `CopyFromStorage`).
- An isochronous transfer scheduled 4 frames ahead was refused (`0xe00002ee`) on an M-series Mac. Start 8 ahead.
- Capture completions are stamped about 0.9 ms into their frame (the last packet is microframe 7, at
  0.875 ms), so the stack stamps at the bus. Only delivery to the handler is delayed.
- Isochronous IN data is in the transfer's buffer before its microframe ends, long before the completion,
  with plain heap buffers too: the controller writes straight into them. The kernel also updates the
  transaction list in our own array (`completeCount`, `timeStamp`) before the completion, 0–2 ms after
  the microframe; the completion handler is passed that same array.
- Under a load that makes the Mac swap (six 4K x264 encodes, 48 GB RAM), the HAL reports IO overloads
  at a 64-frame buffer whatever the driver's safety offsets; the driver had every frame ready.
- When a device disappears while a client streams, the HAL sends that client's StopIO afterwards.
- A HAL client's property query can be answered by the HAL from its own model of the device without reaching
  the plug-in (e.g. `OwnedObjects` with a class qualifier).
- After `killall coreaudiod`, some long-running processes keep stale state:
  - QuickLookUIService and AirPlayXPCHelper ignore SIGTERM and need `kill -9`.
  - Control Center drops the device from its menu until it is restarted.

  `tools/install-sl3.sh` handles this.

## Bug catalogue

Each entry: symptom → cause → fix → how to test for it again → commit. Tests marked *(debug)* need a debug
build; *(hook)* uses `tools/latency/bin/sl3dbg`.

**The shared engine.** The SL 2 driver's catalogue (`docs/SL2-AUDIO-ENGINE.md` there, entries 1–44) covers
the engine this driver shares: the timeline, capture, the deep schedule, teardown, connect and status
handling, the passthrough, and the early read. All of it came to the SL 3 in the commit that rebuilt the
driver on that engine; each of its regression tests applies here, with channel 3 for the loopback.

**Before that commit** the SL 3 driver (from the OpenSL3 project) had, among the SL 2 catalogue's bugs: a
shallow playback queue refilled from completions (SL 2 entries 7, 11), timestamps from completion stamps
(15), no write head on the input ring (21), teardown off the USB queue (22–24), no input safety offset
setting or early read (44), and the heartbeat below.

### SL 3

1. **A 0x37 heartbeat every 100 ms, thought to be needed for USB audio.**
   - Cause: the belief, from probing, that a deck plays USB audio only while the host sends `0x37`. The
     firmware has no watchdog or timer; Rane's kext never sends `0x37`. (Decks going silent when a host stops
     is the output-source bytes left on USB with no audio streaming.)
   - Fix: no heartbeat, as on the SL 2 (its entry 29).
   - Test: `make hwtest ARGS="--loopback"`: "glitch test, 30 s, no heartbeat".
   - In the commit that rebuilt the driver.
2. **The SL 2's bootloader test can't tell an SL 3 with no firmware from a running one.**
   - Cause: both enumerate with `bcdDevice` 0x0000 (the SL 2's firmware uses 0x0100).
   - Fix: a box with no product string has no firmware (`svc_has_firmware`); Rane's loader by its version, 2.25.
   - Test: needs a box with no firmware (after an interrupted `sl3flash`): the status says boot mode.
   - In the commit that rebuilt the driver.
3. **The SL 2's early-read marks don't work on the SL 3's samples.**
   - Cause: the SL 2 counts arrived frames by each sample's pad byte, always 0 in its 4-byte samples; the SL 3's
     are packed in 3 bytes.
   - Fix: buffers filled with `0xA5`; a slot still all mark hasn't arrived; the last frame counts once its last
     sample no longer reads as the mark. (Replaced by a position template: 15.)
   - Test: `make hwtest`: "early capture read working", and *(debug)* "early capture read" (a 20 ms stall, no gap).
   - In the commit that rebuilt the driver.
4. **Sl3Api's exports didn't match Rane's.**
   - Cause: written without Rane's framework to compare against: any non-NULL handle accepted and handles
     reused; return codes 1 and 4 missing where Rane's gives them; wrong signatures for
     `sl3_set_alt_product_id` and the firmware calls; a 2 + len byte `0x33`; callbacks from status polling.
   - Fix: every export as Rane's (§8).
   - Test: `sl3apitest`, both slices; Serato DJ Pro 2.5.5 with turntables.
5. **sl3panel took the box from the driver.**
   - Cause: it opened the HID interface itself, which the driver holds whenever it runs.
   - Fix: it goes through `sl3s`, `sl3h` and `sl3i`.
   - Test: `sl3panel` while Serato streams.
6. **The protocol notes listed `0x17` as "probably firmware version".**
   - Cause: a guess from probing. `0x17` marks the EEPROM not bootable.
   - Fix: `docs/SL3-COMMANDS.md`, with every EEPROM-writing command marked; nothing in this project sends
     `0x17` except `sl3flash`.
7. **Rane's firmware loader was reported as running firmware, and sent thru commands at connect.**
   - Cause: boot mode, set from the loader's version, was cleared again after the box was opened; `0x33` at
     connect.
   - Fix: boot mode kept; nothing sent to the loader at connect; no streaming from it.
   - Found by reading the code.
8. **A box that didn't answer `0x01` kept the previous box's version** (so the box back from a flash
   could be taken for the loader, or the loader for the firmware).
   - Fix: the version and USB state are cleared before the box is asked. Found in review. `6134cba`.
9. **An unplug elsewhere cleared the loader's boot mode** (boot mode after a removal came only from boxes
   with no strings).
   - Fix: a removal keeps boot mode if the attached box's version is the loader's. Found in review. `7449d64`.
10. **The early read could take a frame whose last sample was part-written.**
    - Fix: the frame's last byte (its last sample's top byte) decides. Found in review. `0d6cf1b`. (Covered
      by the template since 15: a part-written frame ends off a frame boundary.)
11. **Sl3Api deadlocked if a callback called back into it** (callbacks ran with its lock held).
    - Fix: callbacks are called outside the lock. Found in review. `10edc3d`.
12. **After a Mac sleep the decks were on USB audio and the box at 44.1 kHz** (firmware 2.31's DSP boot).
    - Fix: the settle check, 2 s after connect and 4 s after a wake. Confirmed on the box. `79078e6`.
    - Test: `make hwtest`, "after the Mac sleeps".
13. **After a replug mid-stream, Serato DJ Pro 2.5.5 put every deck in THRU.**
    - Cause: the driver put every deck on thru at connect; Serato, reconnecting by itself, read the output
      sources before restarting its stream and adopted thru (timecode to the mixer).
    - Fix: the routing at an unplug while streaming is restored at connect and at the next stream start
      (box back within 30 s; thru if no stream within 5 s). Confirmed with Serato: the decks stay in REL.
      `5fd6505`.
14. **The status kept a deck's old thru state when a client switched it** (2.31 has no `0x39` report).
    - Fix: the driver's status follows a client's accepted `0x33`. `43bc298`.
15. **The early read's single-byte mark could match real audio.**
    - Cause: a frame was taken as unwritten when all 18 bytes read `0xA5`, and the last frame counted once its
      last byte didn't. A channel-6 sample with top byte `0xA5` (a loud negative sample, about 1 in 256 of
      loud audio) left the packet to the completion; a frame with all six samples at `0xA5A5A5` would have been
      skipped. Found in review, discussing the mark's blind spots.
    - Fix: a per-position template (alternating `0x7E`/`0x81` top bytes, the position in the low 16 bits),
      the written length found where it stops matching, and the kernel's `completeCount` when that falls off
      a frame boundary. The debug log counts both off-boundary outcomes.
    - Test: `make hwtest` *(debug)*: "early capture read", "early capture read working"; the debug log's
      "early read" line shows frames placed early and the off-boundary counts.
16. **macOS's HID driver could take the command interface, leaving the box unusable until a replug.**
    - Cause: interface 3 is HID-class, and the driver configured the box with its interfaces offered for
      matching, so macOS's HID driver (`AppleUserUSBHostHIDDevice`) could take it whenever it got there first,
      as after a userspace reboot with the box attached (matching runs again while coreaudiod is down);
      every open then failed. Once that driver has used the interface, the box can also drop every command
      on a new pipe (its EP1 data toggle left at DATA1 against the pipe's DATA0). Found on the SL 2.
    - Fix: configure with `matchInterfaces:NO`; if the interface is held anyway, set configuration 0 then 1
      (no matching) once per device opened; clear both EP1 pipes' halt on every open, which resets the
      toggles. `DeviceSeize` doesn't help (the HID driver refuses it).
    - Test: a full `make hwtest` (the interfaces now unregistered). The held case: with the driver out of the
      HAL folder and coreaudiod restarted, configure the box from a tool with `matchInterfaces:YES` (the HID
      driver attaches to interface 3), put the driver back: "held by another driver: setting the box's
      configuration again", and the box answers.
17. **Playback could be switched back on after a stop, and its buffers freed under WriteMix.**
    - Cause: `dp_start` (on the USB queue, from the first capture completion) checks the stream generation
      on entry and sets `g_dp_active` a few steps later; a stop that ran `dp_stop` in between was undone,
      and `dp_release` then freed the schedule's buffers while WriteMix could be writing into them. Found
      in a code review.
    - Fix: `usb_release_audio` runs `dp_stop` again inside its block on the USB queue, before `dp_release`;
      the queue is serial, so no `dp_start` can run between the two.
    - Test: `make hwtest` (restarts, rate changes and the mid-stream replug stop streams); the window itself
      is too narrow to hit on purpose.
18. **A replug that arrived before the unplug was handled left the old box's handles open.**
    - Cause: the removal handler can't ask a removed service what it was, so it decided from what was still
      attached: with a box attached again (the hot-plug queue busy with a settle check, a retry or a HID
      timeout while the box was replugged), it closed nothing, and the open device, HID interface and pipes
      were the departed box's. `usb_ensure_hid` took them as open: commands went to dead pipes and streams
      failed until the next unplug. Found in a code review.
    - Fix: the registry entry ID of the device the driver opens is kept (`g_dev_regid`), and the removal
      handler closes everything when that ID is among the removed, then opens the box that is attached.
    - Test: `make hwtest`'s replugs (the usual order); the race needs the queue held busy across a replug.
19. **HID input could stop for good, or spin on the USB queue.**
    - Cause: `hid_read` ignored a refused enqueue (no read was queued again: every command then timed out
      until a replug), and requeued at once after any completion but an abort, so a pipe that kept failing
      (a halted endpoint) looped on the USB queue that also runs the audio completions. Found in a code
      review.
    - Fix: a refused enqueue is retried after 100 ms; after an errored completion the endpoint's halt is
      cleared and the next read waits 10 ms; a retry goes ahead only on the pipe it was for. Each error is
      logged once, not per retry.
    - Test: `make hwtest` (the HID path throughout); the error paths have no fault hook yet.
20. **With a box with no firmware attached, every Sl3Api call waited 2 s.**
    - Cause: Sl3Api waits up to 2 s for the driver to open a box that is in the USB registry, and stopped
      early only when there was no box or no driver. The driver never opens a box with no firmware (it lists
      it in boot mode), so each command from Serato or Rane's control panel blocked 2 s before failing.
      Found in a code review.
    - Fix: the wait also ends when the driver's status says boot mode.
    - Test: needs a box with no firmware (after an interrupted `sl3flash`): Sl3Api calls fail at once.
21. **A rate change while streaming sent the rate to the box twice.**
    - Cause: `if (was_streaming && !usb_open_all()) … else …` ran the else branch (meant for no stream
      running) whenever the restart succeeded, so the rate (`0x31`) went to the box again and clients got a
      second sample-rate event. Found in a code review.
    - Fix: the restart and the no-stream case are separate branches.
    - Test: `make hwtest`, which sets each rate in turn for its rate-dependent tests (one "Sample rate changed"
      per change).
22. **A client could read a status packet mixed from two updates.**
    - Cause: the `'sl3s'` getter filled the live fields under `g_mutex` but copied `g_st` after unlocking,
      and the box's reports updated `g_st` on the USB queue without any lock, so a client could get thru
      flags from two reports, or a half-written serial or version. Found in a code review.
    - Fix: every write of `g_st` and the getter's copy are made under `g_st_lock` (an `os_unfair_lock`,
      held only for the copy, never across a HID command); the getter returns its copy.
    - Test: `make hwtest` (status reads throughout, `sl3apitest`); the tear itself is too narrow to hit.
23. **A reply arriving as a command timed out could be taken by the next command.**
    - Cause: `hid_read` matched a reply (by command and sequence number), then copied it and signalled
      `hid_cmd` as separate steps. If the command timed out between the match and the signal, the signal
      could land after the next command had cleared old signals, and that command returned the stale reply
      and discarded its own. Found in a code review.
    - Fix: the match, copy and signal, and `hid_cmd`'s setting up and giving up of its wait, are made under
      one lock (`g_reply_mtx`); a reply handed over as the wait runs out is taken rather than dropped.
    - Test: `make hwtest` (every command); the window is too narrow to hit on purpose.
24. **A StopIO left over from before an unplug could stop the stream started after the replug.**
    - Cause: the driver counted clients, not which ones; the unplug resets the count, so a StopIO for a
      pre-unplug session arriving after a replug and a new client's StartIO took the count back to zero and
      stopped the new stream (decks to thru). In testing the HAL sent its StopIO at the unplug, so this needs
      one delayed by seconds. Found in a code review.
    - Fix: clients are kept by ID (`g_io_cids`), cleared at an unplug; a StopIO from a client not counted is
      logged and ignored.
    - Test: `make hwtest`, "unplug and replug, mid-stream"; and Serato streaming across a replug.
25. **The status packet was defined four times, and the copies had drifted.**
    - Cause: the driver, Sl3Api, sl3panel and the control panel's header each declared `SL3StatusPacket`;
      Sl3Api's ended in `overload[8]` where the driver has `overload[6]`, `ext_power` and `usb_state`. A
      field added to the driver had to be copied by hand, and a miss misreads the packet silently. Found in
      a code review.
    - Fix: one definition, `plugin/SL3Status.h`, included by all four (the control panel imports it).
    - Test: everything builds; `sl3apitest`, `sl3panel status` and the control panel read the status.
26. **A second unplug soon after a replug could leave the decks on thru at the next replug.**
    - Cause: the fallback a replug schedules (thru if no stream restarts within 5 s) was matched by
      `g_resume_window`, which moved on only at a mid-stream unplug. Unplugged again within those 5 s, the
      box was away when the fallback fired: it cleared the remembered routing, and the next replug put every
      deck on thru, which Serato adopts. Seen on an SL 2 (SL 2 commits `4e04600`, `c69b7db`).
    - Fix: each replug that restores the routing takes a new window, and every unplug moves the window on,
      so a waiting fallback does nothing; the next replug (within 30 s of the first unplug) restores the
      routing and waits again.
    - Test: stream, unplug, replug, unplug again within 5 s, replug: "Decks routed as before the unplug"
      after each replug, one "No stream restarted" 5 s after the last.
27. **The settle check undid a routing a client chose.**
    - Cause: it compared each deck's source with thru (or the routing kept across a replug), so a deck put on
      USB on purpose with nothing streaming (sl3panel, the control panel, Rane's panel) went back to thru
      2 s after a connect or after the next Mac sleep. Found on an SL 2 (SL 2 commit `88aa514`).
    - Fix: the driver keeps the routing it last set or a client set through it (`g_routing_known`) and puts
      back only a deck that differs from it, as it was. (The SL 2 takes the box's reports as known; the SL 3
      doesn't, as firmware 2.50 reports thru changes and could report its own DSP boot's.)
    - Test: `sl3panel usb`, sleep and wake the Mac: every deck stays on USB, nothing logged; `make hwtest`'s
      sleep step (decks on thru) still passes.
28. **Any failure to open the HID interface reset the box's configuration.**
    - Cause: the open's error was dropped, so every failure on an interface that was there was taken for
      another driver holding it (entry 16), and the box's configuration was set again. Found on the SL 2
      (SL 2 commit `843eb13`).
    - Fix: when the open fails, the interface's `UsbExclusiveOwner` property is read (it named
      "AppleUserUSBHostHIDDevice" when macOS's HID driver held it); the configuration is reset only if someone
      holds it, logging the holder and the error; any other failure is logged.
    - Test: `make hwtest` (normal opens); the held case as in entry 16 logs the holder's name.
29. **Boot mode after a removal came from the version left in the status.**
    - Cause: on a removal, whether the attached box was running Rane's loader was read from the status's
      version, which is only refreshed when a box is opened, so it could be the departed box's. Found on the
      SL 2 (SL 2 commit `8b899c6`).
    - Fix: a flag (`g_bootstrap_open`) set when the open box answers the loader's version and cleared when
      the box is closed; the removal handler uses it.
    - Test: needs Rane's loader running (during an `sl3flash` of a box with no firmware).
30. **Every stream began with the end of the previous stream's audio.**
    - Cause: selecting capture's alternate setting 1 makes the box's FX2 reset its endpoint and commit
      two IN packets of its buffer's stale contents (90 and 108 bytes; FX2 0x1AA9–0x1B0F, the same in
      firmware 2.31 and 2.50): 11 frames, which on the SL 4 were measured to be the end of the previous
      stream's audio. The driver selects it at every stream start, so every stream got them; Rane's kext
      selects it once, when it loads. The driver counted the whole frames of any packet with a success
      status as audio, and placed the timeline on the first. On the SL 4, a packet of backed-up data of
      an odd length, or longer than the transfer asked for (`kIOReturnOverrun`), sometimes followed in the
      same millisecond and moved the timeline 5–14 frames for about 2 s.
    - Fix: the stream's first capture transfer is discarded, and the timeline placed on the next live
      packet by its bus time. A packet that isn't whole frames within one frame of the nominal count is
      treated as errored, in the completion and in the early read (`cap_bytes_live`). Rane's kext takes
      the same frame counts as audio, 5–6 at 44.1 kHz and 5–7 at 48 kHz (it counts frames as length / 18
      and stops its scan at any other count; `docs/SL3-COMMANDS.md`).
    - Found on the SL 4 (its entry 9, SL 4 commit `99fc554`: 5–12 frames of a tone at the start of the
      silent stream after one that played it, in 6 of 6), then in the SL 3's firmware and driver, which
      start capture the same way. Measured on an SL 3 (firmware 2.50, Apple M5 Pro Mac, macOS 27.0.1)
      before the fix: 10–11 frames of the tone in 10 of 10 silent streams at 48 kHz, 6–11 in 5 of 5 at
      44.1 kHz. The odd-length packets the SL 2 and SL 4 show were not seen on the SL 3 (none in 40
      streams at each rate).
    - Test: `tools/latency/bin/startcheck "SL 3" 3 3 10` with the loopback cable (in `make hwtest
      ARGS="--loopback"`): "0 of 10". Debug build: any "odd capture packet" log lines say "discarded at
      stream start", and every stream's `DBG dp result` has sent − captured max 1 or 2 frames.
    - `47f3d6b`, `b6fd661`.
31. **A transaction list that crossed a memory page could panic the Mac.**
    - Symptom: a kernel panic in Apple's XHCI driver (`AppleUSBXHCIIsochronousRequest::update`, a write
      fault). It came within seconds of a stream starting, three times in three runs, on macOS 27.0.1, with an
      SL 2 driver built from this engine.
    - Cause: the playback schedule's transaction lists (8 × 28 = 224 bytes each) were one static array,
      whose position the build fixes.
      - In that build, one list started 0x3f30 into a 16 KiB page, so its last transaction ran onto the
        next page. The kernel faulted writing that transaction's `timeStamp`, at the first bytes of the
        next page [read: the panic reports against the kernelcache, and `nm`].
      - Lists that cross a page with less of the list before the boundary haven't panicked. One rule fits
        every build checked: a list is fatal when 192 bytes or more lie before the boundary [inferred].
      - Any change to the code or data moves the lists, so any build can land on the fatal side. The
        SL 3's 1.4.0 and 1.4.1 builds have a list crossing a page: in the arm64 slice with 104 and 96
        bytes before the boundary; in the x86_64 slice (4 KiB pages) with 208, on the fatal side [read:
        `nm` on the packages committed at the tags].
      - The capture lists were `calloc`'ed, so their placement varied from run to run.
    - Fix: every transaction list, playback and capture, is a `TxList`: one 256-byte block, aligned to
      256. 256 divides every page size, so no list crosses one.
    - Found from the panic reports: the process lists showed an SL 2 stream starting at each panic. The
      faulting address then matched that driver's list layout to the byte. Ported from the SL 4 (its
      entry 11).
    - Test: `make plugin` runs `tools/check-txlists.sh` (`nm`: `g_dp_tx` and `g_cap_tx` aligned to 256
      bytes in every slice), and `make hwtest` runs it on the installed driver before any stream.
    - `c79ff96`.
32. **A transfer could still be queued when a stream's endpoints were removed.**
    - Symptom: none seen. It is a narrow race in the stop path [read].
    - Cause: `cap_submit` and `dp_submit` run on the USB queue. Each checks `stream_live()` and then
      queues its transfer a few microseconds later. The stop moves the generation on and aborts both pipes
      from the HAL's thread. A handler or retry that passed its check just before can therefore queue a
      transfer after the abort has returned. That transfer is still queued when `usb_release_audio`
      selects alternate setting 0 (no endpoints) and destroys the interface.
    - Fix: `usb_release_audio` aborts both pipes, waits for the USB queue, and aborts them again before
      it releases anything. After the wait nothing more is queued, and the second abort takes what was.
    - Found reading the stop path for the analysis of the kernel panics in entry 31. The race can't explain
      those panics, which had another cause.
    - Test: a debug build logs, at each stop, the transfers still queued after each abort
      (`dbg_xf_queued`). `tools/stoplog.sh` reads those lines for `tools/latency/restartcheck.sh` and `make
      validate`, by entry 37's rule.
      The race itself can't be produced on demand.
    - `9824bd6`.
33. **A second SL 3 in its bootloader stopped the working one streaming.**
    - Cause: streaming (`usb_open_all`), thru and the rate at connect (`connect_box`) and the settle check
      were gated on boot mode, which is set when any attached box needs its firmware, not only when the
      box the driver has open runs Rane's loader. [read]
    - Fix: the three gates test the open box (`g_bootstrap_open`, from its `0x01` version); boot mode
      stays for the status and the device list.
    - Found in the alignment audit of the three drivers (the SL 2 had the same gates).
    - Test: two SL 3s attached, one with no firmware (or a device enumerating as `1CC5:0001` with no
      strings): the working one streams, and thru and the rate are set at connect. Not run: it needs a
      second box. With one box, `make hwtest` as before.
    - `2a8c8c9`.
34. **Rane's firmware loader was sent the reports enable and two state reads at connect** (`0x36`,
    `0x32`, `0x35`), though entry 7 says nothing is sent to it.
    - Cause: those three commands came after the loader check, outside it. [read]
    - Fix: only when the open box isn't the loader, as the SL 2 guards its state request. The two queries
      that identify the box (`0x01`, `0x0a`) stay. The loader accepts the three (`docs/SL3-COMMANDS.md`),
      so nothing was known to go wrong.
    - Found in the alignment audit of the three drivers.
    - Test: a box running Rane's loader, watched with a USB analyser or a temporary log line in
      `hid_cmd`: only `0x01` and `0x0a` at connect. Not run: it needs a box with no firmware.
    - `7eb7228`.
35. **After a replug mid-stream, or at a client's launch, the decks could pass thru for a few hundred ms.**
    - Symptom: on the SL 4, an audible burst of the turntables' timecode at the mixer with Serato DJ Pro
      2.5.5, after a replug mid-stream and at every launch [measured: SL 4, 2026-12-03]. Not yet seen on
      an SL 3; its driver did the same at a stop.
    - Cause, two parts:
      - Serato DJ Pro 2.5.5 stops and restarts its stream at launch and around a reconnect. The driver put
        the decks on thru as soon as the last stream stopped, so each of those stops passed thru until the
        restart: 131 ms after a replug, 320 ms at a launch, 194 ms around a rate flip [measured: SL 4
        driver log, 2026-12-03].
      - A box that has just powered up keeps its power-up routing until the host routes it. The driver
        routed it only after all its status queries.
    - Fix: thru at a stop waits 1 s (`STOP_WAIT_MS`, `thru_restore_later`). A stream starting cancels it
      where `usb_open_all` routes the decks to USB, past its failures, so a start that fails still leaves
      the decks to go on thru; an unplug cancels it too. At connect the routing goes as soon as the HID
      pipes are open and the version (`hw_read_version`) shows the box isn't running Rane's firmware
      loader, before the rest of the status (`usb_open_hid`). The loader enumerates exactly like the
      firmware and only `0x01` tells them apart, so the version goes first (as on the SL 2, its entry 46).
    - Found: a booth test of the SL 4 driver 1.4.0 with Serato DJ Pro 2.5.5, and its log. Ported from the
      SL 4 (its entry 12).
    - Test: `make hwtest`, "thru held across a stream restart" (two streams back to back: no thru read in
      between, and one restore logged, after the second). After a replug mid-stream, the driver logs how
      long the routing took ("routed N ms after the box appeared").
    - `efb7a44` (the stop wait), `bbe921e` (routing at connect), `28338a2` (the test).
36. **Playback data from a client that wasn't audio reached the box as a full-scale buzz.**
    - Symptom: a harsh buzz at the mixer, with Serato DJ Pro 2.5.5 left running across a rate change. Seen
      on the SL 4, after a change of its SAMPLE RATE switch: the driver's meters read +680 dB. Not seen on
      the SL 3, whose ProcessMix and conversion were the same.
    - Cause: the client wrote values around 1e34 into its outputs, mixed with small ones. The driver took
      every sample as audio: the volume and the meters used them, and the conversion to the box's integer
      samples clipped them to full scale. A NaN's conversion (`lrintf`) is unspecified in C (today 0 in the
      box's 24 bits, on Apple Silicon and on Intel).
    - Fix: in ProcessMix, before the volume and the meters, a channel whose samples in that IO buffer
      include one that isn't finite or is beyond +24 dBFS (|x| > 16, `MIX_MAX_AUDIO`) is silenced for the
      buffer (`mix_mute_non_audio`). The whole channel, not just the bad samples: the values under the limit
      would still crackle. Overs up to 16 are a client's real audio and clip as before. The conversion
      (`mix_to_s24`) makes NaN 0. Every build logs one line at stream stop if it muted any ("playback: client
      sent N of M samples that were not audio (muted)"). Both functions are in `plugin/SL3Mix.h`.
    - Found: on the SL 4, from its meters and driver log (the SL 4's 625c48e). Ported from the SL 2 (its
      entry 85).
    - Test: `make mixtest` (`tools/test-mix.c`, on the host): audio with overs up to 16 untouched; NaN,
      ±Inf and 16.0001 silence only their channel; 1e34 data on outputs 3-4 leaves 1-2 and 5-6 untouched;
      the conversion clips and maps NaN to 0. A client that sends such data on demand isn't available, so
      it isn't tested on the box.
    - `7fc0ed8`.
37. **A stop can find all 192 transfers still queued after the second abort.** Open: what the driver logs to
    tell the two causes apart.
    - Symptom: a debug build's "DBG stop: 192 transfer(s) queued and not completed after the second abort",
      every transfer of the stream (64 capture, 128 playback), with none queued after either abort. Seen once,
      at the end of dptest's loaded stream at 44.1 kHz: 1 of 212 stops in a validation run, and 1 of about
      1,100 across the SL 2's, SL 3's and SL 4's runs. The stop path is the same in v1.4.3. The next stop
      counted 0, so the transfers did complete, later [measured: the driver's log].
    - Cause, not yet known. Two candidates:
      - The kernel delivered the aborted transfers' completions to the USB queue late, after the release
        block had run: completion delivery stalls for 5–30 ms whatever the priority (`AGENTS.md`, "Platform
        lessons"). Of that range, 5–11 ms about once a minute was measured here, and up to 30 ms under load is
        other projects' report ("Completion latency", above); this stop came under dptest's load. The more
        likely, as the next stop counted 0 [inferred].
      - An abort returned early, without aborting. It can't be ruled out: both aborts passed `error:nil`, so
        a refused abort went unseen.
    - Diagnostics, no change to behaviour:
      - Every build logs an abort that returns NO, with its error ("Stop: the capture pipe's first abort
        failed: …"; `usb_abort`). A line there points to the abort; none, with the debug line below, to
        late delivery. After "USB disconnected", a failed abort is expected and means nothing: the box is
        gone ("Unable to abort IO.", `0xE00002F0`, at every unplug mid-stream).
      - A debug build times the transfers still queued when the buffers are released: "DBG stop: the last
        queued transfer completed N ms after the release" once the count reaches 0 (`dbg_xf_done`), or, if
        it hasn't by the next stream's start, "DBG stop: still N transfer(s) queued X ms after the last
        release, at this stream's start". A time within the 5–30 ms stalls fits late delivery. A count still
        there at the next start means the transfers outlived their buffers' release, which entry 32's
        second abort is there to prevent.
    - With the diagnostics, the next validation run (the same day, the same setup) [measured: the driver's
      log]:
      - One stop of 212 found 1 transfer still queued after the second abort, with none queued after either
        abort, at the end of a 48 kHz stream in hwtest's "the other sample rate". No abort failed, and "DBG
        stop: the last queued transfer completed 0.0 ms after the release": about 4 ms after the first
        abort. Late delivery, of 1 transfer here rather than all 192.
      - At the mid-stream unplug, both of the playback pipe's aborts failed ("Unable to abort IO.",
        0xE00002F0), right after "Rane SL 3 USB disconnected"; the capture pipe's didn't. With the box gone
        that is expected: a failed abort points to the abort only when the box is still attached.
    - Found: this driver's validation run of 2026-12-09 (`make validate`), then a trace of the stop path.
      Ported from the SL 2 (its entry 86).
    - Test: `make plugin` and `make plugin DEBUG=1`, with 0 warnings, check-txlists and check-kernel-buffers.
      The stop itself can't be produced on demand; the lines are read from the next runs' driver logs
      (`tools/latency/restartcheck.sh`, `make validate`).
    - `tools/stoplog.sh` reads them, for `make validate`'s driver-log check and `tools/latency/restartcheck.sh`
      alike. It fails a failed abort with the box attached, a "still" line, a count after the second abort with
      no completion line before the next stream starts, and a completion later than 30 ms (the top of the stall
      range). A count that drained within 30 ms passes, as a note ("N stop(s) delivered a completion late (max
      X ms), none failed"). A stop with the box gone is exempt from the count rules: with the device gone its
      completions may never arrive, so a count proves nothing. A log without the completion lines fails any
      count, as before. The first run with the lines had one such stop (above): a count of 1,
      completed 0.0 ms after the release, and no failed abort.
    - `18ac7b2`.

## Testing

`make hwtest` runs the hardware tests in one go, in the order that needs the fewest physical steps, and
ends with a PASS / FAIL / SKIP summary (`ARGS="--loopback"` with the loopback cable in, Left Deck Out L
to Left Deck In L: channel 3). It covers the status, Sl3Api as Serato calls it, the firmware `sl3flash`
would write, the channels, rate switching, thru switching, thru across a rate change, the phono
sensitivity, the input safety offset setting, the early capture read working (no cable needed), the input
peaks; at each rate, set in turn: restarts, no stale audio at stream start, glitches with no 0x37 heartbeat
sent (idle and under memory load), IO buffer sizes, the capture packet sizes, the early capture read and
the fault hooks; then the output volume and mute (and that they survive a replug), the level meters,
streams stopped under stress, each deck's LINE/PHONO switch, thru and the rate after a Mac sleep, and
unplug and replug while idle (with `sl3flash` finding no box while it is unplugged) and mid-stream.

The tools are in `tools/latency/` (build them with `make latency`). Its README covers the loopback setup,
what each tool does and the expected results. The main ones:

| Tool | What it does |
|---|---|
| `rtlat` | Round-trip latency through a loopback cable: hidden latency and estimated DVS round trip |
| `sinetest` | Plays a continuous 997 Hz sine through the loopback for N seconds. Flags any break in the sine recurrence (dropout, repeat, skip) and any drop in level |
| `dptest.sh` | `sinetest` for N s idle, then under `memload` (one thread per core, copying over buffers far larger than the cache), with the driver's counters (debug build) and the load applied in GB/s; PASS/FAIL |
| `restartcheck.sh` | Three streams in a row; each must start cleanly and find its clicks; PASS/FAIL |
| `sl3dbg` | Debug build only: stall the USB queue, error capture packets, switch the early read off |

`tools/install-sl3.sh` (run by `make install`) installs a build into the installed driver bundle (the
release package must be installed first) and restarts coreaudiod and the processes that go stale.
`--api` also installs a built Sl3Api into `Sl3Api.framework`, saving the previous one, which
`--restore-api` puts back.

**Debug build.** `make plugin DEBUG=1` defines `SL3_DEBUG`, which compiles in the streaming diagnostics
(counters, the capture timing histogram, the WriteMix calling-pattern check) and the debug commands
(`sl3dbg`). A plain `make plugin` builds none of it, refuses every debug command, and logs only: driver
start, connect and disconnect, bootloader mode, opens that needed a retry, stream start and stop, sample-rate
changes, capture gaps, refusals and errors. Both builds play through the deep schedule.

**Superseded code, kept in history.** The SL 2 driver's history holds the shallow-queue playback path,
the late-write experiment and the workloop / real-time attempts (`docs/SL2-AUDIO-ENGINE.md` there). This
repository's history holds the OpenSL3 driver this one replaced, and the OpenSL3 bridge and tools.

**Driver counters.** The debug build logs `DBG dp` every ~2 s and a result line at stream stop. They should read:
- `late 0`;
- `unscheduled` flat after start-up;
- `enqueue refused 0`;
- `resyncs 0`;
- sent − captured within ±2;
- `rewritten samples 0`;
- `capture packet errors` rarely above 0;
- `DBG early read`: `completion found 0 different`, `SILENCE (not captured yet) 0`, and a least margin
  above 0.5 ms (at the 1.5 ms input safety offset);
- `DBG capture packet sizes` (at stream stop): 5 and 6 frames at 44.1 kHz, 6 at 48 kHz, and `not live: 0`.

**Debug commands** (`tools/latency/bin/sl3dbg`, handled by the driver, never sent to the box):
- `stall <ms>`: hold the USB queue once, as a completion-delivery stall would. A stall shorter than the
  capture queue (about 50 ms) is covered by the early read; a longer one leaves a gap and a "not
  captured" line.
- `errpkts <n>`: treat the next n capture packets as errored.
- `noearly 1|0`: switch the early capture read off (on), as on a Mac where it can't work: the next
  stream judges it not working.

## Still open

What has been confirmed on the hardware is under "Results".

- **Two glitchy runs** (see Results), cause unknown, not reproduced.
- **Still to confirm on the hardware:** the settle check after a slow DSP boot at connect; the right-hand
  channels (2, 4, 6) carrying audio; how a box with no firmware enumerates.
- **The rate at power-up.** The firmware resets it to 44.1 kHz (`0x2259`, docs/SL3-COMMANDS.md), but one box
  on firmware 2.50 read 48000 from `0x30` after a plug-in, before anything sent `0x31` [reported by an SL 3
  user, #2]; a 1 kHz tone also read 919 Hz with the stream declared at 44.1 kHz. Perhaps the box keeps the
  last rate, or that firmware differs from the image read. No behaviour depends on it: the driver sets the
  rate at every connect.
- **Control bytes 4–7 of each deck's block** are passed to the DSP with unknown meaning (two 0–127 values at
  96, two flags at 0). One of them may be a level.
- **The overload flags**: probably the six inputs in channel order. Seen: flag 3 set by the Left deck's
  left input (a loopback cable on that deck with the deck on thru is an analogue feedback loop: the flag set
  and the box's overload light came on; switching the deck to USB broke the loop and cleared it).
- **The firmware tools on a box with no firmware.** `sl3flash` has updated a running box (2.31 to 2.50,
  `tools/firmware/README.md`), but has not been run on a box with no firmware (Rane's loader path, which
  only an interrupted update produces). `Installer/Update-Firmware.command` and the SL 3 Control Panel's
  "Update Firmware…" and "Restore Firmware…" have not written a box end to end.
- **One missed millisecond of capture with Serato** (see §8), cause unknown. Not HID traffic: 60 s glitch
  tests with 100 and then 500 harmless HID queries a second through the driver (`0x0a`, `0x35`; far more
  than the overload reports' ~30 a second) had no glitch, no capture gap and no input dropout, with capture
  completions no later than usual (8.5 ms at most). A lead not followed: two capture completions delivered
  out of order would show as exactly this (the later one fills the earlier frame with silence).
- The output side (2 ms safety offset + 1.5 ms output latency) is set by the 1 ms write guard and 1 ms
  transfers; shorter transfers or a smaller guard might save up to ~1 ms. Untested on either box.
