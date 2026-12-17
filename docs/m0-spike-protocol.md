# Safe Seeing — M0 De-Risk Spike

**A standalone, runnable protocol for Deborah Gracias Togbe**

| | |
| :--- | :--- |
| Version | 1.0 — 17 December 2026 |
| Written by | mobile engineer, Safe Seeing |
| Machine | Intel i7 Mac mini (2018), macOS Sequoia 15.x, Xcode 16.4 |
| Device under test | owner's iPhone 14 |
| Account | free Apple ID (Personal Team) |
| Time budget | ~2 working days (half a day setup, half a day conversion, one day measuring) |

You do not need to have seen any of our code or documents. Everything you need is in this file, plus the links in §12. If something here contradicts what you see on the Mac, the Mac wins — record it and tell us.

---

## 0. Read this first

**What this document is.** A protocol: instructions for what to build, what to measure and how to record it. It is not a results report. Every measurement field is blank (`________`) because nothing in it has been run on hardware yet.

**What has actually been checked, and what has not.** This matters, because a previous engineer on this project was removed for presenting unverified numbers as results. Please hold to the same standard we do:

- **Documented facts** below are cited inline and were checked against the source on the date given (Apple's release notes, the whisper.cpp README, the NudeNet repo, PyPI). They are labelled *documented*.
- **Nothing in this document has been run end-to-end on an iPhone or on this Mac mini.** No RTF, no thermal number, no conversion result exists yet. If a number appears in our old notes, treat it as an estimate, not a measurement.
- **The Swift timing snippet in §7.4 has not been compiled.** It is a pattern to adapt to the demo app, not a drop-in file. Expect a short compile/debug pass.
- **Anything you cannot make work: record the exact error and stop.** Do not estimate a number, and do not report a run as successful when it was partial. A clean "this failed with this error" is a genuinely useful result — it is one of the three risks we are testing.

**The rule for your report.** Every number you hand back must come with (a) the command or on-screen action that produced it, and (b) the raw output or log file. If you did not run it, write "not run".

---

## 1. What you are testing, and the decision it produces

Safe Seeing turns an R-rated film into a kid-safe one by removing violence, gore, nudity and profanity. The product will do this **on the user's phone** — detection runs locally, filtering happens during playback, no edited copy is ever written to disk. That is the legally safe model (Family Movie Act / ClearPlay) and it costs us nothing per movie.

The first slice is **profanity only**: run speech-to-text (OpenAI's `whisper` `base` model, via `whisper.cpp`) over the film's audio track, find the swear words, mute them at playback.

Before we spend ~8 weeks building it, we are checking the three things that could kill the idea on real hardware:

| Risk | Question | Measured by |
| :--- | :--- | :--- |
| **R1 Speed** | Can an iPhone 14 transcribe a 2-hour film in well under an hour? | 4a — real-time factor (RTF) |
| **R2 Heat** | Does the phone slow down badly when it runs hot for 30 minutes? | 4b — thermal degradation |
| **R3 Background limits** | Can iOS keep a long scan alive, or must the user keep the app open? | 4c — background persistence |
| **(R4) Conversion integrity** | Does the CoreML conversion of the model still produce the same answers? | 4d — fidelity checks |

The output is a **GO / NO-GO** on the 8-week build (Milestone 1). A NO-GO is a real, acceptable outcome: it saves two months.

**What is deliberately out of scope.** Real-time filtering while a movie streams from a TV — that needs dedicated hardware and is blocked by DRM; it is a different business and is not on the roadmap. Ignore it.

---

## 2. Prerequisites

### 2.1 The kit

- **Intel i7 Mac mini (2018)** — the build and conversion machine. This machine has **no Apple Neural Engine** (ANE), so it is only a build host; all the performance numbers come from the iPhone.
- **iPhone 14** — the measurement device. The owner's phone.
- **USB-C to Lightning cable** — to connect the iPhone to the Mac. A charge-only cable will not work; it must carry data.
- **~30 minutes of speech audio you own** (a podcast, an audiobook, or the audio track of a film). See §3.
- **~10 GB free disk** on the Mac (Xcode is large) and **~2 GB free** on the iPhone.

### 2.2 Accounts — no money needed

You need an ordinary **Apple ID**, nothing else. Do **not** buy the $99/year Apple Developer Program: it is only required for App Store and TestFlight distribution, which this spike does not do.

1. Xcode → **Settings** (⌘,) → **Accounts** → **+** → **Apple ID** → sign in.
2. That gives you a **Personal Team** for local signing, which you will select in §7.3.
3. **Caveat:** with a free account a build installed on a device **expires after 7 days** and must be re-deployed from Xcode. That is fine for this spike — just rebuild if you hit it. Free accounts also cap you at 3 apps per device and 10 App IDs per week.

### 2.3 Before you touch anything: the iOS gate (do this first, it takes 2 minutes)

**Why:** Xcode 16.4 ships the iOS 18.5 SDK (*documented* — [Apple, Xcode 16.4 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-16_4-release-notes): "Xcode 16.4 includes SDKs for iOS 18.5, iPadOS 18.5, tvOS 18.5, watchOS 11.5, macOS Sequoia 15.5, and visionOS 2.5"). It can install and debug apps on devices running **iOS 18.5 and earlier**. It cannot deploy to a phone on a newer major iOS. A phone that has been updating itself normally will be on **iOS 26.x** — note that Apple jumped its numbering from iOS 18 to iOS 26, so there is no "iOS 19"; if you see 26, that is the current release and it is *too new for Xcode 16*.

**Check it:**

1. On the iPhone: **Settings → General → About → "iOS Version"**. Write down the full version, e.g. `18.6.2` or `26.1`.
2. Immediately stop it updating again: **Settings → General → Software Update → Automatic Updates** → turn **off** both "Download iOS Updates" and "Install iOS Updates".
3. Write it here: iPhone iOS version = `________` (also record **Settings → General → About → Model Name** = `________`).

**Then follow the branch that matches:**

| What the phone says | What to do |
| :--- | :--- |
| **iOS 18.x or earlier** | Good. Continue to §2.4 and run the whole protocol with **Xcode 16.4**. This is the path everything below is written for. |
| **iOS 26.x or later** | Xcode 16.4 cannot deploy to it. Before calling it a blocker, try §2.3a — you may still be able to finish. |

#### 2.3a If the phone is on iOS 26 or later

The reason we assumed a blocker is that Xcode 16.4 is the newest Xcode we believed this Mac could run. That assumption is worth testing rather than trusting:

1. **Check what macOS this Mac can run.** Apple menu → **System Settings → General → Software Update**. If it offers **macOS Tahoe 26**, install it.
2. **Then check whether Xcode 26 will install.** Open the **App Store**, search **Xcode**. Apple documents Xcode 26 as requiring "a Mac running macOS Sequoia 15.6 or later" (*documented* — [Apple, Xcode 26 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-26-release-notes)), which in principle includes an Intel Mac on Sequoia. Whether the App Store actually offers Xcode 26 to this 2018 Intel mini is **not verified by us** — check the listing.
   - If Xcode 26 installs and launches: **run this entire protocol with Xcode 26 instead of 16.4.** Nothing else changes — the demo app in §7 targets Swift 5.0 / iOS 16.1 and builds fine on newer Xcode. Record the Xcode version you used.
   - If the App Store refuses, or Xcode 26 will not launch on this Mac: **that is the wall.** Stop, and report it (§10). Completing Stage B needs an Apple Silicon Mac (any M-series, running macOS Tahoe with Xcode 26).
3. **Do not attempt to downgrade the owner's phone.** Apple stops signing older iOS versions shortly after a release, so it usually is not possible, it wipes the device, and it is the owner's phone — not a decision for us to take. Report the version and stop.

### 2.4 Set up macOS and Xcode

1. **Update macOS** to the newest version it will accept: **System Settings → General → Software Update**. On this machine expect **Sequoia 15.x**.
2. **Install Xcode 16.x.** Try the Mac App Store first (search "Xcode"). If the store offers only a newer major that this Mac cannot run, download it from Apple's [More downloads page](https://developer.apple.com/download/all/) (free Apple ID sign-in). Which Xcode your macOS supports:

   | macOS installed | Newest Xcode it runs |
   | :--- | :--- |
   | Sequoia 15.3 or later | **Xcode 16.4** (use this) |
   | Sequoia 15.2 | Xcode 16.3 |
   | Sequoia 15.0–15.1 | Xcode 16.0–16.2 |
   | Sonoma 14.5 or later | Xcode 16.0–16.2 |

3. Open Xcode once and let it install its additional components when prompted.
4. In Terminal, install the command-line tools and accept the licence:
   ```bash
   xcode-select --install
   sudo xcodebuild -license accept
   sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer
   ```
   (The third line matters: without it, whisper.cpp's build scripts can fail with "iphoneos is not an iOS SDK".)
5. Check it:
   ```bash
   xcodebuild -version          # expect "Xcode 16.4" and a Build version
   sw_vers                       # expect ProductVersion 15.x
   ```

### 2.5 Install Homebrew, Python 3.11 and the conversion tools

whisper.cpp's CoreML conversion path recommends **Python 3.11** (*documented* — [whisper.cpp README, "Core ML support"](https://github.com/ggml-org/whisper.cpp)). On this Intel Mac you must install the **x86_64** Miniconda, not the Apple-silicon one.

```bash
# 1. Homebrew (skip if `brew --version` already works)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 2. ffmpeg (to make the test clip) and cmake (to build whisper.cpp)
brew install ffmpeg cmake

# 3. Python 3.11 via Miniconda — note MacOSX-x86_64, NOT arm64
curl -fsSL https://repo.anaconda.com/miniconda/Miniconda3-latest-MacOSX-x86_64.sh -o ~/miniconda.sh
bash ~/miniconda.sh -b -p ~/miniconda3
~/miniconda3/bin/conda init zsh
# open a NEW Terminal window, then:
conda create -n py311-whisper python=3.11 -y
conda activate py311-whisper

# 4. Conversion dependencies
pip install --upgrade pip
pip install ane_transformers openai-whisper coremltools onnxruntime onnx
```

**Verify you got Intel wheels** (this is the single most likely place to go wrong on this Mac):

```bash
python --version                                   # expect Python 3.11.x
python -c "import platform; print(platform.machine())"   # MUST print: x86_64
pip show coremltools | grep -i version             # expect 9.x
```

- **coremltools 9.0 is correct here** (*documented* — [PyPI](https://pypi.org/project/coremltools/): `coremltools-9.0-cp311-none-macosx_10_15_x86_64.whl` exists). Do not downgrade it.
- If `platform.machine()` prints `arm64`, you installed the wrong Miniconda; delete `~/miniconda3` and redo step 3 with the `x86_64` URL.

### 2.6 Record the environment (fill in as you go)

| Tool | Version installed |
| :--- | :--- |
| macOS | `________` |
| Xcode | `________` |
| Python | `________` |
| coremltools | `________` |
| ffmpeg | `________` |
| Mac model / chip | `________` (Apple menu → About This Mac) |
| iPhone model | `________` |
| iPhone iOS version | `________` |

---

## 3. Step 1 — make the 30-minute test clip

The benchmark is "how long does it take to transcribe 30 minutes of audio", so we need a known-length clip. Use something you own.

```bash
# Extract 30 minutes (1800 s) of mono 16 kHz WAV. Replace input.mp4 with your file.
# 16 kHz mono is REQUIRED by whisper.cpp.
ffmpeg -i input.mp4 -vn -ac 1 -ar 16000 -t 1800 ~/clip30min.wav

# Confirm duration and format:
ffprobe -v error -show_entries format=duration,stream=sample_rate,channels \
  -of default=noprint_wrappers=1 ~/clip30min.wav
```

Record: clip duration = `________` s; sample rate = `________` Hz; channels = `________`; source file = `________`.

Expect the WAV to be about **57 MB** (16 kHz × 16-bit × 1800 s). If it is a few hundred KB, the `-t` or the input is wrong — check with `ffprobe` before going further.

> A clip with some swearing in it is a bonus (you can eyeball the transcript later), but for timing any clear speech works.

---

## 4. Step 2 — convert whisper `base` to CoreML

This follows the whisper.cpp README's "Core ML support" section. The CoreML model only replaces the **encoder**; the decoder still comes from the `ggml-base.bin` file. You need both.

```bash
cd ~
git clone https://github.com/ggml-org/whisper.cpp
cd whisper.cpp

# Download the ggml base model → models/ggml-base.bin
./models/download-ggml-model.sh base

# Generate the CoreML encoder (downloads HF weights, converts, compiles with xcrun coremlc)
./models/generate-coreml-model.sh base
#   → produces models/ggml-base-encoder.mlmodelc

# Build whisper.cpp with CoreML support
cmake -B build -DWHISPER_COREML=1
cmake --build build -j --config Release
```

The conversion step downloads a few hundred MB and takes a while on this machine. **If it errors on the Intel Mac**, the likely culprit is the `--optimize-ane True` flag (a conversion-time graph transform — it should not need an ANE, but this is *unverified* on Intel). Fallback:

```bash
# Edit models/generate-coreml-model.sh and remove " --optimize-ane True"
# from the convert-whisper-to-coreml.py call, then re-run:
./models/generate-coreml-model.sh base
```

**Verify the model loads and CoreML is actually on:**

```bash
./build/bin/whisper-cli -m models/ggml-base.bin -f samples/jfk.wav
```

Success looks like **both** of these in the output:
1. `whisper_init_state: Core ML model loaded`
2. `COREML = 1` in the `system_info:` line

Copy those two lines into your report. If you see `COREML = 0`, or a load error, that is a conversion failure — record the exact error text and go to §11.

---

## 5. Step 3 — convert NudeNet `320n` to CoreML

NudeNet is the nudity detector: a YOLOv8n-based model with a 320×320 input ([NudeNet repo](https://github.com/notAI-tech/NudeNet)). It is not needed for the profanity slice, but it is the second model the product depends on, so we test its conversion now while the machine is set up. The six classes we act on are `BUTTOCKS_EXPOSED`, `FEMALE_BREAST_EXPOSED`, `FEMALE_GENITALIA_EXPOSED`, `MALE_BREAST_EXPOSED`, `ANUS_EXPOSED`, `MALE_GENITALIA_EXPOSED` (that list comes from our cloud pipeline, [`nsfw_detector.py`](https://github.com/azplus2019-png/safe-seeing-project-upload/blob/main/nsfw_detector.py)).

**Use the Ultralytics export path — it is the maintained one.** Our earlier draft used `coremltools.converters.onnx`, which has since been deprecated and then removed from coremltools; on coremltools 9 expect that call to fail with an `AttributeError`.

```bash
cd ~
mkdir -p nudenet_coreml && cd nudenet_coreml

# 1. The PyTorch weights
curl -L -o 320n.pt https://github.com/notAI-tech/NudeNet/releases/download/v3.4-weights/320n.pt

# 2. The ONNX build of the same model — kept as the reference for the accuracy check in §8.4
curl -L -o 320n.onnx https://github.com/notAI-tech/NudeNet/releases/download/v3.4-weights/320n.onnx

# 3. Export to CoreML via Ultralytics
pip install ultralytics
yolo export model=320n.pt format=coreml nms=False
#   → produces 320n.mlpackage
```

**Verify the CoreML model loads and print its input/output spec** — you need these names and shapes for the comparison script:

```bash
python - <<'PY'
import coremltools as ct
m = ct.models.MLModel("320n.mlpackage")
print(m.get_spec().description)
PY
```

Copy the printed input name + shape (expect an image input around `1×3×320×320`) and the output name(s) + shape into your report.

**If the export fails**, record the exact error and the op it names. That is risk R4 showing up, and it is a finding, not a mistake on your part. Do not switch to a different detector to make the number come out nicer.

---

## 6. Step 4 — Stage A: a Mac smoke test (informational only)

**Important:** this Mac has no Neural Engine, so this run uses the CPU. It proves the converted model loads and transcribes sensibly. **Its speed number is not the answer to R1** — the iPhone number in §7 is. Do not report the Mac RTF as a result.

```bash
cd ~/whisper.cpp
time ./build/bin/whisper-cli -m models/ggml-base.bin -f ~/clip30min.wav --no-timestamps
```

Record (for the report, clearly labelled "Mac CPU, informational"):
- Wall-clock time = `________` s
- whisper-cli's reported encode time = `________` ms
- whisper-cli's reported total time = `________` ms
- Mac RTF = clip duration ÷ wall-clock = `________`×
- Did the transcript look like real speech (not gibberish)? `________`

---

## 7. Step 5 — Stage B: the iPhone harness

### 7.1 What it is

We use whisper.cpp's own maintained iOS example rather than writing an app: [`examples/whisper.swiftui`](https://github.com/ggml-org/whisper.cpp/tree/master/examples/whisper.swiftui). It is SwiftUI, already wired to whisper.cpp and CoreML, and it bundles a model + a sample audio file. Your job is to put our clip and our models into it, run it on the iPhone 14, and time it.

### 7.2 Build the framework the example needs

```bash
cd ~/whisper.cpp
./build-xcframework.sh
```

If this fails with `iphoneos is not an iOS SDK`, run `sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer` and try again.

### 7.3 Open, sign, bundle, deploy

1. Open `~/whisper.cpp/examples/whisper.swiftui/whisper.swiftui.xcodeproj` in Xcode.
2. Select the **whisper.swiftui** target → **Signing & Capabilities** → tick **Automatically manage signing** → choose your **Personal Team** (from §2.2). If Xcode offers to register the iPhone, accept.
3. Add the models **through Xcode** (drag into the project navigator, "Copy items if needed" + target membership ticked) into the folder `whisper.swiftui.demo/Resources/models`:
   - `models/ggml-base.bin`
   - `models/ggml-base-encoder.mlmodelc`
   Note the path carefully: `Resources/models` is where resources go; `whisper.swiftui.demo/Models` is Swift code.
4. Add the audio clip the same way into `whisper.swiftui.demo/Resources/samples`:
   - `~/clip30min.wav`
5. Set the **Run scheme's build configuration to Release** (Product → Scheme → Edit Scheme → Run → Build Configuration → Release). Debug builds are much slower and would produce a wrong RTF.
6. On the iPhone, before the first run:
   - **Settings → Privacy & Security → Developer Mode → On** (the phone restarts). Required on iOS 16 and later.
   - Unlock the phone and tap **Trust** when it asks to trust this computer.
   - **Settings → Display & Brightness → Auto-Lock → Never** (for the runs only).
   - **Low Power Mode OFF** (Settings → Battery) — it throttles the chip and would corrupt the speed measurement.
   - **Settings → General → VPN & Device Management** → trust your developer certificate if prompted.
7. Connect the iPhone by cable, select it as the run destination in the top bar, press **Run (⌘R)**. The first build takes several minutes.

**Proof CoreML is really running on the phone:** in the Xcode console at app start you should see lines like

```
whisper_init_state: loading Core ML model from '.../ggml-base-encoder.mlmodelc'
whisper_init_state: first run on a device may take a while ...
whisper_init_state: Core ML model loaded
```

Copy those lines into the report. If the model fails to load on the phone, recompile it for iOS and try again:

```bash
cd ~/whisper.cpp
xcrun coremlc compile models/ggml-base-encoder.mlpackage models/ --target ios18 --minimum-deployment-target 16
```
(then re-add the resulting `.mlmodelc` to the bundle and rebuild).

### 7.4 Getting the timings out

You need two numbers: **total wall-clock** for the 30-minute clip, and **wall-clock at points during the run** (so heat can be seen).

**Option A — the 30-second version (do this first).** Run the clip in the app and time it with a stopwatch or the clock in the menu bar: start when you tap Transcribe, stop when the transcript appears. RTF = 1800 ÷ seconds. That is enough for measurement 4a. For 4b, run it a **second time immediately afterwards, same session, phone not cooled** — the second run is your "hot" number.

**Option B — per-chunk logging (better for 4b, needs a small edit).** In the demo's transcription code, wrap the call and log at each progress callback. The exact API names in the demo's `WhisperContext` wrapper differ between versions, so adapt rather than paste:

```swift
// NOT compile-tested. Adapt names to the demo's whisper wrapper.
let t0 = Date()
context.fullTranscribe(samples: samples) { progress in
    let elapsed = Date().timeIntervalSince(t0)
    let line = "progress=\(progress) elapsed=\(elapsed)\n"
    print(line)
    // Also append to a file in the app's Documents folder so a 30-min run
    // can be exported afterwards instead of scrolling a console:
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("m0_rtf_log.txt")
    if let h = try? FileHandle(forWritingTo: url) {
        h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close()
    } else {
        try? line.write(to: url, atomically: true, encoding: .utf8)
    }
}
let wall = Date().timeIntervalSince(t0)
let audio = Double(samples.count) / 16000.0
print("RTF = \(audio / wall)x (audio \(audio)s / wall \(wall)s)")
```

The file lands in the app's Documents folder; you can pull it out with the Files app (enable "Supports iTunes file sharing"/"File Sharing" in the target's Info settings) or by reading it from Xcode's Devices window. Attach it as `m0_rtf_log.txt`.

**Honesty note:** Option B is the only part of this document that is code you have to finish yourself. If it costs you more than an hour, use Option A, say so in the report, and mark the per-chunk log as "not captured".

---

## 8. Step 6 — the measurements

Five numbers, then a verdict. Do them in order. Record the phone's condition for each run (battery %, plugged in or not, roughly how warm it felt).

### 8.1 Measurement 4a — Whisper RTF on the 30-minute clip

- **Where:** iPhone 14, Stage B app, Release build.
- **Procedure:** cold start (phone at room temperature, not after another long run). Run the full 30-minute clip once. RTF = 1800 ÷ wall-clock seconds. Higher is better: RTF 10× means 30 minutes of audio transcribed in 3 minutes.
- **Record:** wall-clock `________` s → RTF `________`×

| Measured RTF | Verdict | Why (traceable) |
| :--- | :--- | :--- |
| **≥ 30×** | **GO — excellent** | Matches the documented ~30× RTF on an iPhone 13 Mini ANE ([whisper.cpp #407](https://github.com/ggml-org/whisper.cpp/issues/407)). A 2-hour film's audio → ~4 min. |
| **10× – 30×** | **GO** | 2-hour audio → 4–12 min; with ~25 min of video analysis, a full film scan lands at 29–37 min, inside our 60-minute ceiling. |
| **3× – 10×** | **CONDITIONAL — flag it, do not decide** | 2-hour audio → 12–40 min; full scan 37–65 min. Only acceptable if we fall back to `whisper tiny` or accept longer scans. |
| **< 3×** | **NO-GO** | 2-hour audio alone takes 40+ min; the scan blows the ceiling. |

### 8.2 Measurement 4b — thermal throttling over a sustained 30 minutes

- **Where:** iPhone 14. Run it **on battery** (record the battery %), and if you have time repeat it **plugged in** — charging adds heat and that is worth knowing.
- **Procedure:** run the full 30-minute clip continuously. Compare the RTF of the **first ~2 minutes** with the **last ~2 minutes** (Option B logging), or the cold run with the immediately-following hot run (Option A). Note how warm the phone feels (cool / warm / hot) and whether iOS shows a temperature warning.
- **Record:** start RTF `________`×, end RTF `________`×, degradation = start ÷ end = `________`×, battery % `________`, plugged in? `________`, felt `________`.

| Observation | Verdict | Why |
| :--- | :--- | :--- |
| End RTF ≥ **0.5 ×** start RTF (i.e. at most 2× slowdown) | **GO** | Our feasibility work budgets a 2× thermal slowdown and still lands inside the 60-minute ceiling. |
| End RTF < **0.5 ×** start, **or** iOS throws a temperature warning that stops the run | **NO-GO** | A 30-minute scan becomes a 90-minute one. |

### 8.3 Measurement 4c — background persistence

- **Where:** iPhone 14.
- **Procedure:**
  1. **Foreground control (required):** start the scan, leave the app open, screen on, and confirm it finishes the 30-minute clip. This is the baseline.
  2. **Background test:** start the scan, then immediately swipe up to the home screen. Time how long progress continues before it stops or the app is killed.
  3. **Screen-off test:** start the scan, then press the side button to lock. Same observation.
- **Record:** foreground completed? `________`; background survived `________` s; screen-off survived `________` s.

| Observation | Verdict | Why |
| :--- | :--- | :--- |
| Foreground run completes | **GO (required)** | The product already assumes a foreground, charging, screen-on "night scan" UX. |
| Background/screen-off stops early | **Record it — not a failure** | iOS is expected to suspend the app within roughly 30 s – 3 min. The number tells us how to design the UX; there is no pass/fail. |
| The **foreground** run is killed mid-scan (e.g. memory jetsam) | **NO-GO** | If we cannot finish a scan with the app open, the product does not work. |

### 8.4 Measurement 4d — conversion fidelity (both run in Python on the Mac, no phone needed)

**4d-1 — Whisper encoder fidelity.** Transcribe the same clip two ways and compare the text.

```bash
cd ~/whisper.cpp
# (a) the CoreML/whisper.cpp path, as JSON
./build/bin/whisper-cli -m models/ggml-base.bin -f ~/clip30min.wav --no-timestamps -oj

# (b) the PyTorch reference
python - <<'PY'
import whisper
m = whisper.load_model("base")
r = m.transcribe("/Users/YOU/clip30min.wav")   # <- put your real path here
print(r["text"])
PY
```

Save both transcripts (`whisper_coreml_transcript.txt`, `whisper_torch_transcript.txt`) and compare. **Threshold:** they should be essentially identical (word error rate ≈ 0 — a handful of punctuation/casing differences is fine). If the CoreML transcript is garbled or drops words while the PyTorch one is clean, the conversion degraded the model → **NO-GO**.

**4d-2 — NudeNet numerical fidelity.** Run the ONNX model and the converted CoreML model on the **same** inputs and compare what they detect.

Use **5 frames of ordinary footage** — for example stills from your 30-minute clip, or any photos containing people. This check compares the two conversions against each other on identical pixels, so it does not need explicit content and you should not go looking for any.

```python
# compare_nudenet.py — starting point, not run for you. Adapt the key names
# to the spec you printed in Step 3.
import numpy as np, onnxruntime as ort, coremltools as ct
from PIL import Image

imgs = ["frame1.jpg", "frame2.jpg", "frame3.jpg", "frame4.jpg", "frame5.jpg"]

sess = ort.InferenceSession("320n.onnx")
iname = sess.get_inputs()[0].name
ml = ct.models.MLModel("320n.mlpackage")

for p in imgs:
    img = Image.open(p).convert("RGB").resize((320, 320))
    a = np.asarray(img).astype(np.float32) / 255.0
    nchw = np.transpose(a, (2, 0, 1))[None, ...]
    ref = sess.run(None, {iname: nchw})
    out = ml.predict({ "<input name from spec>": img })   # CoreML image input takes a PIL image
    print("==", p)
    print(" onnx shapes ", [np.asarray(r).shape for r in ref])
    print(" coreml shapes", [np.asarray(v).shape for v in out.values()])
    # print top-5 (class, score) from each and eyeball that they match
```

**Threshold:** the **shapes must match**, and the **top-5 detections must be the same classes in the same order**, with scores within a few percent. Exact equality is *not* required — CoreML may quantise to FP16. If shapes differ, or the top-5 classes/order disagree, the conversion introduced real accuracy loss → **NO-GO**.

- **Record:** whisper WER ≈ `________` → verdict `________`; NudeNet shapes match? `________`; top-5 agree? `________`; max absolute difference `________` → verdict `________`.

---

## 9. Step 7 — the decision

Fill this in from §8, then apply the rule underneath.

| # | Measurement | Your result | Verdict |
| :--- | :--- | :--- | :--- |
| — | iPhone iOS version (§2.3) | `________` | `________` |
| 4a | Whisper RTF on iPhone | `________`× | `________` |
| 4b | Thermal degradation | `________`× | `________` |
| 4c | Foreground scan completes | `________` | `________` |
| 4d-1 | Whisper conversion fidelity | WER `________` | `________` |
| 4d-2 | NudeNet conversion fidelity | `________` | `________` |

**Decision rule:**

- **GO** — 4a ≥ 10×, 4b ≤ 2× slowdown, 4c foreground completes, 4d-1 and 4d-2 pass → the ~8-week build can start.
- **NO-GO** — any of: 4a < 3×, 4b > 2×, 4c foreground killed, 4d fails → stop and re-scope; do not spend weeks 2–8.
- **Anything in between** (one conditional or marginal miss) → **do not decide it yourself.** Hand the raw numbers back and let the lead decide.

---

## 10. Report format

Send back **one markdown file** plus the log files. Copy this skeleton and fill it in — do not rewrite it into prose, and do not delete fields you could not fill; write `not run` or `blocked` instead.

```markdown
# M0 de-risk spike — results
Engineer: Deborah Gracias Togbe
Date(s) run:
Mac: <model>, macOS <version>, Xcode <version>
iPhone: <model>, iOS <version>, battery <x>% (plugged / on battery)

## Environment
macOS / Xcode / Python / coremltools / ffmpeg versions as installed
coremltools wheel arch (platform.machine() output):

## Conversion
whisper base → CoreML: produced? <yes/no> | loadable? <yes/no> | "Core ML model loaded" seen? <yes/no> | COREML = 1 seen? <yes/no> | errors:
NudeNet 320n → CoreML: produced? <yes/no> | loadable? <yes/no> | input/output spec printed: <paste> | errors:

## Measurements
4a iPhone RTF: <x>x  (wall-clock <s> s for 1800 s of audio)
   command/action: Release build, clip30min.wav, cold start
4b Thermal: start <x>x, end <x>x, degradation <x>x, battery <x>%, plugged <y/n>, felt <cool/warm/hot>, iOS warning <y/n>
   method: per-chunk log / cold-vs-hot runs (say which)
4c Background: foreground completed <y/n>; background survived <s> s; screen-off survived <s> s
4d-1 Whisper fidelity: WER approx <value> | verdict <pass/fail> | transcripts attached
4d-2 NudeNet fidelity: shapes match <y/n>; top-5 agree <y/n>; max abs diff <value> | verdict <pass/fail>

## Verdicts
4a: <GO / CONDITIONAL / NO-GO>  4b: <>  4c: <>  4d-1: <>  4d-2: <>
Overall: <GO / NO-GO / needs the lead's decision>

## Deviations from the protocol
Anything you did differently, and why. Anything you could not do, and the exact error.

## Attachments
m0_rtf_log.txt, whisper_coreml_transcript.txt, whisper_torch_transcript.txt,
nudenet_compare_output.txt, xcode console excerpt showing "Core ML model loaded"
```

**Rules for the numbers:**
- Every number needs the command or on-screen action that produced it.
- Never round up, never estimate, never copy a number from this document into the results.
- If a run was interrupted, report it as interrupted and say at what point.
- If you got a NO-GO, send it immediately — that is a good outcome, not a failure to fix.

---

## 11. When something fails

| Symptom | Likely cause | What to do |
| :--- | :--- | :--- |
| `xcodebuild` works but the demo build says `iphoneos is not an iOS SDK` | Xcode command-line tools point at the wrong Xcode | `sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer`, rebuild |
| Xcode refuses to install on the iPhone: "unsupported OS version" | The phone is newer than the Xcode 16.5 SDK | §2.3a. Do not downgrade the phone |
| Phone never appears as a run destination | Developer Mode off, cable is charge-only, or phone locked | Enable Developer Mode, unlock, tap Trust, try another cable |
| App installs but won't launch ("Untrusted Developer") | Certificate not trusted | Settings → General → VPN & Device Management → trust it |
| Build stops working after about a week | Free-account 7-day expiry | Re-run from Xcode |
| `generate-coreml-model.sh` errors on this Intel Mac | The ANE optimisation flag | Remove `--optimize-ane True` and re-run (§4) |
| `Core ML model loaded` never appears on the phone | The `.mlmodelc` was compiled for the Mac, not iOS | `xcrun coremlc compile ... --target ios18` (§7.3) |
| `AttributeError: ... convert` on the NudeNet script | The ONNX importer was removed from coremltools | Use the Ultralytics export in §5 |
| The 30-minute run seems to stall | Screen auto-locked or app backgrounded | Set Auto-Lock to Never, keep the app foregrounded |
| Anything else | — | Stop, copy the **exact** error text and the command, and report it. Do not improvise a different measurement |

---

## 12. Links and files

**Upstream (public):**
- whisper.cpp — <https://github.com/ggml-org/whisper.cpp> (README → "Core ML support")
- whisper.swiftui iOS demo — <https://github.com/ggml-org/whisper.cpp/tree/master/examples/whisper.swiftui>
- whisper.cpp RTF discussion (#407, the ~30× iPhone 13 Mini ANE figure) — <https://github.com/ggml-org/whisper.cpp/issues/407>
- NudeNet (model + weights v3.4) — <https://github.com/notAI-tech/NudeNet>
- coremltools on PyPI — <https://pypi.org/project/coremltools/>
- Apple Xcode 16.4 release notes (iOS 18.5 SDK) — <https://developer.apple.com/documentation/xcode-release-notes/xcode-16_4-release-notes>
- Apple Xcode 26 release notes (macOS 15.6 minimum) — <https://developer.apple.com/documentation/xcode-release-notes/xcode-26-release-notes>
- Apple Xcode downloads — <https://developer.apple.com/download/all/>

**Our code (the two files that define what the models must do):**
- `nsfw_detector.py` — the six NudeNet classes we filter on: <https://github.com/azplus2019-png/safe-seeing-project-upload/blob/main/nsfw_detector.py>
- `audio_filter.py` — the cloud profanity pipeline, `whisper.load_model("base")`: <https://github.com/azplus2019-png/safe-seeing-project-upload/blob/main/audio_filter.py>

**Our internal documents** (ask the lead to send these if you want the background — none of them are required to run this protocol):
- `research/ondevice_feasibility_assessment.md` — where the RTF and 2× thermal budgets come from
- `engineering/ondevice_mvp_scope.md` — the M0 milestone definition
- `engineering/m0_de_risk_protocol.md` and `engineering/m0_de_risk_protocol_i7.md` — the earlier versions of this protocol, including the Intel-Mac adaptation this document is based on

---

*Version 1.0, 17 December 2026. Nothing in this document has been run on hardware; the thresholds are documented, the measurement fields are blank, and the results are yours to produce.*
