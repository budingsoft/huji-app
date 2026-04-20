/**
 * 壶记元服务桌面卡片
 * 支持 2x2 与 2x4
 */
let storage = new LocalStorage();

@Entry(storage)
@Component
struct HuJiCard {
  @LocalStorageProp('potName') potName: string = '请添加你的第一把壶';
  @LocalStorageProp('potShape') potShape: string = '';
  @LocalStorageProp('potClay') potClay: string = '';
  @LocalStorageProp('streak') streak: number = 0;
  @LocalStorageProp('totalRecords') totalRecords: number = 0;
  @LocalStorageProp('todayChecked') todayChecked: boolean = false;
  @LocalStorageProp('greeting') greeting: string = '晨起一壶';

  build() {
    Stack({ alignContent: Alignment.BottomStart }) {
      // 渐变背景
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 135,
          colors: [['#5C3220', 0], ['#1A0E08', 1]]
        });

      // 装饰圆
      Circle({ width: 160, height: 160 })
        .fill('#00000000')
        .stroke('#B8743D')
        .strokeWidth(0.6)
        .opacity(0.3)
        .position({ x: '60%', y: '5%' });

      // 内容
      Column() {
        // 顶部
        Row() {
          Text(this.greeting)
            .fontSize(11)
            .fontColor('#D4AF7A')
            .layoutWeight(1);
          if (this.todayChecked) {
            Text('✓')
              .fontSize(12)
              .fontColor('#7FA666');
          }
        }
        .width('100%');

        // 主体
        Column() {
          Text(this.potName)
            .fontSize(16)
            .fontWeight(700)
            .fontColor('#F5EEE3')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis });

          if (this.potShape || this.potClay) {
            Text(`${this.potShape} · ${this.potClay}`)
              .fontSize(10)
              .fontColor('#C5B8A5')
              .opacity(0.7)
              .margin({ top: 2 });
          }
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .margin({ top: 6 });

        // 统计 + 按钮
        Row() {
          Column() {
            Text(this.streak.toString())
              .fontSize(20)
              .fontWeight(700)
              .fontColor('#D4AF7A');
            Text('连续打卡')
              .fontSize(9)
              .fontColor('#7A6F60');
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1);

          Row() {
            Text(this.todayChecked ? '今日 ✓' : '+ 打卡')
              .fontSize(11)
              .fontWeight(600)
              .fontColor('#F5EEE3');
          }
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(12)
          .backgroundColor(this.todayChecked ? '#33D4AF7A' : '#B8743D')
          .onClick(() => {
            // 调用 ability,进入打卡页
            postCardAction(this, {
              action: 'router',
              abilityName: 'EntryAbility',
              params: { action: 'checkin' }
            });
          });
        }
        .alignItems(VerticalAlign.Bottom)
        .width('100%');
      }
      .padding(12)
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.SpaceBetween);
    }
    .width('100%')
    .height('100%');
  }
}
