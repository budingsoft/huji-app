import { HuJiColor } from '../common/Theme';

interface GraphNode {
  name: string;
  x: number;
  y: number;
  radius: number;
  color: string;
  role: string;
}

/** 辐射状师承关系图 — 支持双指缩放和拖动 */
@Component
export struct LineageGraph {
  @Prop @Watch('onCenterChange') centerName: string = '';
  @Prop @Watch('onCenterChange') masters: string[] = [];
  @Prop @Watch('onCenterChange') apprentices: string[] = [];
  @Prop centerLevel: number = 0;
  onNodeTap?: (name: string) => void;

  // 缩放/平移状态
  @State zoom: number = 1.0;
  @State offsetX: number = 0;
  @State offsetY: number = 0;
  // 手势临时值
  private pinchStartZoom: number = 1.0;
  private panStartX: number = 0;
  private panStartY: number = 0;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  // 原始节点坐标（用于点击检测，不受变换影响）
  private nodes: GraphNode[] = [];
  // Canvas 实际尺寸（由 onReady 回调填充）
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;
  private ready: boolean = false;

  build() {
    Stack() {
      Canvas(this.context)
        .width('100%')
        .height(420)
        .backgroundColor(HuJiColor.BG_SECONDARY)
        .borderRadius(16)
        .clip(true)
        .onReady(() => {
          this.canvasWidth = this.context.width;
          this.canvasHeight = this.context.height;
          this.ready = true;
          this.drawGraph();
        })
        .gesture(
          GestureGroup(GestureMode.Parallel,
            // 点击：识别节点
            TapGesture({ count: 1, fingers: 1 })
              .onAction((event: GestureEvent) => {
                if (event.fingerList && event.fingerList.length > 0) {
                  const finger = event.fingerList[0];
                  this.handleTap(finger.localX, finger.localY);
                }
              }),
            // 拖动：平移
            PanGesture({ fingers: 1, distance: 8 })
              .onActionStart(() => {
                this.panStartX = this.offsetX;
                this.panStartY = this.offsetY;
              })
              .onActionUpdate((event: GestureEvent) => {
                this.offsetX = this.panStartX + event.offsetX;
                this.offsetY = this.panStartY + event.offsetY;
                this.drawGraph();
              }),
            // 双指：缩放
            PinchGesture({ fingers: 2, distance: 1 })
              .onActionStart(() => {
                this.pinchStartZoom = this.zoom;
              })
              .onActionUpdate((event: GestureEvent) => {
                const newZoom = this.pinchStartZoom * event.scale;
                this.zoom = Math.max(0.5, Math.min(3.0, newZoom));
                this.drawGraph();
              })
          )
        );

      // 右下角重置按钮
      Text('↺')
        .fontSize(18)
        .fontColor(HuJiColor.BRAND_ACCENT)
        .width(36)
        .height(36)
        .textAlign(TextAlign.Center)
        .borderRadius(18)
        .backgroundColor('#80000000')
        .position({ x: '88%', y: '82%' })
        .onClick(() => {
          this.zoom = 1.0;
          this.offsetX = 0;
          this.offsetY = 0;
          this.drawGraph();
        });

      // 左下角缩放比例
      Text(`${Math.round(this.zoom * 100)}%`)
        .fontSize(10)
        .fontColor(HuJiColor.TEXT_SECONDARY)
        .padding({ left: 8, right: 8, top: 4, bottom: 4 })
        .borderRadius(8)
        .backgroundColor('#80000000')
        .position({ x: 12, y: '86%' });
    }
    .width('100%')
    .height(420);
  }

  /** centerName / masters / apprentices 变化时重置视图并重绘 */
  private onCenterChange(): void {
    this.zoom = 1.0;
    this.offsetX = 0;
    this.offsetY = 0;
    if (this.ready) {
      this.drawGraph();
    }
  }

  private computeNodes(): void {
    this.nodes = [];
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w <= 0 || h <= 0) return;

    const cx = w / 2;
    const cy = h / 2;

    // 中心节点
    this.nodes.push({
      name: this.centerName,
      x: cx,
      y: cy,
      radius: 36,
      color: this.levelColor(this.centerLevel),
      role: 'center',
    });

    // 师父（上半弧）
    const masterList = this.masters.slice(0, 6);
    const masterCount = masterList.length;
    const radius = Math.min(w, h) * 0.36;
    for (let i = 0; i < masterCount; i++) {
      const angle = masterCount === 1
        ? -Math.PI / 2
        : -Math.PI + (Math.PI * (i + 0.5) / masterCount);
      this.nodes.push({
        name: masterList[i],
        x: cx + radius * Math.cos(angle),
        y: cy + radius * Math.sin(angle),
        radius: 24,
        color: HuJiColor.BRAND_PRIMARY,
        role: 'master',
      });
    }

    // 徒弟（下半弧）
    const apprenticeList = this.apprentices.slice(0, 10);
    const apprenticeCount = apprenticeList.length;
    for (let i = 0; i < apprenticeCount; i++) {
      const angle = apprenticeCount === 1
        ? Math.PI / 2
        : (Math.PI * (i + 0.5) / apprenticeCount);
      this.nodes.push({
        name: apprenticeList[i],
        x: cx + radius * Math.cos(angle),
        y: cy + radius * Math.sin(angle),
        radius: 20,
        color: HuJiColor.BRAND_SECONDARY,
        role: 'apprentice',
      });
    }
  }

  private drawGraph(): void {
    if (!this.ready) return;
    const ctx = this.context;
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w <= 0 || h <= 0) return;

    // 强制重置变换矩阵再清屏
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, w, h);

    this.computeNodes();

    const cx = w / 2;
    const cy = h / 2;

    // === 应用变换（以画布中心为原点缩放 + 平移） ===
    ctx.translate(cx + this.offsetX, cy + this.offsetY);
    ctx.scale(this.zoom, this.zoom);
    ctx.translate(-cx, -cy);

    // === 连线 ===
    ctx.strokeStyle = '#55D4AF7A';
    ctx.lineWidth = 1.5;
    for (const node of this.nodes) {
      if (node.role === 'center') continue;
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.lineTo(node.x, node.y);
      ctx.stroke();
    }

    // === 节点 ===
    for (const node of this.nodes) {
      if (node.role === 'center') {
        ctx.fillStyle = '#33D4AF7A';
        ctx.beginPath();
        ctx.arc(node.x, node.y, node.radius + 8, 0, 2 * Math.PI);
        ctx.fill();
      }

      ctx.fillStyle = node.color;
      ctx.beginPath();
      ctx.arc(node.x, node.y, node.radius, 0, 2 * Math.PI);
      ctx.fill();

      if (node.role === 'center') {
        ctx.strokeStyle = HuJiColor.BRAND_ACCENT;
        ctx.lineWidth = 2.5;
        ctx.beginPath();
        ctx.arc(node.x, node.y, node.radius, 0, 2 * Math.PI);
        ctx.stroke();
      }

      // 节点内显示完整姓名（字数多时自适应字号）
      ctx.fillStyle = '#F5EEE3';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      const fontSize = this.fitFontSize(node.name, node.radius * 2 - 8, node.role === 'center');
      ctx.font = `bold ${fontSize}px sans-serif`;
      ctx.fillText(node.name, node.x, node.y);
    }

    // === 角色标签（固定在顶部/底部，不受 translate 影响 —— 需要补偿回去） ===
    ctx.fillStyle = HuJiColor.TEXT_TERTIARY;
    ctx.font = '10px sans-serif';
    ctx.textAlign = 'center';
    if (this.masters.length > 0) {
      ctx.fillText('▲ 师父', cx, 24);
    }
    if (this.apprentices.length > 0) {
      ctx.fillText('▼ 徒弟', cx, h - 14);
    }

    // 重置变换（防止影响下次绘制）
    ctx.setTransform(1, 0, 0, 1, 0, 0);
  }

  /** 点击检测：触摸点反向变换到原始坐标系 */
  private handleTap(tx: number, ty: number): void {
    if (!this.ready || this.nodes.length === 0) return;
    const cx = this.canvasWidth / 2;
    const cy = this.canvasHeight / 2;
    const origX = (tx - cx - this.offsetX) / this.zoom + cx;
    const origY = (ty - cy - this.offsetY) / this.zoom + cy;

    for (const node of this.nodes) {
      const dx = origX - node.x;
      const dy = origY - node.y;
      if (dx * dx + dy * dy <= node.radius * node.radius) {
        if (node.role !== 'center' && this.onNodeTap) {
          this.onNodeTap(node.name);
        }
        return;
      }
    }
  }

  private levelColor(level: number): string {
    if (level >= 9) return '#B8743D';
    if (level >= 7) return '#7FA666';
    if (level >= 5) return '#D4A24A';
    return '#5C3220';
  }

  /** 根据节点宽度和姓名长度计算合适的字号 */
  private fitFontSize(name: string, maxWidth: number, isCenter: boolean): number {
    const len = name.length;
    if (isCenter) {
      // 中心节点：2字=20, 3字=16, 4字=14, 5+=12
      if (len <= 2) return 20;
      if (len === 3) return 16;
      if (len === 4) return 14;
      return 12;
    }
    // 普通节点：2字=14, 3字=11, 4字=9, 5+=8
    if (len <= 2) return 14;
    if (len === 3) return 11;
    if (len === 4) return 9;
    return 8;
  }
}
