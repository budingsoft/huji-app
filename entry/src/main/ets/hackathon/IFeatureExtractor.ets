/**
 * Pluggable fingerprint extraction interface.
 * Production implementation is proprietary; see README "Proprietary Components".
 * Third-party integrators can provide their own extractor returning a
 * 512-d L2-normalized float vector from a base64-encoded JPEG.
 */
export interface IFeatureExtractor {
    extract(photoBase64: string): Promise<number[]>
}
