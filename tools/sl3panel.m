// SPDX-License-Identifier: GPL-3.0-or-later
/*
 * sl3panel.m — Rane SL 3 status and control from the command line
 *
 * Works while CoreAudio / Serato is streaming: everything goes through the SL3Device HAL plug-in
 * ('sl3s' status, 'sl3h' commands, 'sl3i' input safety offset), which holds the box.
 *
 *   sl3panel [status]                    the box's and the driver's state
 *   sl3panel usb|thru [aux|left|right]   each deck's (or one deck's) output: USB audio or analogue thru
 *   sl3panel sens aux|left|right <mV>    a deck's phono sensitivity, 2.5-10 mV in 0.5 mV steps
 *                                        (kept in the box's EEPROM, as Rane's control panel does)
 *   sl3panel sr 44100|48000              the sample rate (through CoreAudio, so the HAL follows)
 *   sl3panel safety [ms]                 the input safety offset setting
 *   sl3panel stream [seconds] [aux|left|right]
 *                                        stream for that long (default 10 s): silence, or a quiet tone on one
 *                                        of the box's outputs (printed AUX, LEFT, RIGHT); each input's peak
 *                                        every second
 */
#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/usb/IOUSBLib.h>
#import "SL3Passthrough.h"
#include <sys/time.h>
#include <math.h>
#include <signal.h>
#include <stdatomic.h>

#ifndef SL3_VERSION
#error "SL3_VERSION is set by the Makefile, from VERSION"
#endif
#define kSL3PropStatus      'sl3s'
#define kSL3PropInSafety    'sl3i'

/* The control block: a block of six per deck, Aux, Left, Right (docs/SL3-COMMANDS.md). */
#define CTL_LINE_PHONO(d)   (d)                    /* 0-2 */
#define CTL_SENSITIVITY(d)  (3 + 6 * (d))          /* 3, 9, 15 */
#define CTL_SOURCE(d)       (3 + 6 * (d) + 5)      /* 8, 14, 20: 1 = USB, 0 = thru */
#define CTL_EXT_POWER       21
static const char *const kDeckNames[3] = { "aux", "left", "right" };
static const char *const kDeckLabels[3] = { "Aux       ", "Left Deck ", "Right Deck" };

#include "SL3Status.h"   /* the driver's status packet ('sl3s') */

/* An SL 3 is in the USB registry. The driver only lists its device while a box is attached, so this
   tells "no box" from "driver not loaded". */
static bool sl3_on_usb(void) {
    CFMutableDictionaryRef m = IOServiceMatching(kIOUSBDeviceClassName);
    if (!m) return false;
    int v = 0x1cc5, p = 0x0001;
    CFNumberRef vn = CFNumberCreate(NULL, kCFNumberIntType, &v);
    CFNumberRef pn = CFNumberCreate(NULL, kCFNumberIntType, &p);
    CFDictionarySetValue(m, CFSTR(kUSBVendorID), vn);
    CFDictionarySetValue(m, CFSTR(kUSBProductID), pn);
    CFRelease(vn); CFRelease(pn);
    io_service_t svc = IOServiceGetMatchingService(kIOMainPortDefault, m);
    if (!svc) return false;
    IOObjectRelease(svc);
    return true;
}

static int deck_index(const char *name) {
    for (int d = 0; d < 3; d++) if (strcmp(name, kDeckNames[d]) == 0) return d;
    return -1;
}

static void print_status(AudioObjectID dev) {
    /* Read the driver's status ('sl3s'). */
    AudioObjectPropertyAddress a = { kSL3PropStatus, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain };
    CFDataRef d = NULL;
    UInt32 sz = sizeof(d);
    if (AudioObjectGetPropertyData(dev, &a, 0, NULL, &sz, &d) != noErr || !d) {
        printf("Error: Could not read SL 3 status from CoreAudio HAL.\n");
        return;
    }
    SL3StatusPacket s;
    memset(&s, 0, sizeof s);
    CFIndex n = CFDataGetLength(d);
    memcpy(&s, CFDataGetBytePtr(d), (size_t)(n < (CFIndex)sizeof s ? n : (CFIndex)sizeof s));
    CFRelease(d);

    /* Print it; a box with no firmware running has no other status to show. */
    printf("==================================================\n");
    printf("  Rane SL 3 — Hardware & CoreAudio Status\n");
    printf("==================================================\n");
    printf("  USB Connected : %s\n", s.connected ? "YES" : "NO");
    printf("  Driver Build  : %s\n", s.debug_build ? "DEBUG" : "release");
    if (s.boot_mode) {
        printf("  Firmware      : NOT RUNNING — the box needs its firmware restored\n");
        printf("==================================================\n");
        return;
    }
    printf("  Streaming I/O : %s\n", s.streaming ? "ACTIVE" : "IDLE");
    printf("  Sample Rate   : %u Hz\n", s.sample_rate);
    /* The box's own rate (0x30), which can differ from the driver's if the box has reset it. */
    unsigned box_hz = 0;
    if (s.connected && sl3h_get_rate(dev, &box_hz)) printf("  Box Rate      : %u Hz\n", box_hz);
    printf("  Firmware Ver  : %u.%02u\n", s.version_maj, s.version_min);
    printf("  USB Link      : %s\n", s.usb_state == 2 ? "high speed" : s.usb_state == 1 ? "FULL SPEED (no audio: use a USB 2.0 port)" : "?");
    /* The USB serial string, which is the same on every SL 3 (the box has no per-unit serial). */
    printf("  Serial Number : %s\n", s.serial[0] ? (const char *)s.serial : "N/A");
    /* The phono sensitivities are only in the control block: ask the box. */
    uint8_t c[SL3_CONTROLS_LEN];
    bool have_c = s.connected && sl3h_get_controls(dev, c);
    for (int k = 0; k < 3; k++) {
        printf("  %s: %s  |  Mode: %-11s", kDeckLabels[k], s.phono[k] ? "PHONO" : "LINE ", s.thru[k] ? "ANALOG THRU" : "USB AUDIO");
        if (have_c) printf("  |  Phono sens: %.1f mV", 2.5 + 0.5 * c[CTL_SENSITIVITY(k)]);
        printf("\n");
    }
    printf("  Overload      : %u %u %u %u %u %u\n", s.overload[0], s.overload[1], s.overload[2], s.overload[3], s.overload[4], s.overload[5]);
    printf("  Ext. Power    : %u\n", s.ext_power);
    printf("  Captured Frms : %llu\n", s.cap_frames);
    printf("  Playback Frms : %llu\n", s.play_frames);
    if (s.in_safety_us) {
        printf("  Input Safety  : %g ms\n", s.in_safety_us / 1000.0);
        printf("  Early Read    : %s\n", s.early_read == 1 ? "working" : s.early_read == 2 ? "NOT WORKING (use an input safety offset of 8 ms)" : "not judged yet");
        printf("  Input Dropouts: %llu\n", s.in_dropouts);
        printf("  USB Hubs      : %u%s\n", s.hub_depth, s.hub_depth ? "" : " (connected directly)");
    }
    printf("==================================================\n");
}

static int usage(void) {
    printf("Usage: sl3panel [status | usb [aux|left|right] | thru [aux|left|right] |\n"
           "                sens aux|left|right <mV> | sr 44100|48000 | safety [ms] |\n"
           "                stream [seconds] [aux|left|right]]\n");
    return 2;
}

/* ---- "stream": a stream through the driver, for a test (the community test kit, docs/COMMUNITY-TESTING.md).
   Plays silence, or a quiet tone (440 Hz at -30 dBFS) on one output pair, and prints each input pair's peak
   once a second, so a cut-short run still shows what it saw (docs/TEST-DESIGN.md, goal 8). It takes the
   device's rate once, at the start: if the rate changes or the box goes away, it stops and says so, exit
   status 3 (goal 11). As the SL 4's sl4panel stream, with the SL 3's three pairs. */
#define STREAM_TONE_HZ     440.0
#define STREAM_TONE_DBFS   (-30.0)
#define STREAM_MAX_CH      16
#define STREAM_PAIRS       3
static _Atomic uint32_t g_peak_bits[STREAM_MAX_CH];   /* each input channel's peak since the last print, as float bits */
static int g_tone_ch = -1;                            /* the tone's first channel (0-based), -1 for silence */
static double g_tone_phase, g_tone_step;
static float g_tone_amp;
static _Atomic int g_stream_change;                   /* 1 the rate changed, 2 the device went away */
static volatile sig_atomic_t g_stream_stop;

static void stream_note_peak(int ch, float v) {
    uint32_t nb, cur;
    memcpy(&nb, &v, sizeof nb);
    cur = atomic_load_explicit(&g_peak_bits[ch], memory_order_relaxed);
    while (nb > cur && !atomic_compare_exchange_weak_explicit(&g_peak_bits[ch], &cur, nb,
                                                              memory_order_relaxed, memory_order_relaxed)) {}
}

static OSStatus stream_io(AudioObjectID d, const AudioTimeStamp *now, const AudioBufferList *in,
                          const AudioTimeStamp *in_time, AudioBufferList *out, const AudioTimeStamp *out_time,
                          void *ctx) {
    (void)d; (void)now; (void)in_time; (void)out_time; (void)ctx;
    int ch0 = 0;
    for (UInt32 i = 0; in && i < in->mNumberBuffers; i++) {
        const AudioBuffer *b = &in->mBuffers[i];
        UInt32 nc = b->mNumberChannels;
        if (nc && b->mData) {
            UInt32 frames = b->mDataByteSize / (nc * (UInt32)sizeof(float));
            const float *x = b->mData;
            for (UInt32 c = 0; c < nc && ch0 + (int)c < STREAM_MAX_CH; c++) {
                float pk = 0;
                for (UInt32 f = 0; f < frames; f++) {
                    float v = fabsf(x[f * nc + c]);
                    if (!(v <= pk)) pk = v;   /* a NaN is kept, to show */
                }
                stream_note_peak(ch0 + (int)c, pk);
            }
        }
        ch0 += (int)nc;
    }
    ch0 = 0;
    double phase = g_tone_phase;
    for (UInt32 i = 0; out && i < out->mNumberBuffers; i++) {
        AudioBuffer *b = &out->mBuffers[i];
        UInt32 nc = b->mNumberChannels;
        if (!nc || !b->mData) { ch0 += (int)nc; continue; }
        UInt32 frames = b->mDataByteSize / (nc * (UInt32)sizeof(float));
        float *y = b->mData;
        memset(y, 0, b->mDataByteSize);
        phase = g_tone_phase;
        for (UInt32 f = 0; f < frames; f++) {
            float v = g_tone_amp * (float)sin(phase);
            phase += g_tone_step;
            if (phase > 2 * M_PI) phase -= 2 * M_PI;
            for (int c = g_tone_ch; g_tone_ch >= 0 && c < g_tone_ch + 2; c++)
                if (c >= ch0 && c < ch0 + (int)nc) y[f * nc + (UInt32)(c - ch0)] = v;
        }
        ch0 += (int)nc;
    }
    g_tone_phase = phase;
    return noErr;
}

static OSStatus stream_listen(AudioObjectID d, UInt32 n, const AudioObjectPropertyAddress *a, void *ctx) {
    (void)d; (void)ctx;
    for (UInt32 i = 0; i < n; i++) {
        if (a[i].mSelector == kAudioDevicePropertyNominalSampleRate) atomic_store(&g_stream_change, 1);
        if (a[i].mSelector == kAudioDevicePropertyDeviceIsAlive) atomic_store(&g_stream_change, 2);
    }
    return noErr;
}

static void stream_on_signal(int sig) { (void)sig; g_stream_stop = 1; }

static double stream_rate(AudioObjectID dev) {
    AudioObjectPropertyAddress a = { kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal,
                                     kAudioObjectPropertyElementMain };
    Float64 hz = 0;
    UInt32 sz = sizeof hz;
    return AudioObjectGetPropertyData(dev, &a, 0, NULL, &sz, &hz) == noErr ? hz : 0;
}

/* The pair's printed name: AUX (channels 1-2), LEFT (3-4), RIGHT (5-6), as on the box's sockets. */
static const char *pair_name(int pair) {
    static const char *names[] = { "AUX", "LEFT", "RIGHT" };
    return pair >= 0 && pair < STREAM_PAIRS ? names[pair] : "?";
}

static int stream(AudioObjectID dev, double secs, int pair) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    double hz = stream_rate(dev);
    if (hz <= 0) { printf("Error: could not read the device's sample rate.\n"); return 1; }
    g_tone_ch = pair >= 0 ? pair * 2 : -1;
    g_tone_amp = (float)pow(10.0, STREAM_TONE_DBFS / 20.0);
    g_tone_step = 2 * M_PI * STREAM_TONE_HZ / hz;
    AudioObjectPropertyAddress ar = { kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal,
                                      kAudioObjectPropertyElementMain };
    AudioObjectPropertyAddress aa = { kAudioDevicePropertyDeviceIsAlive, kAudioObjectPropertyScopeGlobal,
                                      kAudioObjectPropertyElementMain };
    AudioObjectAddPropertyListener(dev, &ar, stream_listen, NULL);
    AudioObjectAddPropertyListener(dev, &aa, stream_listen, NULL);
    AudioDeviceIOProcID proc = NULL;
    if (AudioDeviceCreateIOProcID(dev, stream_io, NULL, &proc) != noErr || AudioDeviceStart(dev, proc) != noErr) {
        printf("Error: could not start a stream on the SL 3.\n");
        if (proc) AudioDeviceDestroyIOProcID(dev, proc);
        return 1;
    }
    signal(SIGINT, stream_on_signal);
    signal(SIGTERM, stream_on_signal);
    if (pair >= 0)
        printf("Streaming for %g s at %.0f Hz: a quiet tone (%.0f Hz, %.0f dBFS) on output %s; each input's peak every second.\n",
               secs, hz, STREAM_TONE_HZ, STREAM_TONE_DBFS, pair_name(pair));
    else
        printf("Streaming silence for %g s at %.0f Hz; each input's peak every second.\n", secs, hz);
    int rc = 0;
    struct timeval t0, t;
    gettimeofday(&t0, NULL);
    for (int tick = 1; ; tick++) {
        double elapsed;
        do {
            usleep(20000);
            gettimeofday(&t, NULL);
            elapsed = (double)(t.tv_sec - t0.tv_sec) + (t.tv_usec - t0.tv_usec) / 1e6;
        } while (elapsed < tick && elapsed < secs && !g_stream_stop && !atomic_load(&g_stream_change));
        int change = atomic_load(&g_stream_change);
        if (change == 1) {
            printf("Stopped at %.1f s: the SL 3's sample rate changed (it was %.0f Hz, now %.0f Hz). Run it again.\n",
                   elapsed, hz, stream_rate(dev));
            rc = 3; break;
        }
        if (change == 2) { printf("Stopped at %.1f s: the SL 3 went away.\n", elapsed); rc = 3; break; }
        char line[256];
        int o = snprintf(line, sizeof line, "%4.0f s  inputs (dBFS):", elapsed);
        for (int p = 0; p < STREAM_PAIRS; p++) {
            float pk = 0;
            for (int c = p * 2; c < p * 2 + 2; c++) {
                uint32_t nb = atomic_exchange(&g_peak_bits[c], 0);
                float v;
                memcpy(&v, &nb, sizeof v);
                if (!(v <= pk)) pk = v;
            }
            if (isnan(pk))      o += snprintf(line + o, sizeof line - o, "  %s NaN", pair_name(p));
            else if (pk <= 0)   o += snprintf(line + o, sizeof line - o, "  %s silent", pair_name(p));
            else                o += snprintf(line + o, sizeof line - o, "  %s %.1f", pair_name(p), 20 * log10(pk));
        }
        printf("%s\n", line);
        if (g_stream_stop) { printf("Stopped at %.1f s (interrupted).\n", elapsed); rc = 130; break; }
        if (elapsed >= secs) break;
    }
    AudioDeviceStop(dev, proc);
    AudioDeviceDestroyIOProcID(dev, proc);
    AudioObjectRemovePropertyListener(dev, &ar, stream_listen, NULL);
    AudioObjectRemovePropertyListener(dev, &aa, stream_listen, NULL);
    return rc;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc >= 2 && (strcmp(argv[1], "--version") == 0 || strcmp(argv[1], "-v") == 0)) {
            printf("sl3panel %s\n", SL3_VERSION);
            return 0;
        }
        /* No box on USB: say so before any CoreAudio call, so a run with no box never waits on coreaudiod
           or adds to its load (a slow or flooded coreaudiod can hold a client's first call for minutes). */
        if (!sl3_on_usb()) {
            printf("No SL 3 connected.\n");
            return 1;
        }
        /* Find the driver's device; without it, say why. */
        AudioObjectID dev = sl3h_find_device();
        if (dev == kAudioObjectUnknown) {
            printf("Error: an SL 3 is connected, but the SL 3 CoreAudio driver is not loaded in coreaudiod.\n");
            return 1;
        }
        /* No command, or "status": print the status. */
        if (argc < 2 || strcmp(argv[1], "status") == 0) {
            print_status(dev);
            return 0;
        }
        /* "usb" / "thru" [deck]: each deck's output source byte (1 = USB audio, 0 = analogue thru). */
        if (strcmp(argv[1], "usb") == 0 || strcmp(argv[1], "thru") == 0) {
            int only = argc >= 3 ? deck_index(argv[2]) : -1;
            if (argc >= 3 && only < 0) return usage();
            uint8_t v = strcmp(argv[1], "usb") == 0 ? 1 : 0;
            for (int k = 0; k < 3; k++) {
                if (only >= 0 && k != only) continue;
                if (!sl3h_set_controls(dev, CTL_SOURCE(k), 1, &v)) { printf("Error: the box did not answer.\n"); return 1; }
                printf("%s: %s\n", kDeckLabels[k], v ? "USB audio" : "analogue thru");
            }
        /* "sens" deck mV: the phono sensitivity, 0-15 for 2.5-10 mV. */
        } else if (strcmp(argv[1], "sens") == 0 && argc >= 4) {
            int k = deck_index(argv[2]);
            double mv = atof(argv[3]);
            int step = (int)lround((mv - 2.5) / 0.5);
            if (k < 0 || step < 0 || step > 15) return usage();
            uint8_t v = (uint8_t)step;
            if (!sl3h_set_controls(dev, CTL_SENSITIVITY(k), 1, &v)) { printf("Error: the box did not answer.\n"); return 1; }
            printf("%s: phono sensitivity %.1f mV\n", kDeckLabels[k], 2.5 + 0.5 * step);
        /* "sr": set the rate through CoreAudio, which changes the box's rate with it. */
        } else if (strcmp(argv[1], "sr") == 0 && argc >= 3) {
            Float64 sr = atof(argv[2]);
            AudioObjectPropertyAddress a = {
                kAudioDevicePropertyNominalSampleRate,
                kAudioObjectPropertyScopeGlobal,
                kAudioObjectPropertyElementMain
            };
            if (AudioObjectSetPropertyData(dev, &a, 0, NULL, sizeof(Float64), &sr)) { printf("Refused: 44100 or 48000.\n"); return 1; }
            printf("Set Sample Rate to %.0f Hz.\n", sr);
        } else if (strcmp(argv[1], "stream") == 0) {
            /* "stream [seconds] [aux|left|right]": silence, or a quiet tone on one output, with the inputs' peaks. */
            double secs = argc >= 3 ? atof(argv[2]) : 10;
            int pair = -1;
            if (argc >= 4) {
                pair = deck_index(argv[3]);
                if (pair < 0) return usage();
            }
            if (secs <= 0 || secs > 3600 || argc > 4) return usage();
            return stream(dev, secs, pair);
        } else if (strcmp(argv[1], "safety") == 0) {
            /* "safety [ms]": the input safety offset setting. The driver takes it only with nothing
               streaming, and sets the device up again with it (about half a second). */
            AudioObjectPropertyAddress a = { kSL3PropInSafety, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain };
            if (argc >= 3) {
                int us = (int)lround(atof(argv[2]) * 1000.0);
                CFNumberRef n = CFNumberCreate(NULL, kCFNumberIntType, &us);
                OSStatus e = AudioObjectSetPropertyData(dev, &a, 0, NULL, sizeof n, &n);
                CFRelease(n);
                if (e) {
                    printf("Refused (error %d): the setting must be 0.5 to 20 ms, with nothing streaming.\n", (int)e);
                    return 1;
                }
                printf("Input safety offset setting: %g ms.\n", us / 1000.0);
            } else {
                CFNumberRef n = NULL;
                UInt32 sz = sizeof n;
                int us = 0;
                if (AudioObjectGetPropertyData(dev, &a, 0, NULL, &sz, &n) || !n) {
                    printf("This driver has no input safety offset setting.\n");
                    return 1;
                }
                CFNumberGetValue(n, kCFNumberIntType, &us);
                CFRelease(n);
                printf("Input safety offset setting: %g ms.\n", us / 1000.0);
            }
        } else {
            /* LINE/PHONO is a physical switch per deck: reported in the status, not settable */
            return usage();
        }
    }
    return 0;
}
