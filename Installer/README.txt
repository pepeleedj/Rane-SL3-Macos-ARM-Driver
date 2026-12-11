========================================================================
       RANE SL3 DRIVER FOR MAC (APPLE SILICON M1 / M2 / M3 / M4)
              Original idea and project by: pepelee (PPLEE)
            Instagram: @pepeleedj (instagram.com/pepeleedj/)
========================================================================

En español: la carpeta Español tiene estas instrucciones (LEEME.txt) y
los comandos en español.


WHICH ONE DO I RUN?
-------------------
- Install.command installs the driver; Uninstall.command removes it.
  The first time, macOS blocks it, because the download isn't signed by
  Apple: see "IF MACOS BLOCKS IT" below. Install.command then unblocks
  the rest of this folder.
- Test-Kit.command: to help test the driver with your SL3. Guided:
  automatic checks, a quiet tone and a few short questions (how long it
  takes is not yet timed on this model). It writes a zip on your Desktop
  that already holds the diagnostic: attach the zip to the "SL 3 test
  report" form on GitHub.
- Diagnostic-Capture.command. For when something's wrong: no questions,
  one text file on your Desktop to attach to a Bug report. It works before
  installing too.
- Control-Panel.command opens the SL 3 Control Panel app.
- Update-Firmware.command updates the SL3's firmware to 2.50, or
  recovers an SL3 left with no firmware (section 2).
GitHub issues: https://github.com/pepeleedj/Rane-SL3-Macos-ARM-Driver/issues


IF MACOS BLOCKS IT
------------------
macOS 15 (Sequoia) and later, the first time you open a command (or
the .pkg):
1. macOS says the command was not opened. Click "Done".
2. Open System Settings -> Privacy & Security, and scroll down to
   Security. Beside the message that "Install.command" was blocked,
   click "Open Anyway". If macOS asks for your password or Touch ID,
   give it.
3. macOS asks once more whether to open it, with three buttons: click
   "Open Anyway". The command opens in Terminal.
macOS 12 to 14: right-click the command -> Open, then Open.


1. COMPATIBILITY
----------------
- Processors: any Mac with an Apple Silicon M-series processor (M1, M2,
  M3, M4 and their Pro, Max and Ultra variants), and Intel Macs. Every
  binary is built Universal (arm64 + x86_64).
- Operating system: macOS 12 Monterey, macOS 13 Ventura, macOS 14 Sonoma,
  macOS 15 Sequoia and later.
- Serato DJ Pro and DAWs:
  * Works natively with Serato DJ Pro 2.5.5. Serato DJ Pro 2.5.5 is the
    last official version to support the SL 3.
  * Includes the "SL 3 Control Panel" app (in Applications, macOS 12 or
    later), which replaces the "SL 3" pane in System Settings.
  * Works as a 6-input, 6-output sound card (24-bit, 44.1 / 48 kHz) in
    Ableton Live, Traktor, Mixxx, Logic Pro, Rekordbox and macOS's system
    audio.
- Architecture: a user-space CoreAudio driver (a HAL plug-in on IOUSBHost)
  plus the native Sl3Api.framework bridge. It loads NO kernel extension
  (.kext), so it does NOT need the Mac's security lowered (SIP / Reduced
  Security). No restart needed.
- If Rane's original driver is installed, the installer removes it: this
  driver replaces it. It removes its kext, the "SL 3 Audio Control Panel"
  pane and the Sl3SettingsService service.


2. WHAT'S IN THIS FOLDER
------------------------
- RaneSL3-macOS-Universal.pkg  -> The graphical macOS installer, with
                                  pepelee's (@pepeleedj) logo and credits.
                                  It installs the CoreAudio driver, the
                                  Sl3Api.framework library for Serato DJ
                                  Pro 2.5.5, the SL 3 Control Panel app and
                                  the sl3panel, sl3dump and sl3flash tools.
- Install.command              -> One-click installer: removes the
                                  Gatekeeper quarantine and installs
                                  everything.
- Uninstall.command            -> Removes the driver and its parts, if you
                                  want to uninstall it.
- Control-Panel.command        -> Opens the SL 3 Control Panel app (or, if
                                  it isn't there, shows the Rane SL3's
                                  status in Terminal).
- Update-Firmware.command      -> Updates the Rane SL3's firmware to version
                                  2.50 (Rane's last), or recovers an SL3
                                  left with no firmware. It downloads Rane's
                                  2.0.1f2 driver from the Internet Archive,
                                  checks it is the original file, saves a
                                  copy of the current firmware and asks
                                  before writing. It never installs
                                  firmware older than the box's.
- Test-Kit.command             -> The test kit (section 6).
- Diagnostic-Capture.command   -> Writes one text file on your Desktop with
                                  what the Mac, the driver and the SL3
                                  report, for a Bug report. It works before
                                  installing too. English only.
- README.txt                   -> These instructions.
- Español                      -> These instructions in Spanish
                                  (Español/LEEME.txt), and the install,
                                  uninstall, control-panel, firmware and
                                  test-kit commands in Spanish.
- tools/firmware               -> The firmware tools Update-Firmware.command
                                  runs, and their README. Rane's firmware
                                  isn't included.
- tools/kit                    -> The test kit and the diagnostic that
                                  Test-Kit.command and
                                  Diagnostic-Capture.command run.


3. HOW TO INSTALL IT ON ANY MAC
-------------------------------
There are two ways to install it, and both install exactly the same. No
restart needed.

OPTION A (recommended, and quicker):
1. Double-click "Install.command".
   (If macOS blocks it, see "IF MACOS BLOCKS IT", at the top.)
2. Approve it when macOS asks (with your Mac's password or Touch ID).
3. Done! The audio engine (coreaudiod) restarts by itself. The Rane SL3
   then works at once in Serato DJ Pro 2.5.5, in the SL 3 Control Panel
   app, and in any audio software (Ableton Live, Traktor, Logic Pro, etc.).

OPTION B (with the graphical installer, RaneSL3-macOS-Universal.pkg):
1. Double-click "RaneSL3-macOS-Universal.pkg" to see the installer with
   PPLEE's (@pepeleedj) logo.
2. If macOS blocks it, because the package isn't signed by Apple, see
   "IF MACOS BLOCKS IT", at the top: the same steps, for the .pkg.
3. Follow the installer's steps, and
   approve it when macOS asks (with your Mac's password or Touch ID).

* IF THE OTHER MAC BLOCKS FILES COPIED FROM A USB STICK OR A DOWNLOAD:
  If Apple's security warning appears after you copy the folder to another
  Mac, open the Terminal app and type:
    xattr -cr
  (with a space at the end), drag the Rane-SL3-Installer folder into the
  Terminal window and press Return. Then open "Install.command" or the
  ".pkg".

To uninstall: double-click "Uninstall.command", in this folder.


4. USE WITH SERATO DJ PRO 2.5.5
-------------------------------
- Download and install Serato DJ Pro 2.5.5. Serato DJ Pro 2.5.5 is the
  last official version to support the SL 3.
- On a Mac with an M1, M2, M3 or M4 processor, the first time you open an
  Intel app such as Serato DJ Pro 2.5.5, macOS installs Rosetta 2 in one
  click if it isn't installed yet.
- Connect your Rane SL3 by USB and open Serato DJ Pro 2.5.5: it finds the
  sound card at once and enables the ABS / REL / INT and THRU modes.


5. HOW THE DRIVER WORKS DAY TO DAY
---------------------------------
- Hot plugging: you can plug and unplug the Rane SL3's USB at any time.
- Audio channels (6 inputs / 6 outputs, 24-bit, 44.1 or 48 kHz; 48 kHz by
  default, the rate Serato uses with the SL3):
    * Channels 1 and 2: Aux (Aux input / output)
    * Channels 3 and 4: Left Deck (left turntable / CDJ)
    * Channels 5 and 6: Right Deck (right turntable / CDJ)
- The SL 3 Control Panel app (in Applications):
    * Shows each deck's Phono / Line switch (each channel has its own
      physical switch on the SL3), turns Thru on or off on each channel,
      sets the phono sensitivity, the output volume and the sample rate
      (44100 Hz / 48000 Hz), with level meters.
- Output volume: the SL3 has no volume control of its own, so the driver
  provides one (the menu bar, the volume keys and Audio MIDI Setup). It
  affects everything played through the SL3, Serato's decks included: if
  they sound quiet, check the SL3's volume.

6. HELPING TO TEST THE DRIVER
-----------------------------
Tested on one SL 3 so far. You can help by running the test kit on
yours. Never test before a gig.
1. Install the driver (section 3) and connect the SL3. Keep the mixer's
   master, booth and headphone levels low.
2. Double-click "Test-Kit.command". It checks the driver by itself, then
   asks a few short questions. Press Return without typing anything to
   skip a question. How long it takes is not yet timed on this model.
3. At the end, a zip of results appears on your Desktop, and a Finder
   window opens with it selected. Open a new issue with the "SL 3 test
   report" form, attach the zip, and send it:
   https://github.com/pepeleedj/Rane-SL3-Macos-ARM-Driver/issues/new/choose
Run "Diagnostic-Capture.command" for when something's wrong: no questions,
one text file on your Desktop to attach to a Bug report. Neither keeps
names, serial numbers or personal files.

========================================================================
  Credits: original idea and project by pepelee (PPLEE)
  Instagram: https://www.instagram.com/pepeleedj/ (@pepeleedj)
========================================================================
