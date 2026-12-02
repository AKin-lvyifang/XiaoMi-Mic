# Third-party notices / 第三方归属

XiaoMi-Mic（遥控设置）按 `GPL-3.0-only` 发布。以下归属说明涵盖直接上游、保留的集成源码以及发行包中的第三方组件。当前 macOS App-only 发行包包含 Sparkle，不捆绑 Opus 动态库、Apple PacketLogger 或音频驱动。源码中保留相关集成代码，不代表这些组件随安装包提供。

XiaoMi-Mic is distributed under GPL-3.0-only. These notices cover upstream implementation sources, retained integration code and bundled dependencies. The macOS app-only release includes Sparkle, but does not bundle an Opus library, Apple PacketLogger or an audio driver.

## SayAll / remote-mic-app

- Project: `HD838A/remote-mic-app` (SayAll)
- Source: <https://github.com/HD838A/remote-mic-app>
- Base revision: `bf44ce0f21bb4cfd83368aff4f02b2fc9b2209cf`
- License: GNU General Public License v3.0 only (`GPL-3.0-only`)
- Copyright (C) 2026 SayAll contributors.

XiaoMi-Mic is a modified derivative of this macOS application. It retains the Bluetooth, audio, HID, keyboard injection and supporting implementations while adding the personal settings application in `Sources/RemoteMic/Personal/`. The modifications dated 2026-09-19 are described in [COPYRIGHT.md](COPYRIGHT.md). The full GPL text is in [LICENSE.md](LICENSE.md).

## remote-bridge-hub

- Project: `xxb26553663-star/remote-bridge-hub`
- Source: <https://github.com/xxb26553663-star/remote-bridge-hub>
- Reference revision: `8a93f321ac71a602300c6cd77f7256fa4b63068e`
- License: GNU General Public License v3.0 only (`GPL-3.0-only`)

The Xiaomi RC003 ATVV UUIDs, microphone command behavior, IMA/DVI ADPCM decoding order, capability parsing, and HID usage mapping in SayAll were adapted from this project and remain part of XiaoMi-Mic's inherited implementation. The macOS implementation uses Apple public frameworks and does not include the upstream Windows injection, VB-CABLE packaging, commercial branding, or customer systems.

## codex-siri-remote

- Project: `luobosibing2/codex-siri-remote`
- Source: <https://github.com/luobosibing2/codex-siri-remote>
- Reference revision: `3da8bc74cc840c3e048448de203586cd24108f6a`
- License: GNU General Public License v3.0 or later (`GPL-3.0-or-later`)

The Apple Siri Remote A2854 vendor/product identifiers, HID usage table, dynamically loaded `MultitouchSupport` ABI, small external touch-surface selection rule, and initial circular-scroll tuning in SayAll were informed by this project. The corresponding adapter and lifecycle sources are retained in this repository. They do not include the upstream DriverKit components or virtual audio implementation. This attribution does not advertise Siri Remote support in the personal application.

## SiriRemoteForge

- Project: `HOLODATA-COM/SiriRemoteForge`
- Source: <https://github.com/HOLODATA-COM/SiriRemoteForge>
- Reference revision: `10581a960f0738e36516defb79db24b18df214d3`
- License: GNU General Public License v3.0 or later (`GPL-3.0-or-later`)

The lossless PacketLogger file-tail capture shape, binary `.pklg` record layout, ACL/L2CAP fragmentation handling, A2854 voice notification framing, Opus packet handling, and packet-loss concealment strategy in SayAll were informed by this project. The corresponding Apple Remote audio sources are retained in this repository. SayAll uses its existing `MiRemoteV 2ch` output instead of SiriRemoteForge's HAL driver, root LaunchDaemon, shared-memory ring, application UI, or built-in microphone fallback; those upstream components are not included here.

## iRemote A2854

- Project: `DaviBaum/iRemote-A2854`
- Source: <https://github.com/DaviBaum/iRemote-A2854>
- Reference revision: `3f6fd807a6b11df12789df3fdd5874ad9336a684`
- License: MIT

The direct `com.apple.bluetooth.BTPacketLogger` XPC connection, `RequiresAuth` / `Authentication` handshake, `com.apple.PacketLogger.HCI` Authorization Services flow, profile-required diagnostic recognition, and bounded in-memory traffic handling in SayAll were informed by this project. The retained client implementation includes `Sources/AppleRemoteAudioCapture/SayAllBTPacketLoggerClient.swift`. It does not include iRemote's Whisper transcription, text insertion, pointer control, UI, model management, or user data handling.

## Sparkle

- Project: `sparkle-project/Sparkle`
- Source: <https://github.com/sparkle-project/Sparkle>
- Version: `2.9.4`
- Pinned revision: `b6496a74a087257ef5e6da1c5b29a447a60f5bd7`
- License: MIT, with additional notices for included components.
- Complete license and component notices: [licenses/Sparkle-LICENSE.txt](licenses/Sparkle-LICENSE.txt).

The macOS application links and bundles `Sparkle.framework` because the shared application module depends on it. The personal application does not initialize an upstream SayAll update feed. The accompanying license file is reproduced in full, including the bsdiff, sais-lite, Ed25519 and SUSignatureVerifier notices.

## Opus

- Project: Opus Interactive Audio Codec
- Source: <https://www.opus-codec.org/>
- Version identified in the inherited SayAll notices: `1.6.1`
- License: BSD 3-Clause (`BSD-3-Clause`)

The retained integration sources in `Sources/AppleRemoteAudioCore/` and `Sources/AppleRemoteAudioCapture/` include an Opus decoder interface that can dynamically load `libopus.0.dylib` for Apple Remote audio. This macOS App-only release does not bundle that library or the Apple Remote capture helper. The version above records the upstream attribution, not an Opus binary shipped in this release. Apple PacketLogger is not redistributed. The inherited Opus notice follows.

Copyright 2001-2023 Xiph.Org, Skype Limited, Octasic, Jean-Marc Valin, Timothy B. Terriberry, CSIRO, Gregory Maxwell, Mark Borgerding, Erik de Castro Lopo, Mozilla, Amazon

Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:

- Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.
- Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution.
- Neither the name of Internet Society, IETF or IETF Trust, nor the names of specific contributors, may be used to endorse or promote products derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

## BlackHole

- Project: `ExistentialAudio/BlackHole`
- Source: <https://github.com/ExistentialAudio/BlackHole>
- Source used by SayAll's driver build: `v0.7.1` / `e2b22aaaba4e507a097131704bf96dabc004d9cf`
- License: GNU General Public License v3.0 (`GPL-3.0`)

SayAll's `MiRemoteV2ch.driver` is derived from the pinned BlackHole source. Its compatibility changes report the Audio Device transport type as USB and use a separate CFPlugIn factory UUID, allowing the device to coexist with `BlackHole2ch.driver`.

This repository retains the application's device-selection and audio-output integration in `Sources/RemoteMic/DoubaoAudioDevice.swift` and `Sources/RemoteMic/AudioOutput.swift`. It does not contain BlackHole's driver source, the upstream driver-build script and patch, or a driver binary. The macOS App-only release does not install or bundle BlackHole or `MiRemoteV2ch.driver`; any separately obtained driver remains subject to its own distribution and license terms. The optional `scripts/install-mic-driver.sh` downloads SayAll's notarized v1.9.21 installer from its official GitHub release at install time and installs only `MiRemoteV2ch.driver`; this repository does not redistribute the driver.

## MiRemoteVoice

- Project: `VincentKingHsu/MiRemoteVoice`
- Source: <https://github.com/VincentKingHsu/MiRemoteVoice>
- Reference release: `v1.0.0-beta.1`
- Application license: MIT

SayAll's Doubao compatibility design was informed by MiRemoteVoice: a side-by-side BlackHole-derived device reports its actual audio Device as USB transport so Doubao can enumerate it. SayAll reimplemented the idea as a source-built BlackHole patch instead of reusing MiRemoteVoice's version-specific binary replacement script. XiaoMi-Mic retains the application-side compatibility integration described above; the replacement script and driver are not included in this release.

## Project assets and third-party marks

The personal application icons in `Resources/Personal/` and the screenshots and header image in `assets/images/` are project resources; their licensing is described in [COPYRIGHT.md](COPYRIGHT.md). This distribution does not include SayAll's proprietary `Resources/AppIcon.png` or `Resources/AppIcon.icns`, or the upstream `RC003-remote-photo.png` product photo.

Third-party product names and trademarks are used to identify compatibility and attribution. They remain with their respective owners; the software license grants no additional trademark rights or official endorsement.
