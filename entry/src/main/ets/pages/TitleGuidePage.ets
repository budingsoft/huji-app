import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';

interface TitleEntry {
  name: string;
  short: string;
  granter: string;
  desc: string;
  level: number;
}

interface FakeEntry {
  name: string;
  why: string;
}

@Entry
@Component
struct TitleGuidePage {
  private officialTitles: TitleEntry[] = [
    { name: '中国工艺美术大师', short: '国大师', granter: '人社部', desc: '紫砂行业最高荣誉,1979 年起评,数年评一次。截至目前宜兴紫砂在世国大师不足 10 人', level: 9 },
    { name: '中国陶瓷艺术大师', short: '陶艺大师', granter: '中国轻工业联合会 / 中国陶瓷工业协会', desc: '与国大师并列的国家级荣誉,2003 年起评', level: 8 },
    { name: '江苏省工艺美术大师', short: '省大师', granter: '江苏省人社厅', desc: '省级最高,数年评一次,人数有限', level: 7 },
    { name: '江苏省工艺美术名人', short: '省名人', granter: '江苏省工美行业协会', desc: '省级荣誉,低于省大师', level: 6 },
    { name: '研究员级高级工艺美术师', short: '研高', granter: '江苏省人社厅', desc: '正高级职称,2008 年后规范评定', level: 5 },
    { name: '高级工艺美术师', short: '高工', granter: '江苏省人社厅', desc: '副高级职称', level: 4 },
    { name: '工艺美术师', short: '中工 / 工艺师', granter: '江苏省人社厅', desc: '中级职称', level: 3 },
    { name: '助理工艺美术师', short: '助工', granter: '江苏省人社厅', desc: '初级职称', level: 2 },
    { name: '工艺美术员', short: '员级', granter: '江苏省人社厅', desc: '入门职称', level: 1 }
  ];

  private fakeTitles: FakeEntry[] = [
    { name: '国际紫砂大师 / 国际工艺美术大师', why: '国际无任何机构有权评定中国紫砂职称,纯野鸡' },
    { name: '世界陶瓷艺术大师', why: '与上同理,无任何官方背景' },
    { name: '联合国 XXX 协会颁发的大师', why: '联合国从未授权颁发紫砂职称' },
    { name: '亚太地区工艺美术大师', why: '私人协会自创,购买即得' },
    { name: '某某协会终身荣誉大师', why: '协会层级越奇怪越要警惕' },
    { name: '非遗传承人(地方民间组织发的)', why: '只有省级以上文化部门认定的非遗传承人才有效' }
  ];

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: '职称科普' });

      Scroll() {
        Column() {
          // 顶部说明
          this.IntroCard();

          // 正规职称
          Text('一、正规职称(政府认定)')
            .fontSize(HuJiSize.FONT_TITLE_S)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.BRAND_ACCENT)
            .alignSelf(ItemAlign.Start)
            .margin({ left: '4%', top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });

          ForEach(this.officialTitles, (t: TitleEntry) => {
            this.OfficialCard(t);
          }, (item: TitleEntry) => 'official-' + item.name);

          // 野鸡职称
          Text('二、野鸡职称(警惕!)')
            .fontSize(HuJiSize.FONT_TITLE_S)
            .fontWeight(HuJiFont.WEIGHT_BOLD)
            .fontColor(HuJiColor.WARNING)
            .alignSelf(ItemAlign.Start)
            .margin({ left: '4%', top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });

          ForEach(this.fakeTitles, (f: FakeEntry) => {
            this.FakeCard(f);
          }, (item: FakeEntry) => 'fake-' + item.name);

          // 三大判断标准
          this.RuleCard();

          // 官方查询入口
          this.OfficialPortalCard();

          Row().height(80);
        }
        .width('100%');
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring);
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  @Builder
  IntroCard() {
    Column() {
      Text('为什么要看职称?')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY);
      Text('紫砂壶的价格往往与作者职称挂钩。一把"国大师"作品和一把"工艺美术员"作品的价格可能相差千倍。\n\n但市面上充斥着「花钱买来的协会职称」,如不加分辨,极易花高价买到普通工的作品。')
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .lineHeight(24)
        .margin({ top: HuJiSize.SPACE_M });
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  @Builder
  OfficialCard(t: TitleEntry) {
    Row() {
      Column() {
        Text(t.level.toString())
          .fontSize(20)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.BRAND_ACCENT);
        Text('级')
          .fontSize(10)
          .fontColor(HuJiColor.TEXT_TERTIARY);
      }
      .width(48)
      .height(48)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .borderRadius(24)
      .backgroundColor('#33B8743D');

      Column() {
        Row() {
          Text(t.name)
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
            .fontColor(HuJiColor.TEXT_PRIMARY);
          Text(' (' + t.short + ')')
            .fontSize(HuJiSize.FONT_CAPTION)
            .fontColor(HuJiColor.TEXT_TERTIARY);
        }
        Text(t.granter)
          .fontSize(10)
          .fontColor(HuJiColor.SUCCESS)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(6)
          .backgroundColor('#1A7FA666')
          .margin({ top: 4 });
        Text(t.desc)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .lineHeight(18)
          .margin({ top: 6 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: HuJiSize.SPACE_M });
    }
    .alignItems(VerticalAlign.Top)
    .width('92%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_M)
    .alignSelf(ItemAlign.Center)
    .margin({ bottom: HuJiSize.SPACE_S });
  }

  @Builder
  FakeCard(f: FakeEntry) {
    Row() {
      Text('⚠')
        .fontSize(20)
        .fontColor(HuJiColor.WARNING)
        .margin({ right: 12 });
      Column() {
        Text(f.name)
          .fontSize(HuJiSize.FONT_BODY_M)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(f.why)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_TERTIARY)
          .lineHeight(18)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);
    }
    .alignItems(VerticalAlign.Top)
    .width('92%')
    .padding(HuJiSize.SPACE_M)
    .backgroundColor('#1AC04848')
    .borderRadius(HuJiSize.RADIUS_M)
    .border({ width: 0.5, color: HuJiColor.WARNING })
    .alignSelf(ItemAlign.Center)
    .margin({ bottom: HuJiSize.SPACE_S });
  }

  @Builder
  RuleCard() {
    Column() {
      Text('三、三大鉴别原则')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_BOLD)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .margin({ bottom: HuJiSize.SPACE_M });

      this.Rule('1', '看颁发机构', '只认「人社厅 / 人社部 / 中国轻工业联合会 / 中国陶瓷工业协会」颁发的');
      this.Rule('2', '看带不带「中国 / 江苏省」', '前缀必须是国家或省份,不能是「国际」「世界」「亚太」');
      this.Rule('3', '看能否在官方系统查到', '宜兴工艺美术职称查询系统是唯一权威渠道');
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_XL });
  }

  @Builder
  Rule(num: string, title: string, desc: string) {
    Row() {
      Column() {
        Text(num)
          .fontSize(16)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.BRAND_ACCENT);
      }
      .width(28)
      .height(28)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .borderRadius(14)
      .backgroundColor('#33B8743D');

      Column() {
        Text(title)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(desc)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .lineHeight(20)
          .margin({ top: 4 });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: HuJiSize.SPACE_M });
    }
    .alignItems(VerticalAlign.Top)
    .width('100%')
    .padding({ top: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_M });
  }

  @Builder
  OfficialPortalCard() {
    Column() {
      Text('🛡 官方查询渠道')
        .fontSize(HuJiSize.FONT_BODY_L)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.BRAND_ACCENT);
      Text('宜兴工艺美术(紫砂)专业技术职称查询系统')
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_S });
      Text('由宜兴市工艺美术行业协会主办,可输入工艺师姓名查询其官方认定的职称等级与评定年份。')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .lineHeight(20)
        .margin({ top: HuJiSize.SPACE_S });
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor('#1AB8743D')
    .borderRadius(HuJiSize.RADIUS_L)
    .border({ width: 1, color: HuJiColor.BRAND_PRIMARY })
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_XL });
  }
}
