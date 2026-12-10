# mac-purr

A small Swift CLI that makes a MacBook’s built-in Force Touch trackpad feel like a cat purring. It does not use the speakers or play a recording.

## Build and run

Requires a MacBook with a built-in Force Touch trackpad and Xcode or the Command Line Tools (`xcode-select --install`). No third-party dependencies.

```sh
git clone https://github.com/aaronyw/mac-purr.git
cd mac-purr
./build.sh
./.build/mac-purr               # 3 seconds
./.build/mac-purr --seconds 10  # whole seconds, 1–30
```

Rest a finger lightly on the trackpad without pressing. After building, double-click **Play Cat Purr.command** for a two-second lead-in. Stop with Ctrl+C in Terminal.

```sh
./.build/mac-purr --original --seconds 5  # compare with the original 27 Hz pattern
./.build/mac-purr --dry-run               # validate the pattern without vibrating
./.build/mac-purr --probe                 # check the actuator without vibrating
./tests/smoke.sh
```

Short bursts of a 180 Hz carrier create the tactile buzz. The default pattern gently wanders between 30 and 32 pulses per second. Each playback varies the breath length and strength slightly, while the 180 Hz carrier remains unchanged. The software caps the level at 30% of the actuator API’s normalized strength range.

This uses the private, undocumented macOS MultitouchSupport framework and may break on a future update. Built and checked on an Apple silicon MacBook Pro running macOS 26.6.2. No support is claimed for external trackpads or other machines.

## Credit and license

Inspired by [nospeaker](https://github.com/os6/nospeaker) by **Cody Collier**. The actuator signatures and waveform dictionary are adapted from that project; the purr patterns and CLI were written separately. The original copyright notice and MIT license are retained in [LICENSE](LICENSE).
