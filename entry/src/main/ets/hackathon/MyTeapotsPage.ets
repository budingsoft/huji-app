@Entry @Component
struct MyTeapotsPage {
    @State teapots: string[] = []

    build() {
        Column({ space: 12 }) {
            Text('我的壶 · My Teapots').fontSize(28).fontWeight(FontWeight.Bold)
            if (this.teapots.length === 0) {
                Text('No teapots yet. Register one from the Craftsman tab.').fontSize(14).fontColor('#888')
            }
            List() {
                ForEach(this.teapots, (t: string) => {
                    ListItem() { Text(t).fontSize(14).padding(8) }
                })
            }.width('100%')
        }.padding(16).width('100%')
    }
}
