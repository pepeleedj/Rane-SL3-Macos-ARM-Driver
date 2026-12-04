========================================================================
       RANE SL3 DRIVER FOR MAC (APPLE SILICON M1 / M2 / M3 / M4)
              Original idea and project by: pepelee (PPLEE)
            Instagram: @pepeleedj (instagram.com/pepeleedj/)
========================================================================

The files in this folder have Spanish names. In English:

  Instalar-Rane-SL3.command     -> Install
  Desinstalar-Rane-SL3.command  -> Uninstall
  Panel-Control-SL3.command     -> Control panel
  Firmware-SL3.command          -> Firmware update
  Diagnostico-Rane-SL3.command  -> Diagnostic
  Pruebas-Rane-SL3.command      -> Tests (the test kit)
  LEEME-INSTRUCCIONES.txt       -> these instructions, in Spanish

The commands and the installer speak English or Spanish, following your
Mac's language (System Settings -> General -> Language & Region).


1. COMPATIBILITY
----------------
- Processors: any Mac with an Apple Silicon M-series processor (M1, M2,
  M3, M4 and their Pro, Max and Ultra variants), and Intel Macs. Every
  binary is built Universal (arm64 + x86_64).
- Operating system: macOS 12 Monterey, macOS 13 Ventura, macOS 14 Sonoma,
  macOS 15 Sequoia and later.
- Serato DJ Pro and DAWs:
  * Works natively with Serato DJ Pro 2.5.5. Serato DJ Pro versions after
    2.5.5 don't support the SL3 for DVS.
  * Includes the "SL 3 Control Panel" app (in Applications, macOS 12 or
    later), which replaces the "SL 3" pane in System Settings.
  * Works as a 6-input, 6-output sound card (24-bit, 44.1 / 48 kHz) in
    Ableton Live, Traktor, Mixxx, Logic Pro, Rekordbox and macOS's system
    audio.
- Architecture: a user-space CoreAudio driver (a HAL plug-in on IOUSBHost)
  plus the native Sl3Api.framework bridge. It loads NO kernel extension
  (.kext), so it does NOT need the Mac's security lowered (SIP / Reduced
  Security), and the Mac doesn't need restarting.
- If Rane's original SL3 driver was installed (its kext, the "SL 3 Audio
  Control Panel" pane and the Sl3SettingsService service), the installer
  removes it: this driver replaces it.


2. WHAT'S IN THIS FOLDER
------------------------
- RaneSL3-macOS-Universal.pkg  -> The graphical macOS installer, with
                                  pepelee's (@pepeleedj) logo and credits.
                                  It installs the CoreAudio driver, the
                                  Sl3Api.framework library for Serato DJ
                                  Pro 2.5.5, the SL 3 Control Panel app and
                                  the sl3panel, sl3dump and sl3flash tools.
- Instalar-Rane-SL3.command    -> (Install) A one-click installer: it lifts
                                  the Gatekeeper quarantine and installs
                                  everything.
- Panel-Control-SL3.command    -> (Control panel) Opens the SL 3 Control
                                  Panel app (or shows the Rane SL3's status
                                  in Terminal).
- Firmware-SL3.command         -> (Firmware update) Updates the Rane SL3's
                                  firmware to version 2.50 (Rane's last),
                                  or recovers an SL3 left with no firmware.
                                  It downloads Rane's 2.0.1f2 driver from
                                  the Internet Archive, checks it is the
                                  original file, saves a copy of the
                                  current firmware and asks before writing.
                                  It never installs firmware older than the
                                  box's.
- Desinstalar-Rane-SL3.command -> (Uninstall) The uninstaller: removes the
                                  driver and its components, if you want to
                                  uninstall it.
- Diagnostico-Rane-SL3.command -> (Diagnostic) Writes one text file on your
                                  Desktop, to attach to a bug report.
- Pruebas-Rane-SL3.command     -> (Tests) The test kit (section 6).
- LEEME-INSTRUCCIONES.txt      -> These instructions, in Spanish.
- README-INSTRUCTIONS.txt      -> These instructions, in English.


3. HOW TO INSTALL IT ON ANY MAC
-------------------------------
There are two ways to install it (both install exactly the same, and
NEITHER needs the Mac restarting):

OPTION A (recommended, and quicker):
1. Double-click "Instalar-Rane-SL3.command".
   (If macOS asks whether you want to open it, right-click -> Open.)
2. Type your Mac's password when the window asks for it, and press ENTER.
3. Done! The audio engine restarts by itself, and the Rane SL3 works at
   once in Serato DJ Pro 2.5.5, in the SL 3 Control Panel app, and in any
   audio software (Ableton Live, Traktor, Logic Pro, etc.).

OPTION B (with the graphical installer, RaneSL3-macOS-Universal.pkg):
1. Right-click "RaneSL3-macOS-Universal.pkg" and choose "Open" to see the
   installer with PPLEE's (@pepeleedj) logo.
2. If macOS warns that the package isn't signed by Apple:
   - Go to "System Settings" -> "Privacy & Security".
   - Scroll to the bottom and click "Open Anyway" next to the warning
     about RaneSL3-macOS-Universal.pkg.
3. Follow the installer's steps and enter your password.

* IF THE OTHER MAC BLOCKS FILES COPIED FROM A USB STICK OR A DOWNLOAD:
  If Apple's security warning appears after you copy the folder to another
  Mac, open the Terminal app, type:
    xattr -cr
  (with a space at the end), drag this folder into the Terminal window and
  press ENTER. Then open "Instalar-Rane-SL3.command" or the ".pkg".

To uninstall: double-click "Desinstalar-Rane-SL3.command" (the
uninstaller), in this folder.


4. USE WITH SERATO DJ PRO 2.5.5
-------------------------------
- Download and install Serato DJ Pro 2.5.5 (the last version with official
  support for the Rane SL3).
- On Macs with an M1/M2/M3/M4 processor, the first time you open an Intel
  app such as Serato DJ Pro 2.5.5, macOS installs Rosetta 2 in one click
  if it isn't installed yet.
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
The driver has been tested on one SL3. You can help by running the test
kit on yours (never before a gig):
1. Install the driver (section 3), connect the SL3, and keep your mixer's
   levels low.
2. Double-click "Pruebas-Rane-SL3.command" (tests). It checks the driver
   by itself, then asks a few short questions (press ENTER alone to skip
   one). It takes about 10 minutes.
3. At the end, a zip of results appears on your Desktop. Open a new issue
   with the "SL 3 test results" form, attach the zip, and send it:
   https://github.com/pepeleedj/Rane-SL3-Macos-ARM-Driver/issues/new/choose
For a problem, "Diagnostico-Rane-SL3.command" (diagnostic) writes one text
file on your Desktop: attach it to a "Bug report" issue. Neither keeps
names, serial numbers or personal files.

========================================================================
  Credits: original idea and project by pepelee (PPLEE)
  Instagram: https://www.instagram.com/pepeleedj/ (@pepeleedj)
========================================================================
