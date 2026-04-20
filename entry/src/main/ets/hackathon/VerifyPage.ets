import { ApiClient } from './ApiClient'
import type { IFeatureExtractor } from './IFeatureExtractor'
import { MockFeatureExtractor } from './MockFeatureExtractor'

@Entry @Component
struct VerifyPage {
    @State tier: string = ''
    @State craftsman: string = ''
    @State similarity: number = 0
    @State busy: boolean = false
    private extractor: IFeatureExtractor = new MockFeatureExtractor()

    async verifyOne() {
        this.busy = true
        try {
            const photo = 'MOCK_PHOTO_BASE64'
            const feature = await this.extractor.extract(photo)
            const res = await ApiClient.verify({ feature })
            this.tier = res.tier
            this.craftsman = res.bestMatch?.craftsman || ''
            this.similarity = res.bestMatch?.similarity || 0
        } catch (e) {
            this.tier = 'error'
            this.craftsman = (e as Error).message
        } finally { this.busy = false }
    }

    build() {
        Column({ space: 16 }) {
            Text('扫码验证 · Verify').fontSize(28).fontWeight(FontWeight.Bold)
            Button('扫壶底款 · Scan Bottom Mark').enabled(!this.busy).onClick(() => this.verifyOne())
            if (this.busy) { LoadingProgress() }
            if (this.tier) {
                Column({ space: 8 }) {
                    Text(this.tier.toUpperCase()).fontSize(22).fontWeight(FontWeight.Bold)
                    Text(`Similarity: ${this.similarity.toFixed(3)}`).fontSize(14)
                    if (this.craftsman) { Text(`Craftsman: ${this.craftsman}`).fontSize(14) }
                }.padding(12).backgroundColor(this.tierColor(this.tier)).borderRadius(8)
            }
        }.padding(16).width('100%')
    }

    private tierColor(t: string): string {
        if (t === 'exact') return '#d4edda'
        if (t === 'probable') return '#fff3cd'
        if (t === 'weak') return '#ffe5b4'
        return '#f8d7da'
    }
}
