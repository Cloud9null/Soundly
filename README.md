# Soundly

**Your music. Your files. Your sound.**

Native iOS 26+ SwiftUI local music library and player under development. Official repository: Cloud9null/Soundly. Work is on `feat/ios-mvp` in draft PR #1; main is not overwritten or merged automatically.

## Latest device preview — 0.12.0 (12)

The [0.12 verification report](Documentation/PHASE-12-VERIFICATION.md) records the passing unsigned iPhone Release, 111 unique automated tests and inspected IPA hash. [Spanish update guide](Documentation/0.12-GUIA.md).

Now Playing has larger square artwork, no volume slider or enclosing playback panel, and a detailed source-derived RMS waveform integrated into seeking. Smooth progress, selectable shapes/palettes, a free color picker and player backdrops remain local and do not alter audio. Native light/dark and accessibility layouts were reviewed.

Signal Path now shows separately observed output-node input/output PCM and session data, explicitly reports discrepancies and uses the output interface for its source → output comparison when available. Bluetooth codec/bitrate and physical DAC depth are not guessed. Float32 interface width is not advertised as physical DAC precision; no end-to-end bit-perfect claim is made.

Retains local M3U/M3U8 and JSON playlists, private offline import/playback, integrity policy/EQ, smart playlists, LRC/TXT lyrics, global themes and all ten app identities. The audio graph and library schema are unchanged. Physical device/DAC acceptance, gapless and broader product scope remain pending.

## Implemented

- Reproducible checked-in Xcode project, Swift 6, user-selected Prism icon and privacy manifest.
- Native Home, Library, Now Playing and Settings; twelve persistent appearance choices and Liquid Glass.
- Offline private-copy Files/folder import, streaming SHA-256 deduplication, cancellation and progress.
- Local SwiftData database without CloudKit; metadata/artwork, search, favorites, albums/artists/folders and local rescan.
- Separate pure domain package and conservative Signal Path evaluator.

Phase 3 adds native file/PCM playback, seek, queue, repeat/shuffle, remote controls, local playback-session restoration and observed audio diagnostics. Physical playback/installation and bit identity remain unverified until tested; source badges describe files, not the DAC. See [audio implementation and test boundaries](Documentation/PHASE-3-AUDIO.md). Gapless transitions are not yet implemented.

Phase 4 connects the canonical Signal Path policy to actual source, decoder, mixer, active-session and route observations. Six native evidence-labelled stages distinguish parsed metadata, reported configuration, inference and unknown physical measurements. Integer/float conversion is disclosed; matching sample rates never grant bit verification. A bounded memory-only route/interruption history contains no track titles or file paths. See [Signal Path implementation](Documentation/PHASE-4-SIGNAL-PATH.md).

Phase 5 adds [quality checks](Documentation/PHASE-5-QUALITY.md) for exact offline WAV/AIFF PCM matrices, audio path/parser boundaries, synthetic metadata stores up to 10,000 rows, scoped accessibility and native screenshot evidence. The independent [PCM reference/comparison tool](Documentation/PCM-CAPTURE-TOOLS.md) uses decoded PCM hashes and deliberate negative controls; even matching windows do not authenticate a physical capture. Real-library performance and device/DAC validation require separate evidence.

Phase 6 responds to installed-device feedback with a full-screen artwork-led player, icon-only secondary controls, system volume/output controls, numbered Songs/Queue, a tappable live quality sheet and reviewed whole-library byte-identical duplicate cleanup. Compatible observed output formats use a direct player-to-output graph without the application main mixer; fallback/conversions remain disclosed. This is not exclusive hardware access or a physical bit-perfect claim. See [refinement details](Documentation/PHASE-6-REFINEMENT.md).

See [verification ledger](Documentation/STATUS.md), [architecture](Documentation/ARCHITECTURE.md), [audio validation](Documentation/AUDIO-VERIFICATION.md) and [build instructions](Documentation/BUILDING.md). Always inspect the iOS workflow, not only the core-package check.

## Build

Open `Soundly.xcodeproj`, select the shared Soundly scheme and an iOS 26+ destination, and build using Xcode 26.3. No third-party package installation is needed. Set your own team for device signing. Bundle ID defaults to `app.soundly.player` and can be overridden in Xcode or xcodebuild. No signing secrets are stored.

`python3 Scripts/generate_project.py` regenerates the project deterministically after adding Swift source files. `swift test` runs the separate core package. The macOS iOS workflow builds unsigned arm64 Release and uploads a standalone unsigned IPA, then runs simulator app/integration/UI tests and uploads their evidence. Artifact availability alone does not establish passing tests.

No accounts, analytics, advertising or third-party runtime dependencies. Lyrics lookup is optional and goes directly to LRCLIB when requested. Searching shares the current title and artist; opening a pasted LRCLIB link shares its public record ID. Lyrics pasted as text and lyrics files stay local. A selected iCloud/File Provider source may need a download during import; completed private copies are offline. Imported copies/database are excluded from device backup: retain original music files.

No project license has been selected. No source or assets copied from referenced products.

## Verified Phase 3 checkpoint

The iOS Release build and all 38 core/app/UI tests passed on application commit `122af9cb6928328124009cb225395712b683eeec`. An unsigned arm64 IPA was generated and inspected. See [verification report](Documentation/PHASE-3-VERIFICATION.md) for the artifact, hashes, test breakdown and unverified physical-device behavior. No gapless or physical bit-perfect claim is made.

## Verified Phase 4 checkpoint

Commit `c4737944a0d5a69f926900786fe905f03f183a0f` passed the unsigned iOS Release build and all **41 core/app/UI tests**. Version **0.4.0 (4)** was packaged as an arm64 device IPA, downloaded, hash-checked and inspected, including its compiled Prism icon. See [Phase 4 verification](Documentation/PHASE-4-VERIFICATION.md) for exact evidence and limitations. The optional Home capture timed out; no running-screen visual QA is claimed. Signing/physical installation, DAC behavior, gapless and external sample identity remain unverified or pending. Use the [device acceptance checklist](Documentation/DEVICE-ACCEPTANCE.md) for testing on real equipment.

## Verified Phase 5 automated quality checkpoint

Application commit `4c10720b3e6be9bda55048efd4703f458e1868ee` passed the unsigned iOS Release build and **65 unique tests**, including a 24-case WAV/AIFF PCM matrix, synthetic metadata query scale checks, scoped accessibility and actual native screenshots. Version **0.5.0 (5)** retains Prism and twelve themes; its device IPA was downloaded, hash-checked and inspected. See [Phase 5 verification](Documentation/PHASE-5-VERIFICATION.md) for all evidence and limits. Physical installation/playback/DAC behavior, wider accessibility/performance, gapless and external sample identity remain unverified or pending. The full MVP is not declared complete solely from automated tests.

## Verified 0.6 device preview

Version **0.6.0 (6)** passed the unsigned arm64 Release build and **80 unique tests** on commit `9da1e736ca806c9e727b91ad7eb290dc84271528`. The 48-case offline PCM matrix had zero numerical mismatches, and all six native UI methods passed. Sixteen actual screenshots were exported and inspected; the downloaded device IPA was digest-checked, inspected and confirmed to exclude DEBUG fixtures. See [Phase 6 verification](Documentation/PHASE-6-VERIFICATION.md) and the [quick-start guide](Documentation/QUICK-START.md).

The interface uses the native iOS tab-bar accessory, Liquid Glass player controls, large/full-screen artwork, numbered Songs/Queue and an interactive live quality report. Reviewed duplicate cleanup operates on byte-identical private copies. Physical installation/playback/DAC behavior, external bit identity and broader remaining features still require separate evidence; the complete product is not declared finished from CI alone.
