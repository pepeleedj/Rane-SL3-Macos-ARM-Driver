CC = clang
ARCH = -arch arm64 -arch x86_64
VERSION ?= $(shell tr -d '[:space:]' < VERSION)
ifeq ($(VERSION),)
$(error no version: VERSION is missing or empty)
endif
CFLAGS = -fobjc-arc -O2 -mmacosx-version-min=12.0 -DSL3_VERSION=\"$(VERSION)\"
# make plugin DEBUG=1 builds the driver with its streaming diagnostics and its debug commands
# (tools/latency/bin/sl3dbg: test hooks); make install DEBUG=1 also installs it
PLUGIN_DEFS = $(if $(DEBUG),-DSL3_DEBUG=1)

all: plugin api panel dump flash controlpanel

plugin:
	$(CC) $(ARCH) -bundle $(CFLAGS) $(PLUGIN_DEFS) -framework Foundation -framework CoreAudio -framework IOKit -framework IOUSBHost plugin/SL3Device.m -o SL3Device
	tools/check-kernel-buffers.sh SL3Device

# every buffer the driver and sl3flash hand to the kernel is page-safe: the transaction lists aligned in
# the built driver (check-txlists, docs/SL3-AUDIO-ENGINE.md bug catalogue entry 31), and no IO buffer
# made on the heap (AGENTS.md, "Platform lessons"); make plugin runs it too
check-kernel-buffers:
	tools/check-kernel-buffers.sh SL3Device

# the transaction lists' alignment alone (part of check-kernel-buffers)
check-txlists:
	tools/check-txlists.sh SL3Device

# build the driver and install it into the installed driver bundle, then restart coreaudiod
# (tools/install-sl3.sh; asks for administrator approval). The release package must be installed first.
# make install DEBUG=1 installs a debug build; make install puts a release build back.
install: plugin
	sudo tools/install-sl3.sh

api:
	$(CC) $(ARCH) -dynamiclib $(CFLAGS) -install_name /Library/Frameworks/Sl3Api.framework/Versions/A/Sl3Api -current_version $(VERSION) -compatibility_version 1.0.0 -framework Foundation -framework CoreAudio -framework IOKit -Iplugin tools/Sl3Api.m -o Sl3Api

panel:
	$(CC) $(ARCH) $(CFLAGS) -framework Foundation -framework CoreAudio -framework IOKit -Itools -Iplugin tools/sl3panel.m tools/SL3Passthrough.m -o sl3panel

dump:
	$(CC) $(ARCH) $(CFLAGS) -Itools -framework Foundation -framework CoreAudio tools/sl3dump.m tools/SL3Passthrough.m -o sl3dump

flash:
	$(CC) $(ARCH) $(CFLAGS) -Itools -framework Foundation -framework CoreAudio -framework IOKit -framework IOUSBHost tools/firmware/sl3flash.m tools/SL3Passthrough.m -o sl3flash

# flashargstest: sl3flash's argument rules (exactly one action, and the options that go with it), on a
# build that stops after parsing them: reads no image and touches no device (tools/firmware/test-sl3flash-args.sh);
# and the lens-40 guard against an attached Rane device, against a stand-in ioreg (tools/firmware/test-rane-attached.sh)
flashargstest:
	tools/firmware/test-sl3flash-args.sh
	tools/firmware/test-rane-attached.sh

# flashimagetest: sl3flash refuses an image that isn't Rane's known build, with a copy of the installed image
# changed here (tools/firmware/test-sl3flash-unknown-image.sh). It runs the real sl3flash, so only with no
# Rane device attached: the lens-40 guard stops it otherwise.
flashimagetest:
	tools/firmware/test-sl3flash-unknown-image.sh

# mixtest: what the driver does to the clients' mix (plugin/SL3Mix.h: data that isn't audio silenced,
# the conversion to the box's samples), on the host: no box needed (tools/test-mix.c)
mixtest:
	@T=$$(mktemp -d) && $(CC) -O2 -Wall -Werror -Iplugin tools/test-mix.c -o $$T/test-mix && $$T/test-mix; rc=$$?; rm -rf $$T; exit $$rc

# SL 3 Control Panel.app (SwiftUI, universal, macOS 12+), in the repository root
controlpanel:
	tools/controlpanel/build-app.sh

# the installer package and download zip, built into build/ (VERSION=x.y.z, default from VERSION); then
# their language checks (tools/check-package.sh: the installer's English and Spanish pages and title, the
# end-user scripts' messages, the instructions in both languages). Installs nothing.
package:
	Installer/build-pkg.sh $(VERSION)
	tools/check-package.sh build/RaneSL3-macOS-Universal.pkg

# sl3apitest: checks Sl3Api as Serato DJ Pro 2.5.5 uses it (run the x86_64 slice with arch -x86_64)
apitest:
	$(CC) $(ARCH) -O2 tools/sl3apitest.c -o sl3apitest

# latency and glitch test tools (tools/latency/README.md), built into tools/latency/bin
LATENCY_TOOLS = rtlat sinetest chtone chrec devprobe setrate sl3dbg volctl meters startcheck memload
latency: $(addprefix tools/latency/bin/,$(LATENCY_TOOLS))

tools/latency/bin/%: tools/latency/%.c tools/latency/common.h
	@mkdir -p tools/latency/bin
	$(CC) -O2 -framework CoreAudio -framework CoreFoundation -framework AudioToolbox $< -o $@

# a whole validation pass in one window (tools/validate.sh, docs/TEST-DESIGN.md goal 1a): it installs the
# debug build and then the release package itself (it asks for administrator approval once), captures the
# driver's log, runs every automatic check, the steps at the box last, and prints one summary. It opens with
# the setup and when you're needed (measured times), and checks the setup before the long automatic part; the
# package installed once before. ARGS="--package <pkg>" tests a given package, "--serato" adds a Serato DJ Pro 2.5.5
# step, "--no-physical" leaves out the steps at the box. SL3_EEPROM_IMAGE=<image> adds the EEPROM check first.
validate: panel apitest latency dump flash
	tools/validate.sh $(ARGS)

# the hardware tests in one run (tools/hwtest.sh), on the installed driver with a box attached
# (install a debug build first, make install DEBUG=1, to also run the debug-only tests):
#   make hwtest ARGS="--loopback"   with the loopback cable in (Left Deck Out L to In L); add
#                                   --no-physical to skip the steps that need someone at the box
#                                   (each deck's LINE/PHONO switch, unplug and replug)
hwtest: panel apitest latency flash
	tools/hwtest.sh $(ARGS)

clean:
	rm -f SL3Device Sl3Api sl3panel sl3apitest sl3dump sl3flash
	rm -rf tools/latency/bin "SL 3 Control Panel.app" build

.PHONY: all plugin check-kernel-buffers check-txlists install api panel dump flash flashargstest flashimagetest controlpanel package apitest latency hwtest validate clean mixtest
