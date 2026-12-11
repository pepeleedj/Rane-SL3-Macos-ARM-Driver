# Releasing

How a maintainer cuts a release of the SL 3 driver: the version, the installers, the tag and the GitHub
release. Contributors don't need this: their pull requests leave the version and the committed installers
alone (CONTRIBUTING.md, section 9).

A release goes through a pull request like any other change. The PR carries the version bump and the
rebuilt installers, and is tested before it is merged; the tag and the GitHub release are made from the
merge commit afterwards.

## 1. Choose the version

`MAJOR.MINOR.PATCH`: the patch number for fixes only, the minor number when something is added (a tool,
an option, a status field), the major number for a change users must act on.

## 2. Bump it, and close the CHANGELOG section

`VERSION` is the one source of the version, and the only file a release changes besides the CHANGELOG.
The Makefile passes it to the driver and `sl3panel` (`-DSL3_VERSION`). `Installer/build-pkg.sh`,
`tools/install-sl3.sh` (`make install`) and `tools/controlpanel/build-app.sh` stamp it into the
Info.plists they install or package; the repo copies (`plugin/Device-Info.plist`,
`tools/controlpanel/Info.plist`) hold `0.0.0`. All of them stop if `VERSION` is missing.

```
echo X.Y.Z > VERSION
git grep -n 'OLD' -- ':!CHANGELOG.md' ':!docs'     # nothing should be left
```

In `CHANGELOG.md`, turn `## [Unreleased]` into `## [X.Y.Z] — unreleased`, and put a new, empty
`## [Unreleased]` above it. The date goes in just before the merge (step 4). Commit this on its own
("Version X.Y.Z").

## 3. Build and check the installers

```
make package        # build/RaneSL3-macOS-Universal.pkg and build/Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip
```

`build-pkg.sh` builds everything from source (the release driver, no debug code), fills the version into
the installer's pages, and draws the installer's background. On macOS 27, `pkgbuild` prints "write:
Permission denied" four times on every build, even for a one-file payload; it exits 0 and the package
checks out, so the lines are harmless. `make package` then runs `tools/check-package.sh` (checks 3, 5, 6,
7, 8, 9, 11, 12, 13 and 14 of the list the four drivers share: every binary's architectures, macOS and
signature in every slice; every script parsing in macOS's own `/bin/bash`; the tools and the zip's
contents; the language checks of `docs/LOCALISATION.md`; hwtest's and the kit's prompts; the one-line
CHANGELOG; the commands' screen clear; the download's layout), and fails if one does. Among the language
checks: that the English commands' ui-lang snippet speaks Spanish only when an `Español/` command runs it,
that every copy is the same and prints each message in both languages, and that
`Diagnostic-Capture.command` is English only (check 8); that `README.txt` and `Español/LEEME.txt` each
name the other and every command in its language (check 9); and that the zip is the download layout
exactly (one folder, `Rane-SL3-Installer`), with each `Español/` command only setting the language and
running its English twin (check 14).

Go on only if the last line `make package` prints is `check-package: PASS`. Never pipe `make package` through
`grep`, `tee` or `head`: the pipe hides its exit status (`docs/TEST-DESIGN.md`, goal 13).

Before committing the result, check it:

```
pkgutil --expand-full build/RaneSL3-macOS-Universal.pkg /tmp/pkgcheck
P=/tmp/pkgcheck/RaneSL3-Core.pkg/Payload
find "$P" -type f                                   # 17 files: driver, Sl3Api, kext Info.plist, app (with its firmware script), 3 tools
defaults read "$P/Library/Audio/Plug-Ins/HAL/SL3Device.driver/Contents/Info.plist" CFBundleShortVersionString
defaults read "$P/Applications/SL 3 Control Panel.app/Contents/Info.plist" CFBundleShortVersionString
"$P/usr/local/bin/sl3panel" --version
# Every binary: both architectures, and the macOS it needs (12.0, the app included). A build host's SDK
# default would show here as a newer minos.
find "$P" -type f -exec sh -c 'file -b "$1" | grep -q Mach-O || exit 0; printf "%s: %s, minos %s\n" "${1#$2}" \
    "$(lipo -archs "$1")" "$(vtool -show-build "$1" | awk "/minos/{print \$2}" | sort -u | tr "\n" " ")"' _ {} "$P" \;
strings "$P/Library/Audio/Plug-Ins/HAL/SL3Device.driver/Contents/MacOS/SL3Device" | grep -c 'DBG '   # 0: a release build
grep -h 'class="sub"' /tmp/pkgcheck/Resources/*/Welcome.html                            # X.Y.Z in English and Spanish
unzip -l build/Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip   # Rane-SL3-Installer/, with Español/, tools/firmware and tools/kit
```

The zip takes `tools/firmware` from the files git tracks, so no extracted firmware (Rane's) can get into
it. Then copy the results over the committed installers and commit them on their own:

```
cp build/RaneSL3-macOS-Universal.pkg Installer/
cp build/Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip .
```

## 4. Test, and raise the pull request

Test the package you committed in step 3 with one validation run (`tools/validate.sh`; `docs/TEST-DESIGN.md`,
goal 1a). Before it: the box attached and a released package installed once. It starts by listing the setup
(the loopback cable, LEFT (3-4) Out L to LEFT (3-4) In L, with the LEFT (3-4) LINE/PHONO switch on LINE), says
when the steps at the box come and how long the run takes, and waits for Return; it then asks for
administrator approval once and checks the setup.

    make validate ARGS="--package Installer/RaneSL3-macOS-Universal.pkg"

It installs the debug build and runs hwtest (which covers both rates by itself) and the extra checks, then
installs the package and runs hwtest again with the steps at the box last, checks the driver's log, and prints
one summary. It must end in `PASS`. When the release changes the audio, rate or thru path, add Serato DJ Pro 2.5.5:
`ARGS="--package Installer/RaneSL3-macOS-Universal.pkg --serato"`. Paste the summary into the PR description:
it gives the test configuration and what wasn't tested. The run's output and the driver's log stay in
`build/validate-<date>-<time>/`.

Then run the test kit once from the zip, as a tester would:

    D=$(mktemp -d) && ditto -x -k Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip "$D" && open "$D/Rane-SL3-Installer/Test-Kit.command"

Just before merging, set the version's CHANGELOG date to the day of the merge. Merge it when it is ready.

## 5. Tag the merge commit and publish the release

After the merge, check the merge commit holds what was tested, then tag it. Tags are annotated and
signed, like the commits.

```
git fetch upstream
C=$(gh pr view N -R pepeleedj/Rane-SL3-Macos-ARM-Driver --json mergeCommit -q .mergeCommit.oid)
git diff --stat $C origin/<release branch>          # nothing: the merge holds the tested tree
git tag -s vX.Y.Z $C -m "Release X.Y.Z ..."          # a few lines on what the release brings
git tag -v vX.Y.Z
git push upstream vX.Y.Z
git push origin vX.Y.Z
```

The release's files come from the merge commit, so they are exactly what is committed. Its notes are an
install line, the version's CHANGELOG section and the files' SHA-256:

```
D=$(mktemp -d)
git show $C:Installer/RaneSL3-macOS-Universal.pkg > $D/RaneSL3-macOS-Universal.pkg
git show $C:Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip > $D/Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip
{ echo '**Install:** download `Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip`, unzip it and open the `Rane-SL3-Installer` folder: `README.txt` says which command to run (`Install.command`, then `Test-Kit.command` to help test, or `Diagnostic-Capture.command` if something is wrong). En español: la carpeta `Español` (`LEEME.txt`). Universal (Apple Silicon and Intel).'
  echo
  echo '**If macOS blocks it** (macOS 15 and later): click "Done", then open System Settings → Privacy & Security, scroll down to Security, and click "Open Anyway" beside the message about the command. If macOS asks for your password or Touch ID, give it. macOS asks once more, with three buttons: click "Open Anyway". macOS 12 to 14: right-click the command → Open, then Open.'
  echo
  git show $C:CHANGELOG.md | awk '/^## \[X\.Y\.Z\]/{f=1;next} /^## \[/{if(f)exit} f'
  echo; echo '**SHA-256**'; echo '```'
  (cd $D && shasum -a 256 RaneSL3-macOS-Universal.pkg Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip)
  echo '```'; } > $D/notes.md
gh release create vX.Y.Z -R pepeleedj/Rane-SL3-Macos-ARM-Driver --verify-tag \
    --title "Rane SL 3 driver X.Y.Z" --notes-file $D/notes.md \
    $D/RaneSL3-macOS-Universal.pkg $D/Rane-SL3-Installer-Mac-M1-M2-M3-M4.zip
```

Check that what GitHub serves is what was committed:

    gh release download vX.Y.Z -R pepeleedj/Rane-SL3-Macos-ARM-Driver -D $D/check
    (cd $D/check && shasum -a 256 *)        # the same two lines as the notes'

The README's download links use `releases/latest/download/<file>`, so they serve the new release as soon as
it is published; the file names must stay the same.

## 6. Install it

Install the released package on a Mac with a box (`open Installer/RaneSL3-macOS-Universal.pkg`) and check
that it took: `pkgutil --pkg-info com.pepelee.ranesl3.driver` shows the version, the installed binaries are
the package's, and the log shows `SL3Device X.Y.Z (release) AudioServerPlugIn Initialized` with the box
connected.

Installing and uninstalling restart `coreaudiod`, with `AirPlayXPCHelper` (one left running can keep the new
`coreaudiod` busy: `sudo tools/restart-audio.sh`).
