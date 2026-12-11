# Testing the SL 3 driver: how you can help

Tested on one SL 3 so far, on one Mac. Much of what the driver relies on was worked out from Rane's
old driver and the SL 3's firmware, not seen on a box. If you have an SL 3, the test kit in the download
checks the driver on yours and asks you a few short questions (how long it takes is not yet timed on
this model). You send back one zip file. Every answer settles a question in `docs/OPEN-QUESTIONS.md`.

**Never test before a gig.** Keep the mixer's master, booth and headphone levels low. The kit plays quiet
tones.

## 1. What we want to find out, and why

| We want to know | Why it matters | Who can answer |
|---|---|---|
| Does it work on your Mac, your macOS and your USB ports and hubs? | Tested on one SL 3 so far, on one Mac | everyone |
| Does audio come out of the SL 3? | The basics, on a box other than ours | everyone |
| Is the SL 3's power supply plugged in, and what does the box report for it ("Ext. Power")? | The box powers up with its decks on thru or on USB by it, and nobody has checked it on a box | everyone |
| Which firmware does your SL 3 run? | Boxes run 2.31 or 2.50 that we know of | everyone (automatic) |
| Does Serato DJ Pro 2.5.5 play through the SL 3 without the driver missing any capture? | Now and then a millisecond goes missing, and we don't yet know why | Serato DJ Pro 2.5.5 users |
| Was the installer in your Mac's language? | Only the installer tool's lookup has been checked | everyone |
| Does it work on an Intel Mac? | Only Apple silicon has been tested | Intel Mac owners |

What we don't ask of testers, and why:
- **A USB 1.1 hub.** Few people have one; the driver should say the SL 3 has no audio on it.
- **Firmware updates, or a box with no firmware.** The kit never writes to the SL 3, and never runs a firmware
  tool. Firmware is updated only by the maintainers.
- **A loopback cable** (an output cabled to an input on the SL 3). The maintainers' own tests use one.
- **Two SL 3s at once.** If you use two, say so in your issue.

## 2. Before you start

You need:
- the SL 3, connected to the Mac by USB, with its decks cabled to your DJ mixer as you use them;
- the driver installed from the download (`Install.command`, or `Español/Instalar.command`), version 1.4.4 or later;
- headphones or speakers on the mixer, turned down;
- Serato DJ Pro 2.5.5, only if you use it. The kit never opens or closes it.

## 3. Running the test kit

1. Open the download's `Rane-SL3-Installer` folder and double-click **`Test-Kit.command`** (in Spanish,
   **`Español/Pruebas.command`**). If macOS blocks it, `README.txt`'s "IF MACOS BLOCKS IT" (in Spanish,
   `LEEME.txt`'s "SI MACOS LO BLOQUEA") gives the steps.
2. A Terminal window opens. The kit speaks English, or Spanish when run from `Español/Pruebas.command`.
3. First it checks things by itself. You don't need to do anything yet.
4. Then it asks you short questions, one at a time. Each starts with `>>>`, and the line under it says how
   long it waits. Type your answer and press Return. **Press Return without typing anything to skip a question.** A question you
   skip, or don't answer in time, is marked SKIP: that's fine.
5. At the end it writes **one zip on your Desktop**, named `rane-sl3-results-<date>.zip`, and opens a Finder
   window with the zip selected.

If you close the window or press Control-C, the kit stops and still writes the zip with what it has.

## 4. What each step asks, and what to expect

| Step | What you'll see or do | What's normal |
|---|---|---|
| Automatic checks | Lines starting `DONE`: your Mac, the driver, the SL 3's firmware and USB link, its state, then 10 seconds of silence played through the driver | All `DONE`. A `FAIL` line says what went wrong |
| The tone | The kit plays a quiet tone on the SL 3's **LEFT (3-4)** output. Turn that mixer channel all the way down, then up a little. Type **y** if you hear it, **n** if not | You hear a steady tone |
| Power supply | Type **y** or **n**: is the SL 3's power supply plugged in? | Either |
| Serato (only if Serato DJ Pro 2.5.5 is installed) | If Serato is playing through the SL 3: let it play for a few minutes, as you would in a set, then type **y** | Serato plays on as usual: the kit reads what the driver logged |
| The installer | Type **y** or **n**: was the installer's window in your Mac's language? | Yes |

The SL 3 has no THRU lamps. If you want to see a deck's thru, listen at the mixer, look at Serato's deck, or
open the SL 3 Control Panel: the kit doesn't ask.

## 5. Sending the results

1. Open a new issue on GitHub: <https://github.com/pepeleedj/Rane-SL3-Macos-ARM-Driver/issues/new/choose>
   and choose **SL 3 test report**. (You need a free GitHub account.)
2. Fill in the short form: your setup, and anything you noticed.
3. Drag the zip from your Desktop into the form's box for it, and submit.

Double-click **`Diagnostic-Capture.command`** (English only) for when something's wrong: no questions, one text
file on your Desktop to attach to a Bug report. It writes `rane-sl3-diagnostic-<date>.txt` and opens it. Open a
**Bug report** issue, say what happened, and attach that file.

## 6. What the zip holds, and what it never holds

The zip holds:
- `results.txt`: one line per step (its result, the step's name, the questions it answers, and what was
  seen), then a summary and your setup: the SL 3's firmware, USB link and power input, the driver's version,
  macOS, and the Mac's model;
- `steps.txt` and `timings.txt`: how long each step took, and the whole run and the steps for you;
- the diagnostic: which of the driver's and Rane's files are installed, the SL 3's USB details, `sl3panel`'s
  status, Serato DJ Pro's version, the driver's log during the run, and how long the diagnostic took.

It never holds your name, your Mac's name, its serial number, anything from your home folder (a path there
becomes `~`), the SL 3's serial number (only "SL3.01.00", which every SL 3 has, or "other"), other devices'
names, or network details. Read the files before you attach them: they are plain text.

## 7. For maintainers: reading results

- Each line of `results.txt` is `RESULT<tab>step<tab>question IDs<tab>what was seen`, RESULT being DONE,
  FAIL or SKIP. The IDs are `docs/OPEN-QUESTIONS.md`'s; its "Kit step" column maps each question to its steps.
- `steps.txt` has each step's `key`, `section`, `status` (done, failed or not-run) and `seconds`, the
  Sixty-series kit's field names, then its start and end; `timings.txt` has the whole run (`run_seconds`), the
  time at the box from the first change the tester made to the last step (`at_box_seconds`), when the first
  prompt came (`at_box_prompt_seconds`) and the wait from it to that change (`at_box_wait_seconds`), the names
  the Sixty-series kit's `results.json` uses. `tools/timings.sh <zip>` gives them as the texts write a time
  (`docs/PHRASES.md`, section 2), for the timings below.
- An answer becomes a [measured] fact where the question's "Used in" column says, with the configuration from
  the summary, and the question moves to "Answered" there. One tester's answer settles a question about their
  box; "every box" questions (USB-03, FW-01) need several.
- BOX-01 pairs the tester's answer about the power supply with the box's "Ext. Power": 1 with the supply
  plugged in and 0 without says PD4 is the supply's sense, as the firmware suggests.
- SERATO-01: the capture gaps are the driver's "ms not captured" lines while Serato played, with the time it
  played. A box on firmware 2.31 shows in `auto.status`: its own log lines are in the diagnostic.
- The stream and the tone need the driver and `sl3panel` of 1.4.4 or later (`sl3panel stream`): with an older
  one installed, the kit skips them and says so.
- **macOS blocks the first command a tester opens**, because the download isn't notarized. Unzipping a
  downloaded zip passes its quarantine to every file in it, and Gatekeeper rejects each command ("no usable
  signature") and the pkg [measured on the Sixty-series driver's download, the same layout and commands: a
  quarantined copy of the zip, `ditto -x -k`, `spctl -a`, macOS 27.0.1]. On macOS 15 and later the right-click →
  Open override is gone [read: Apple's Mac User Guide for macOS 15, "Open a Mac app from an unknown developer"].
  What the tester sees [measured: a quarantined copy of the Sixty-series download's `Diagnostic-Capture.command`,
  macOS 27, British English, 2026-12-04]: a dialog, "“…command” Not Opened", with "Done" and "Move to Bin"
  ("Move to Trash" in US English); then, in System Settings → Privacy & Security, "Open Anyway"; then a second
  dialog, "Open “…command”?", with "Move to Bin", "Open Anyway" and "Done"; "Open Anyway" runs it in Terminal. No
  approval was asked for that time, so the steps say "if asked". Only the first command needs it: `Install.command`
  clears the quarantine from the whole folder (`xattr -cr`), leaving none [measured: the same copy], and a
  Spanish twin runs its English command through `/bin/bash`, which Gatekeeper doesn't check [inferred]. The
  Spanish names ("Ajustes del Sistema", "Privacidad y seguridad", "Abrir igualmente") are [inferred] until a
  person has seen them, so `LEEME.txt` names no dialog button but "Abrir igualmente". `README.txt` ("IF MACOS
  BLOCKS IT"), `LEEME.txt` ("SI MACOS LO BLOQUEA") and the release notes give the steps.
- Timings, from real runs only. The whole kit is not yet timed on this model. The diagnostic took about 1 s on
  a Mac with no SL 3 attached (4 Dec 2026, the download's `Diagnostic-Capture.command`); with one attached,
  not yet timed. The kit's own fixed parts: the silent stream is 10 s, as `sl3panel stream` is told.
- The kit's design is `docs/TEST-DESIGN.md`'s: automatic checks first, prompts that lead with the instruction,
  generous waits, SKIP for a step nobody did, results printed as they come, and one zip.
- The kit's shared parts are the same in every SL driver's (`tools/kit/sl3kit.sh` and `sl3diag.sh`): the SL
  3's own steps, names and question IDs are in each script's device block.
