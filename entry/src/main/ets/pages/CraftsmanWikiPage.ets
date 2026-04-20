import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiConst } from '../common/Constants';
import { CraftsmanData } from '../service/CraftsmanData';
import { Craftsman, TitleLevel, levelLabel, levelColor } from '../model/Craftsman';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { EmptyState } from '../components/EmptyState';

interface FilterChip {
  label: string;
  value: TitleLevel;
}

@Entry
@Component
struct CraftsmanWikiPage {
  @State keyword: string = '';
  @State filter: TitleLevel = TitleLevel.CHINA_MASTER;
  @State craftsmen: Craftsman[] = [];
  @State loading: boolean = false;
  @State totalCount: number = 0;
  @State refreshKey: number = 0;

  private chips: FilterChip[] = [
    { label: '全部', value: TitleLevel.UNKNOWN },
    { label: '国大师', value: TitleLevel.CHINA_MASTER },
    { label: '陶艺大师', value: TitleLevel.CHINA_CERAMIC_MASTER },
    { label: '省大师', value: TitleLevel.PROVINCE_MASTER },
    { label: '省名人', value: TitleLevel.PROVINCE_CELEB },
    { label: '研高', value: TitleLevel.RESEARCH_HIGH },
    { label: '高工', value: TitleLevel.HIGH },
    { label: '工艺师', value: TitleLevel.MID }
  ];

  aboutToAppear(): void {
    this.totalCount = CraftsmanData.count();
    this.refresh();
  }

  private refresh(): void {
    // 不立即清空,避免 EmptyState 闪烁;等异步回来直接替换
    this.loading = true;
    const k = this.keyword.trim();
    // 有关键字时忽略职称过滤（全量搜索），无关键字时应用过滤
    const f = k ? TitleLevel.UNKNOWN : this.filter;
    CraftsmanData.search(k, f, 200).then((list: Craftsman[]) => {
      this.craftsmen = list.slice();
      this.refreshKey++;
      this.loading = false;
    }).catch((_e: Error) => {
      this.loading = false;
    });
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({
        title: '工艺师查询',
        showBack: true,
        rightText: '科普',
        onRight: () => {
          router.pushUrl({ url: 'pages/TitleGuidePage' });
        }
      });

      // 搜索框
      this.SearchBar();

      // 筛选条
      this.FilterRow();

      // 列表(loading 期间不显示空状态,避免闪烁)
      if (this.craftsmen.length === 0 && !this.loading) {
        EmptyState({
          title: '没有找到工艺师',
          subtitle: '换个关键词试试,或前往科普页了解职称体系',
          actionText: '查看科普',
          onAction: () => {
            router.pushUrl({ url: 'pages/TitleGuidePage' });
          }
        });
      } else {
        Scroll() {
          Column() {
            // 顶部提示
            this.OfficialNotice();

            ForEach(this.craftsmen, (c: Craftsman) => {
              this.CraftsmanCard(c);
            }, (item: Craftsman) => `${this.refreshKey}-${item.id}`);

            Row().height(80);
          }
          .width('100%');
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring);
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  @Builder
  SearchBar() {
    Row() {
      Text('🔍')
        .fontSize(14)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .margin({ left: 12, right: 8 });
      TextInput({ text: this.keyword, placeholder: '搜索工艺师姓名 / 师承 / 擅长器型' })
        .placeholderColor(HuJiColor.TEXT_TERTIARY)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .fontSize(HuJiSize.FONT_BODY_M)
        .backgroundColor('#00000000')
        .layoutWeight(1)
        .height(40)
        .onChange((v: string) => {
          this.keyword = v;
          this.refresh();
        });
      if (this.keyword) {
        Text('×')
          .fontSize(20)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .padding({ left: 8, right: 12 })
          .onClick(() => {
            this.keyword = '';
            this.refresh();
          });
      }
    }
    .width('92%')
    .height(44)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(22)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  FilterRow() {
    Scroll() {
      Row() {
        ForEach(this.chips, (chip: FilterChip) => {
          this.ChipItem(chip.label, chip.value);
        }, (item: FilterChip) => 'chip-' + item.label);
      }
      .padding({ left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL });
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
    .height(50)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  ChipItem(label: string, value: TitleLevel) {
    Text(label)
      .fontSize(HuJiSize.FONT_CAPTION)
      .fontColor(this.filter === value ? HuJiColor.BRAND_ACCENT : HuJiColor.TEXT_SECONDARY)
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .borderRadius(16)
      .backgroundColor(this.filter === value ? '#33B8743D' : HuJiColor.SURFACE)
      .border({
        width: this.filter === value ? 1 : 0,
        color: HuJiColor.BRAND_PRIMARY
      })
      .margin({ right: 8 })
      .onClick(() => {
        if (this.filter !== value) {
          this.filter = value;
          this.refresh();
        }
      });
  }

  @Builder
  OfficialNotice() {
    Row() {
      Text('ⓘ')
        .fontSize(14)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .margin({ right: 8 });
      Column() {
        Text(`收录 ${this.totalCount} 位工艺师 · 国大师 / 陶艺大师 / 省大师 / 名人 / 研高 / 高工 / 工艺师`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text('数据整理自公开资料,权威核验请前往宜兴工艺美术职称官方查询系统')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .margin({ top: 2 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);
    }
    .width('92%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor('#1AB8743D')
    .borderRadius(HuJiSize.RADIUS_S)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });
  }

  @Builder
  CraftsmanCard(c: Craftsman) {
    Row() {
      // 左侧头像(首字)
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(60)
          .height(60)
          .borderRadius(30)
          .linearGradient({
            angle: 135,
            colors: [['#5C3220', 0], ['#1A0E08', 1]]
          });
        Text(c.name.charAt(0))
          .fontSize(24)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.BRAND_ACCENT);
      };

      Column() {
        // 第一行:姓名 + 验证标
        Row() {
          Text(c.name)
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY);
          if (c.isVerified) {
            Text(' ✓')
              .fontSize(12)
              .fontColor(HuJiColor.SUCCESS)
              .margin({ left: 4 });
          } else {
            Text(' ⚠')
              .fontSize(12)
              .fontColor(HuJiColor.WARNING)
              .margin({ left: 4 });
          }
        }
        .width('100%');

        // 第二行:职称(完整名称)
        Text(c.hasTitle() ? levelLabel(c.topLevel()) : '未评级')
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(c.hasTitle() ? levelColor(c.topLevel()) : HuJiColor.TEXT_TERTIARY)
          .margin({ top: 6 });

        // 第三行:出生日期(可选)
        if (c.hasBirth()) {
          Text(c.ageStr())
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY)
            .margin({ top: 4 });
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: HuJiSize.SPACE_M });

      Text('›')
        .fontSize(20)
        .fontColor(HuJiColor.TEXT_TERTIARY);
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .margin({ bottom: HuJiSize.SPACE_M })
    .alignSelf(ItemAlign.Center)
    .onClick(() => {
      router.pushUrl({ url: 'pages/CraftsmanDetailPage', params: { name: c.name } });
    });
  }
}
