import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';

interface FeaturePage {
  icon: string;
  iconColor: string;
  title: string;
  subtitle: string;
  desc: string;
  highlights: string[];
  bgGradient: [ResourceColor, number][];
}

@Entry
@Component
struct FeatureTourPage {
  @State currentIndex: number = 0;
  @State iconScale: number = 1.0;
  @State textOpacity: number = 1.0;
  @State textTranslateY: number = 0;
  private swiperController: SwiperController = new SwiperController();

  private features: FeaturePage[] = [
    {
      icon: '◈',
      iconColor: '#B8743D',
      title: '壶藏管理',
      subtitle: 'Pot Cabinet',
      desc: '为每一把紫砂壶建立专属档案',
      highlights: ['完整记录壶型 · 泥料 · 工艺师', '无限收藏壶藏，分类置顶', '封面自动同步首日打卡照'],
      bgGradient: [['#5C3220', 0], ['#1A0E08', 1]],
    },
    {
      icon: '✓',
      iconColor: '#7FA666',
      title: '每日打卡',
      subtitle: 'Daily Check-in',
      desc: '记录每一次养护的细节与心境',
      highlights: ['茶种 · 心情 · 养壶笔记', '热力图可视化打卡连续天数', '定时提醒不错过每日一泡'],
      bgGradient: [['#3A4A2A', 0], ['#0F1508', 1]],
    },
    {
      icon: '◉',
      iconColor: '#D4AF7A',
      title: '包浆时间轴',
      subtitle: 'Patina Timeline',
      desc: '见证紫砂从朴素到温润的蜕变',
      highlights: ['参考图叠加拍摄引导', '一键生成包浆延时视频', '跨时间对比包浆变化'],
      bgGradient: [['#8C6531', 0], ['#2C1810', 1]],
    },
    {
      icon: '⬡',
      iconColor: '#B8743D',
      title: 'AI 智能识壶',
      subtitle: 'AI Recognition',
      desc: '拍一张照片，AI 为你鉴赏',
      highlights: ['识别 22 种经典器型', '分析泥料 · 工艺 · 估价', '一键录入壶柜，省去输入'],
      bgGradient: [['#5A3A2A', 0], ['#1A0E0A', 1]],
    },
    {
      icon: '✦',
      iconColor: '#D4AF7A',
      title: '紫砂知识图谱',
      subtitle: 'Knowledge Graph',
      desc: '133 种器型 · 29 种泥料 · 1194 脉络',
      highlights: ['师承脉络图谱，一键追溯', '器型族谱 · 泥料图鉴', 'AI 生成泥料样品对照图'],
      bgGradient: [['#3A2A5C', 0], ['#100818', 1]],
    },
    {
      icon: '☁',
      iconColor: '#6AA8D4',
      title: '数据备份',
      subtitle: 'Cloud Backup',
      desc: '本地与云端双重保险',
      highlights: ['ZIP 一键导出全部数据', '华为账号云同步', '换机无忧，壶藏永存'],
      bgGradient: [['#2A3F5C', 0], ['#081018', 1]],
    },
    {
      icon: '◆',
      iconColor: '#D4AF7A',
      title: '开启你的养壶日记',
      subtitle: 'Let\'s Begin',
      desc: '让每一把壶，都有自己的成长故事',
      highlights: ['限时免费体验全部功能', '专业紫砂知识库离线可用', '精心打磨的中式美学设计'],
      bgGradient: [['#B8743D', 0], ['#5C3220', 1]],
    },
  ];

  aboutToAppear(): void {
    this.animateIn();
  }

  private animateIn(): void {
    // 进入动画：图标从小变大，文字从下滑入淡入
    this.iconScale = 0.5;
    this.textOpacity = 0;
    this.textTranslateY = 20;
    animateTo({
      duration: 500,
      curve: Curve.EaseOut,
    }, () => {
      this.iconScale = 1.0;
    });
    animateTo({
      duration: 600,
      delay: 200,
      curve: Curve.EaseOut,
    }, () => {
      this.textOpacity = 1.0;
      this.textTranslateY = 0;
    });
  }

  private onPageChange(index: number): void {
    this.currentIndex = index;
    this.animateIn();
  }

  private onFinish(): void {
    router.back();
  }

  build() {
    Stack({ alignContent: Alignment.BottomStart }) {
      // ==== Swiper ====
      Swiper(this.swiperController) {
        ForEach(this.features, (item: FeaturePage, idx: number) => {
          this.FeatureSlide(item, idx);
        }, (item: FeaturePage) => 'ft-' + item.title);
      }
      .loop(false)
      .indicator(false)
      .onChange((index: number) => { this.onPageChange(index); })
      .width('100%')
      .height('100%');

      // ==== 顶部跳过 ====
      Row() {
        Blank().layoutWeight(1);
        if (this.currentIndex < this.features.length - 1) {
          Text('跳过')
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_PRIMARY)
            .opacity(0.6)
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .borderRadius(16)
            .backgroundColor('#33000000')
            .onClick(() => { this.onFinish(); });
        }
      }
      .width('92%')
      .position({ x: '4%', y: 56 });

      // ==== 底部指示器 + 按钮 ====
      Column() {
        // 圆点指示器
        Row() {
          ForEach(this.features, (_: FeaturePage, idx: number) => {
            Column()
              .width(this.currentIndex === idx ? 24 : 8)
              .height(8)
              .borderRadius(4)
              .backgroundColor(this.currentIndex === idx ? HuJiColor.BRAND_ACCENT : '#66FFFFFF')
              .margin({ left: 4, right: 4 })
              .animation({ duration: 300, curve: Curve.EaseOut });
          }, (_: FeaturePage, idx: number) => 'dot-' + idx);
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ bottom: HuJiSize.SPACE_L });

        // 下一步 / 开始按钮
        Button(this.currentIndex === this.features.length - 1 ? '开始使用' : '下一步')
          .width('80%')
          .height(52)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontWeight(HuJiFont.WEIGHT_SEMIBOLD)
          .fontColor(HuJiColor.TEXT_INVERSE)
          .backgroundColor(HuJiColor.BRAND_ACCENT)
          .borderRadius(26)
          .onClick(() => {
            if (this.currentIndex === this.features.length - 1) {
              this.onFinish();
            } else {
              this.swiperController.showNext();
            }
          });
      }
      .width('100%')
      .padding({ bottom: 48 });
    }
    .width('100%')
    .height('100%');
  }

  @Builder
  FeatureSlide(item: FeaturePage, idx: number) {
    Stack() {
      // 渐变背景
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 160,
          colors: item.bgGradient,
        });

      // 装饰圆环
      Circle({ width: 400, height: 400 })
        .fill('#00000000')
        .stroke(HuJiColor.BRAND_ACCENT)
        .strokeWidth(0.8)
        .opacity(0.08)
        .position({ x: '-10%', y: '15%' });

      Circle({ width: 300, height: 300 })
        .fill('#00000000')
        .stroke(HuJiColor.BRAND_ACCENT)
        .strokeWidth(0.5)
        .opacity(0.06)
        .position({ x: '60%', y: '55%' });

      // 主内容
      Column() {
        Row().height(120);

        // 大图标
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width(140)
            .height(140)
            .borderRadius(70)
            .backgroundColor('#33FFFFFF')
            .opacity(0.15);
          Column()
            .width(100)
            .height(100)
            .borderRadius(50)
            .backgroundColor('#44FFFFFF')
            .opacity(0.2);
          Text(item.icon)
            .fontSize(64)
            .fontColor(item.iconColor)
            .fontWeight(HuJiFont.WEIGHT_BOLD);
        }
        .scale({ x: this.currentIndex === idx ? this.iconScale : 1.0,
                 y: this.currentIndex === idx ? this.iconScale : 1.0 });

        // 英文副标题
        Text(item.subtitle)
          .fontSize(12)
          .fontColor(HuJiColor.BRAND_ACCENT)
          .letterSpacing(3)
          .opacity(0.8)
          .margin({ top: HuJiSize.SPACE_XXL })
          .translate({ y: this.currentIndex === idx ? this.textTranslateY : 0 })
          .opacity(this.currentIndex === idx ? this.textOpacity * 0.8 : 0.8);

        // 中文主标题
        Text(item.title)
          .fontSize(HuJiSize.FONT_TITLE_L)
          .fontWeight(HuJiFont.WEIGHT_BOLD)
          .fontColor(HuJiColor.TEXT_PRIMARY)
          .margin({ top: HuJiSize.SPACE_S })
          .translate({ y: this.currentIndex === idx ? this.textTranslateY : 0 })
          .opacity(this.currentIndex === idx ? this.textOpacity : 1);

        // 描述
        Text(item.desc)
          .fontSize(HuJiSize.FONT_BODY_L)
          .fontColor(HuJiColor.TEXT_SECONDARY)
          .opacity(0.85)
          .textAlign(TextAlign.Center)
          .margin({ top: HuJiSize.SPACE_M, left: HuJiSize.SPACE_XL, right: HuJiSize.SPACE_XL })
          .translate({ y: this.currentIndex === idx ? this.textTranslateY : 0 })
          .opacity(this.currentIndex === idx ? this.textOpacity * 0.85 : 0.85);

        // 高亮列表
        Column() {
          ForEach(item.highlights, (h: string) => {
            Row() {
              Text('◆')
                .fontSize(10)
                .fontColor(HuJiColor.BRAND_ACCENT)
                .margin({ right: 10 });
              Text(h)
                .fontSize(HuJiSize.FONT_BODY_M)
                .fontColor(HuJiColor.TEXT_PRIMARY)
                .opacity(0.9);
            }
            .width('100%')
            .padding({ top: 8, bottom: 8 });
          }, (h: string) => 'h-' + h);
        }
        .width('75%')
        .alignItems(HorizontalAlign.Start)
        .margin({ top: HuJiSize.SPACE_XXXL })
        .translate({ y: this.currentIndex === idx ? this.textTranslateY * 1.5 : 0 })
        .opacity(this.currentIndex === idx ? this.textOpacity : 1);
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center);
    }
    .width('100%')
    .height('100%');
  }
}
