# 壶记 (HuJi) — Open-Source App Shell

> HarmonyOS app that registers individual Chinese purple-clay (紫砂) teapots
> as on-chain digital certificates. This repo is the open-source **shell**
> published for the [0G APAC Hackathon](https://www.hackquest.io/hackathons/0G-APAC-Hackathon).

## What's Inside

- Complete ArkTS UI for the 壶记 app (craftsman register, verify, collection, library)
- HarmonyOS app configuration, resources, and build profiles
- C++ NAPI bridge (`image_loader`, `video_encoder`) for camera and media
- Hackathon integration module (`ets/hackathon/`) with backend client and mock feature extractor

## Proprietary Components (NOT included)

The following proprietary parts are **deliberately excluded** from this repo to
preserve the commercial moat. The app shell compiles and runs with stubs.

| Component | Status in this repo | How to integrate your own |
|-----------|---------------------|--------------------------|
| `pot_embedding.ms` (173 MB trained model) | Excluded | Place under `entry/src/main/resources/rawfile/model/` |
| `xfeat.ncnn.bin` / `.param` | Excluded | Place under `entry/src/main/resources/rawfile/models/` |
| `seal_matcher.cpp` / `seal_matcher_v4.cpp` | Replaced with stubs | Provide your own implementations matching the headers |
| `knowledge.db` / `knowledge_*.json` | Excluded | Bring your own teapot knowledge base |

The `IFeatureExtractor` TypeScript interface at `ets/hackathon/IFeatureExtractor.ets`
lets you plug in any extractor that returns a 512-d L2-normalized float vector.
A `MockFeatureExtractor` is provided for demo purposes only — it does NOT produce
meaningful matches.

## Hackathon Architecture

```
HuJi HarmonyOS App  ──REST──▶  .NET Backend  ──▶  0G Storage + 0G Chain
(this repo)                   (huji-backend)      (huji-contracts)
```

- **Backend:** https://github.com/budingsoft/huji-backend
- **Smart Contract:** https://github.com/budingsoft/huji-contracts
- **Chain:** 0G EVM L1 — contract address published on submission.

## Build

Requires DevEco Studio NEXT and HarmonyOS SDK. Third-party C++ dependencies
(OpenCV, NCNN, libyuv) are fetched by the build script; see `build_run.bat`.

Tests: `ohos-test` target in DevEco.

## License

MIT — see `LICENSE`.

## Submission

- Hashtags: `#0GHackathon` `#BuildOn0G`
- Demo video link: _to be added on submission_
- X announcement: _to be added_
