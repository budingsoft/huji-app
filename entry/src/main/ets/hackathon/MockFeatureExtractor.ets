import type { IFeatureExtractor } from './IFeatureExtractor'

/**
 * Deterministic mock used in the open-source shell. Returns a pseudo-random
 * 512-d vector seeded from the photo bytes. Does NOT produce meaningful
 * matches — replace with a production-grade extractor in your own fork.
 */
export class MockFeatureExtractor implements IFeatureExtractor {
    async extract(photoBase64: string): Promise<number[]> {
        const seed = this.hash(photoBase64)
        const v = new Array<number>(512)
        let x = seed || 1
        let norm2 = 0
        for (let i = 0; i < 512; i++) {
            x = (x * 1103515245 + 12345) & 0x7fffffff
            const r = ((x / 0x7fffffff) - 0.5) * 2
            v[i] = r
            norm2 += r * r
        }
        const n = Math.sqrt(norm2) || 1
        for (let i = 0; i < 512; i++) v[i] = v[i] / n
        return v
    }

    private hash(s: string): number {
        let h = 5381
        const n = Math.min(s.length, 4096)
        for (let i = 0; i < n; i++) h = ((h * 33) ^ s.charCodeAt(i)) & 0xffffffff
        return Math.abs(h)
    }
}
