// OPEN-SOURCE STUB — see README.md "Proprietary Components" section.
// This file returns deterministic mock results. Production implementation
// uses a proprietary SIFT-based pipeline not included in this repo.

#include "seal_matcher.h"
#include <cstring>

SealDescriptorData ExtractSealFingerprint(
    const std::string& /*imagePath*/, int /*maxFeatures*/, int /*targetWidth*/)
{
    SealDescriptorData d;
    d.keypointCount = 0;
    d.imageWidth = 0;
    d.imageHeight = 0;
    return d;
}

SealMatchResult CompareSealFingerprints(
    const SealDescriptorData& /*a*/, const SealDescriptorData& /*b*/,
    float /*ratioThresh*/, float /*ransacThresh*/)
{
    SealMatchResult r;
    r.ratioPass = 0;
    r.ransacInliers = 0;
    r.totalKeypoints = 0;
    r.isSamePot = false;
    r.confidence = "stub-not-a-real-match";
    return r;
}
