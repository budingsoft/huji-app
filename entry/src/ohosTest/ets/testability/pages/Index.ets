@Entry
@Component
struct Index {
  build() {
    Column() {
      Text('壶记测试 Runner')
        .fontSize(20)
        .fontColor('#F5EEE3');
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#0F0B08');
  }
}
