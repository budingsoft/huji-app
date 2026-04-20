import { ApiClient } from './ApiClient'
import type { IFeatureExtractor } from './IFeatureExtractor'
import { MockFeatureExtractor } from './MockFeatureExtractor'

@Entry @Component
struct CraftsmanRegisterPage {
    @State batchNumber: number = 1
    @State clayType: string = '紫泥'
    @State firingTemp: number = 1180
    @State lastResult: string = ''
    @State busy: boolean = false
    private extractor: IFeatureExtractor = new MockFeatureExtractor()

    async registerOne() {
        this.busy = true
        try {
            // Production: replace with captureBottomMark() from your camera module.
            const photo = 'MOCK_PHOTO_BASE64'
            const feature = await this.extractor.extract(photo)
            const res = await ApiClient.mint({
                batchNumber: this.batchNumber,
                clayType: this.clayType,
                firingTemp: this.firingTemp,
                feature,
                photoBase64: photo,
            })
            this.lastResult = `✅ token ${res.tokenId}\ntx ${res.txHash.substring(0, 10)}…`
        } catch (e) {
            this.lastResult = `❌ ${(e as Error).message}`
        } finally { this.busy = false }
    }

    build() {
        Column({ space: 16 }) {
            Text('匠人注册 · Craftsman Register').fontSize(28).fontWeight(FontWeight.Bold)
            Row() {
                Text('批次号').width(80)
                TextInput({ text: String(this.batchNumber) })
                    .onChange((v: string) => this.batchNumber = parseInt(v || '1'))
            }
            Row() {
                Text('泥料').width(80)
                TextInput({ text: this.clayType }).onChange((v: string) => this.clayType = v)
            }
            Row() {
                Text('烧制温度').width(80)
                TextInput({ text: String(this.firingTemp) })
                    .onChange((v: string) => this.firingTemp = parseInt(v || '1180'))
            }
            Button('登记这把壶 · Register Teapot').enabled(!this.busy).onClick(() => this.registerOne())
            if (this.busy) { LoadingProgress() }
            Text(this.lastResult).fontSize(14)
        }.padding(16).width('100%')
    }
}
