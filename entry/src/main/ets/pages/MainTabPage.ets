import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HomePage } from './HomePage';
import { CabinetPage } from './CabinetPage';
import { DiscoverPage } from './DiscoverPage';
import { ProfilePage } from './ProfilePage';

interface TabItem {
  key: string;
  label: string;
  icon: string;
}

@Entry
@Component
struct MainTabPage {
  @State currentIndex: number = 0;
  // 父 → 子刷新令牌:onPageShow / Tab 切换时自增,通过 @Prop 传到子 Tab,
  // 比 @StorageLink 跨组件 @Watch 更可靠
  @State refreshToken: number = 0;
  @StorageLink('globalRefreshKey') refreshKey: number = 0;

  onPageShow(): void {
    // 从子页面(添加壶/打卡等)返回时,双通道通知子 Tab:
    // 1) 父子 @Prop @Watch(最可靠)
    // 2) AppStorage @StorageLink @Watch(备用)
    this.refreshToken++;
    this.refreshKey++;
  }

  private tabs: TabItem[] = [
    { key: 'home', label: '首页', icon: '⌂' },
    { key: 'cabinet', label: '壶柜', icon: '☷' },
    { key: 'discover', label: '发现', icon: '◈' },
    { key: 'profile', label: '我的', icon: '⌬' }
  ];

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // 内容
      Tabs({ index: this.currentIndex }) {
        TabContent() {
          HomePage({
            onSwitchTab: (index: number) => {
              this.currentIndex = index;
            }
          });
        }

        TabContent() {
          // 传入 refreshToken,父自增 → 子 @Prop @Watch 触发 refresh
          CabinetPage({ refreshToken: this.refreshToken });
        }

        TabContent() {
          DiscoverPage();
        }

        TabContent() {
          ProfilePage();
        }
      }
      .barHeight(0)
      .scrollable(false)
      .width('100%')
      .height('100%')
      .backgroundColor(HuJiColor.BG_PRIMARY)
      .onChange((idx: number) => {
        this.currentIndex = idx;
        this.refreshToken++;   // 切 Tab 也推一把
        this.refreshKey++;
      });

      // 底部 TabBar(自定义)
      this.TabBar();
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  @Builder
  TabBar() {
    Row() {
      ForEach(this.tabs, (tab: TabItem, idx: number) => {
        Column() {
          Text(tab.icon)
            .fontSize(22)
            .fontColor(this.currentIndex === idx ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY);
          Text(tab.label)
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(this.currentIndex === idx ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_TERTIARY)
            .margin({ top: 4 });
        }
        .layoutWeight(1)
        .height(HuJiSize.TAB_BAR_HEIGHT)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .onClick(() => {
          this.currentIndex = idx;
        });
      }, (item: TabItem) => item.key);
    }
    .width('100%')
    .height(HuJiSize.TAB_BAR_HEIGHT + 20)
    .padding({ bottom: 20 })
    .backgroundColor(HuJiColor.BG_SECONDARY)
    .border({ width: { top: 0.5 }, color: HuJiColor.DIVIDER });
  }
}
