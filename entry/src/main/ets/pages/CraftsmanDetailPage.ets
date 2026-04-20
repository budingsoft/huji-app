import { router, promptAction } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { CraftsmanData } from '../service/CraftsmanData';
import { GovCertService, GovCertRecord } from '../service/GovCertService';
import { Craftsman, Title, TitleLevel, levelLabel, levelColor, granterLabel, TitleGranter } from '../model/Craftsman';
import { HuJiNavBar } from '../components/HuJiNavBar';

@Entry
@Component
struct CraftsmanDetailPage {
  @State craftsman: Craftsman | null = null;
  @State govRecords: GovCertRecord[] = [];

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const params = router.getParams() as Record<string, string>;
    const id = params?.id;
    const name = params?.name;
    if (name) {
      this.craftsman = await CraftsmanData.findByName(name);
      this.govRecords = GovCertService.getInstance().getByName(name);
      return;
    }
    if (id) {
      this.craftsman = await CraftsmanData.findById(id);
      if (this.craftsman) {
        this.govRecords = GovCertService.getInstance().getByName(this.craftsman.name);
      }
    }
  }

  private async copySourceUrl(url: string): Promise<void> {
    if (!url) return;
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url);
      await pasteboard.getSystemPasteboard().setData(data);
      promptAction.showToast({ message: '公示原文链接已复制' });
    } catch (e) {
      promptAction.showToast({ message: '复制失败' });
    }
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: this.craftsman ? this.craftsman.name : '工艺师详情' });

      if (!this.craftsman) {
        Column() {
          Text('未找到该工艺师')
            .fontSize(HuJiSize.FONT_BODY_L)
            .fontColor(HuJiColor.TEXT_TERTIARY);
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center);
      } else {
        Scroll() {
          Column() {
            this.HeroSection();

            if (this.craftsman!.warning) {
              this.WarningCard();
            }

            if (this.govRecords.length > 0) {
              this.GovCertSection();
            }

            this.TitlesSection();

            this.BioSection();

            if (this.craftsman!.achievements.length > 0) {
              this.AchievementsSection();
            }

            this.MetaSection();

            this.OfficialQueryHint();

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

  private heroTopTitle(): TitleLevel {
    const t = this.craftsman!.topTitle();
    return t ? t.level : TitleLevel.UNKNOWN;
  }

  private heroTopOfficial(): boolean {
    const t = this.craftsman!.topTitle();
    return t !== null && t.official;
  }

  @Builder
  HeroSection() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Column()
        .width('100%')
        .height(220)
        .linearGradient({
          angle: 135,
          colors: this.craftsman!.isVerified
            ? [['#5C3220', 0], ['#1A0E08', 1]]
            : [['#5A4020', 0], ['#1A1208', 1]]
        });

      Circle({ width: 200, height: 200 })
        .fill('#00000000')
        .stroke(HuJiColor.BRAND_PRIMARY)
        .strokeWidth(0.6)
        .opacity(0.3)
        .position({ x: '60%', y: '5%' });

      Column() {
        Row() {
          // 头像首字
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width(72)
              .height(72)
              .borderRadius(36)
              .backgroundColor('#33D4AF7A')
              .border({ width: 1.5, color: HuJiColor.BRAND_ACCENT });
            Text(this.craftsman!.name.charAt(0))
              .fontSize(32)
              .fontWeight(HuJiFont.WEIGHT_BOLD)
              .fontColor(HuJiColor.BRAND_ACCENT);
          };

          Column() {
            Row() {
              Text(this.craftsman!.name)
                .fontSize(HuJiSize.FONT_TITLE_L)
                .fontWeight(HuJiFont.WEIGHT_BOLD)
                .fontColor(HuJiColor.TEXT_PRIMARY);
              if (this.craftsman!.isVerified) {
                Text('已验证')
                  .fontSize(10)
                  .fontColor(HuJiColor.SUCCESS)
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .borderRadius(6)
                  .backgroundColor('#1A7FA666')
                  .margin({ left: 8 });
              } else {
                Text('争议')
                  .fontSize(10)
                  .fontColor(HuJiColor.WARNING)
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .borderRadius(6)
                  .backgroundColor('#33D4A24A')
                  .margin({ left: 8 });
              }
            }
            if (this.heroTopOfficial()) {
              Text(levelLabel(this.heroTopTitle()))
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontColor(levelColor(this.heroTopTitle()))
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .margin({ top: 6 });
            }
            Text(this.craftsman!.ageStr() + ' · ' + this.craftsman!.hometown)
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .margin({ top: 4 });
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: HuJiSize.SPACE_L });
        };
      }
      .padding(HuJiSize.SPACE_XL)
      .width('100%');
    }
    .width('100%')
    .height(220);
  }

  @Builder
  WarningCard() {
    Row() {
      Text('⚠')
        .fontSize(20)
        .fontColor(HuJiColor.WARNING)
        .margin({ right: 10 });
      Text(this.craftsman!.warning)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .lineHeight(22)
        .layoutWeight(1);
    }
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor('#33D4A24A')
    .borderRadius(HuJiSize.RADIUS_M)
    .border({ width: 1, color: HuJiColor.WARNING })
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  @Builder
  GovCertSection() {
    Column() {
      Row() {
        Text('🛡')
          .fontSize(16)
          .fontColor(HuJiColor.SUCCESS)
          .margin({ right: 8 });
        Text('官方公示记录')
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY);
        Text(` · ${this.govRecords.length} 条`)
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.SUCCESS);
      };
      Text('来源: 宜兴市政府 / 无锡市人社局公示公告 · 同名非同人请核对工作单位')
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .lineHeight(16)
        .margin({ top: 4, bottom: HuJiSize.SPACE_M });

      ForEach(this.govRecords, (r: GovCertRecord) => {
        Column() {
          Row() {
            Text(r.year > 0 ? r.year.toString() : '—')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.BRAND_ACCENT)
              .width(48);
            Text(r.qualification || '未知资格')
              .fontSize(HuJiSize.FONT_BODY_M)
              .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
              .fontColor(HuJiColor.TEXT_PRIMARY)
              .layoutWeight(1);
          }
          .width('100%');

          if (r.org) {
            Text('单位: ' + r.org)
              .fontSize(HuJiSize.FONT_CAPTION)
              .fontColor(HuJiColor.TEXT_SECONDARY)
              .margin({ top: 4 })
              .width('100%');
          }

          Row() {
            Text(r.sourceAgency || '公示公告')
              .fontSize(10)
              .fontColor(HuJiColor.TEXT_TERTIARY)
              .layoutWeight(1);
            Text('复制公示链接 ›')
              .fontSize(10)
              .fontColor(HuJiColor.BRAND_ACCENT);
          }
          .width('100%')
          .margin({ top: 6 });
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding(HuJiSize.SPACE_M)
        .backgroundColor('#1A7FA666')
        .borderRadius(HuJiSize.RADIUS_S)
        .border({ width: 0.5, color: HuJiColor.SUCCESS })
        .margin({ bottom: HuJiSize.SPACE_S })
        .onClick(() => {
          this.copySourceUrl(r.sourceUrl);
        });
      }, (r: GovCertRecord, idx: number) => `gov-${idx}-${r.year}-${r.qualification}`);
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .border({ width: 1, color: HuJiColor.SUCCESS })
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }

  @Builder
  TitlesSection() {
    Column() {
      Text('职称履历')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });

      ForEach(this.sortedTitles(), (t: Title) => {
        Row() {
          // 时间轴左点
          Column() {
            Circle({ width: 12, height: 12 })
              .fill(t.official ? HuJiColor.BRAND_ACCENT : HuJiColor.WARNING);
          }
          .width(20)
          .alignItems(HorizontalAlign.Center);

          Column() {
            Row() {
              Text(t.name)
                .fontSize(HuJiSize.FONT_BODY_L)
                .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
                .fontColor(t.official ? HuJiColor.TEXT_PRIMARY : HuJiColor.TEXT_TERTIARY)
                .layoutWeight(1);
              if (t.grantYear > 0) {
                Text(t.grantYear.toString())
                  .fontSize(HuJiSize.FONT_CAPTION)
                  .fontColor(HuJiColor.TEXT_TERTIARY);
              }
            }
            .width('100%');

            Row() {
              Text(granterLabel(t.granter))
                .fontSize(10)
                .fontColor(t.granter === TitleGranter.FAKE ? HuJiColor.WARNING : HuJiColor.BRAND_ACCENT)
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(6)
                .backgroundColor(t.granter === TitleGranter.FAKE ? '#33D4A24A' : '#33B8743D');
              if (!t.official) {
                Text('  非官方认可')
                  .fontSize(10)
                  .fontColor(HuJiColor.WARNING)
                  .margin({ left: 6 });
              }
            }
            .margin({ top: 6 });
          }
          .alignItems(HorizontalAlign.Start)
          .padding(HuJiSize.SPACE_M)
          .backgroundColor(HuJiColor.SURFACE)
          .borderRadius(HuJiSize.RADIUS_M)
          .layoutWeight(1)
          .margin({ left: HuJiSize.SPACE_M, bottom: HuJiSize.SPACE_S });
        }
        .alignItems(VerticalAlign.Top)
        .width('100%');
      }, (item: Title) => item.name + '-' + item.grantYear);
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .alignSelf(ItemAlign.Center);
  }

  private sortedTitles(): Title[] {
    return this.craftsman!.titles.slice().sort((a, b) => b.grantYear - a.grantYear);
  }

  @Builder
  BioSection() {
    Column() {
      Text('人物介绍')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });
      Text(this.craftsman!.bio)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .lineHeight(24);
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
  AchievementsSection() {
    Column() {
      Text('代表作与成就')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });
      ForEach(this.craftsman!.achievements, (item: string, idx: number) => {
        Row() {
          Text('· ')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.BRAND_ACCENT);
          Text(item)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .lineHeight(22)
            .layoutWeight(1);
        }
        .width('100%')
        .padding({ top: 4, bottom: 4 });
      }, (item: string, idx: number) => `ach-${idx}-${item}`);
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  MetaSection() {
    Column() {
      Text('师承与擅长')
        .fontSize(HuJiSize.FONT_TITLE_S)
        .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .margin({ top: HuJiSize.SPACE_XL, bottom: HuJiSize.SPACE_M });

      this.MetaRow('师承', this.craftsman!.master || '不详');
      this.MetaRow('擅长器型', this.craftsman!.shapes.length > 0 ? this.craftsman!.shapes.join(' / ') : '不详');
      this.MetaRow('擅用泥料', this.craftsman!.clays.length > 0 ? this.craftsman!.clays.join(' / ') : '不详');
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor(HuJiColor.SURFACE)
    .borderRadius(HuJiSize.RADIUS_L)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_M });
  }

  @Builder
  MetaRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_TERTIARY)
        .width(70);
      Text(value)
        .fontSize(HuJiSize.FONT_BODY_M)
        .fontColor(HuJiColor.TEXT_PRIMARY)
        .layoutWeight(1);
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 });
  }

  @Builder
  OfficialQueryHint() {
    Column() {
      Row() {
        Text('🛡')
          .fontSize(14)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .margin({ right: 8 });
        Text('权威核验')
          .fontSize(HuJiSize.FONT_CAPTION)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD);
      }
      Text('正规职称由江苏省人社厅、中国轻工业联合会等政府机构评定。\n请前往「宜兴工艺美术(紫砂)专业技术职称查询系统」核实最新结果。')
        .fontSize(HuJiSize.FONT_CAPTION)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .lineHeight(20)
        .margin({ top: HuJiSize.SPACE_S });
    }
    .alignItems(HorizontalAlign.Start)
    .width('92%')
    .padding(HuJiSize.SPACE_L)
    .backgroundColor('#1AB8743D')
    .borderRadius(HuJiSize.RADIUS_M)
    .alignSelf(ItemAlign.Center)
    .margin({ top: HuJiSize.SPACE_L });
  }
}
