# 壶记 · 产品与开发方案

> 项目代号:**HuJi**(壶记)
> 一句话定位:**让每一把紫砂壶都有自己的成长日记**
> 目标平台:HarmonyOS NEXT(API 12+)
> 开发语言:ArkTS / ArkUI

---

## 一、产品定位

### 1.1 用户画像
- **核心用户**:25-55 岁紫砂玩家(新手 60% / 中阶 30% / 资深 10%)
- **设备特征**:华为手机 + 平板 / 智慧屏 / 手表
- **付费意愿**:中高(¥30-200/年订阅可接受)
- **核心情感**:对自己藏壶有"养育感",希望看到包浆变化的记录

### 1.2 一句话价值主张
> **"打开壶柜,看见时光——你的每一把壶,都在变得更美。"**

### 1.3 与竞品的差异化
| 维度 | 淘壶人/紫砂江湖 | 壶查查/紫砂职称 | **壶记** |
|---|---|---|---|
| 产品形态 | 电商重型 | 单功能查询 | **情感型日活工具** |
| 留存机制 | 弱 | 极弱 | **每日打卡养成** |
| 鸿蒙特色 | 无 | 无 | **元服务卡片+多端** |
| 商业模式 | 抽佣 | 广告 | **订阅+增值导出** |

---

## 二、功能清单(MVP V1.0)

### A. 核心功能(必须)
1. **首页 · 今日打卡**
   - 当前主壶展示(大封面)
   - 连续打卡天数
   - 一键拍照打卡
   - 本周打卡热力
   - 快捷入口(壶柜/发现/我的)

2. **壶柜**
   - 多壶网格展示(2 列卡片)
   - 添加新壶
   - 长按编辑/删除/置顶
   - 排序(添加时间/最近养护)

3. **添加/编辑壶**
   - 封面图(拍照/相册)
   - 名称(必填)
   - 作者(选填)
   - 器型(下拉)
   - 泥料(下拉)
   - 容量(ml)
   - 购入日期
   - 购入价格
   - 来源/店铺
   - 备注

4. **壶详情 · 时间轴**
   - Hero 头图
   - 基本信息卡
   - 养壶统计(累计天数/累计照片/包浆评分)
   - 时间轴(每日打卡 + 笔记)
   - 对比视图(首日 vs 今日)
   - 删除/编辑/分享

5. **打卡页**
   - 拍照 / 选图
   - 笔记输入(本次冲泡的茶/感受)
   - 当前茶种标签
   - 心情标签
   - 保存到时间轴

6. **发现页**
   - 器型百科(20+ 经典器型)
   - 泥料百科(主要泥料)
   - 养壶知识(开壶/保养/避坑)
   - 工艺师百科(精选)

7. **我的页面**
   - 个人信息
   - 累计统计(藏壶数/打卡天数/连续天数)
   - 会员中心(订阅/权益)
   - 设置
   - 关于壶记

8. **设置**
   - 主题(深色/浅色/跟随系统)
   - 提醒(每日提醒时间)
   - 数据(导入/导出/清空)
   - 隐私
   - 版本

### B. 鸿蒙特色功能
9. **元服务桌面卡片(2x2 + 2x4)**
   - 显示当前主壶封面
   - 连续打卡天数
   - 一键打卡按钮
   - 跳转 App

10. **多端适配**(代码层预留)
    - 手机
    - 平板(双栏布局)
    - 折叠屏(展开态)

### C. 知识与内容
11. **器型百科**
12. **泥料百科**
13. **养壶知识**
14. **避坑指南**

---

## 三、技术架构

### 3.1 技术栈
| 层 | 技术 |
|---|---|
| UI | ArkUI(声明式) |
| 语言 | ArkTS(TypeScript 强类型) |
| 状态 | @State / @Prop / @Link / AppStorage |
| 路由 | Router / NavPathStack |
| 持久化 | @ohos.data.preferences + @ohos.file.fs |
| 图片 | Image + 文件系统 |
| 卡片 | FormExtensionAbility |
| 测试 | @ohos/hypium |

### 3.2 架构分层
```
┌─────────────────────────────────────┐
│  Pages (页面层)                      │
│  - HomePage / CabinetPage / ...      │
├─────────────────────────────────────┤
│  Components (组件层)                 │
│  - 通用组件、业务组件                │
├─────────────────────────────────────┤
│  ViewModel (视图模型层)              │
│  - 页面状态管理                      │
├─────────────────────────────────────┤
│  Service (服务层)                    │
│  - PotService / RecordService / ...  │
├─────────────────────────────────────┤
│  Repository (数据访问层)             │
│  - PreferencesRepo / FileRepo        │
├─────────────────────────────────────┤
│  Model (数据模型层)                  │
│  - Pot / Record / Note / User        │
└─────────────────────────────────────┘
```

### 3.3 目录结构
```
HuJi/
├── AppScope/                  # 应用级配置
│   ├── app.json5
│   └── resources/
├── entry/
│   ├── src/main/
│   │   ├── ets/
│   │   │   ├── entryability/  # Ability
│   │   │   ├── pages/         # 页面
│   │   │   ├── components/    # 通用组件
│   │   │   ├── model/         # 数据模型
│   │   │   ├── service/       # 业务服务
│   │   │   ├── viewmodel/     # 视图模型
│   │   │   ├── common/        # 工具/常量/主题
│   │   │   └── widget/        # 元服务卡片
│   │   ├── resources/
│   │   └── module.json5
│   ├── src/ohosTest/          # UI 测试
│   └── src/test/              # 单元测试
├── docs/                      # 文档
└── README.md
```

---

## 四、数据模型

### Pot(壶)
```ts
{
  id: string                // uuid
  name: string              // 壶名
  author?: string           // 作者
  shape: string             // 器型(西施/石瓢/...)
  clay: string              // 泥料
  capacityMl?: number       // 容量
  purchaseDate?: number     // 购入日期(timestamp)
  purchasePrice?: number    // 购入价
  source?: string           // 来源
  note?: string             // 备注
  coverPath: string         // 封面相对路径
  pinned: boolean           // 是否置顶
  createdAt: number
  updatedAt: number
}
```

### Record(打卡记录)
```ts
{
  id: string
  potId: string             // 关联壶
  imagePath: string         // 照片相对路径
  note?: string             // 笔记
  tea?: string              // 用茶
  mood?: string             // 心情标签
  createdAt: number         // 打卡时间
}
```

### UserProfile
```ts
{
  nickname: string
  avatarPath?: string
  isVip: boolean
  vipExpireAt?: number
  totalPots: number
  totalRecords: number
  streakDays: number
  longestStreak: number
}
```

---

## 五、UI 设计语言

### 5.1 设计哲学
- **东方美学**:留白、对称、含蓄
- **质感**:紫砂泥的颗粒感、温润感
- **高端**:大字号、精致细节、细微动效
- **沉浸**:深色为主,衬托紫砂的色泽

### 5.2 配色方案

#### 深色主题(默认)
| 角色 | 颜色 | 用途 |
|---|---|---|
| Background Primary | `#0F0B08` | 主背景(墨黑) |
| Background Secondary | `#1A130D` | 次背景(深褐) |
| Surface | `#221912` | 卡片表面 |
| Surface Elevated | `#2C2018` | 高亮表面 |
| Brand Primary | `#B8743D` | 紫砂主色(老段泥红棕) |
| Brand Secondary | `#8C4A2B` | 深紫砂(底槽清) |
| Brand Accent | `#D4AF7A` | 烫金点缀 |
| Text Primary | `#F5EEE3` | 主文字(米白) |
| Text Secondary | `#C5B8A5` | 次文字 |
| Text Tertiary | `#7A6F60` | 辅助文字 |
| Divider | `#33271D` | 分割线 |
| Success | `#7FA666` | 成功(竹绿) |
| Warning | `#D4A24A` | 警告 |
| Error | `#C04848` | 错误 |

#### 浅色主题
| 角色 | 颜色 |
|---|---|
| Background Primary | `#FAF6EF` |
| Surface | `#FFFFFF` |
| Brand Primary | `#8C4A2B` |
| Text Primary | `#2A1F15` |

### 5.3 字体规范
| 角色 | 字号 | 字重 |
|---|---|---|
| Display | 36 | 700 |
| Title L | 28 | 600 |
| Title M | 22 | 600 |
| Title S | 18 | 600 |
| Body L | 16 | 400 |
| Body M | 14 | 400 |
| Caption | 12 | 400 |

### 5.4 间距规范
4 / 8 / 12 / 16 / 20 / 24 / 32 / 48

### 5.5 圆角规范
- 卡片:`16vp`
- 按钮:`12vp`
- 头像:`50%`
- 大图:`20vp`

---

## 六、页面流转(导航图)

```
SplashPage
   ↓
MainTabPage ─┬─ HomePage(首页)
             ├─ CabinetPage(壶柜)
             ├─ DiscoverPage(发现)
             └─ ProfilePage(我的)

任意页 → PotDetailPage(壶详情)
任意页 → CheckInPage(打卡)
任意页 → AddPotPage(添加/编辑壶)
任意页 → SettingsPage(设置)
发现页 → KnowledgePage(知识详情)
发现页 → ShapeWikiPage(器型百科)
发现页 → ClayWikiPage(泥料百科)
我的页 → MembershipPage(会员)
```

---

## 七、商业化模型

### 7.1 免费功能
- 最多 3 把壶
- 每把壶最多 30 张时间轴照片
- 基础知识库

### 7.2 会员权益(¥38/年)
- 无限壶
- 无限照片
- 包浆延时短视频导出
- 高级时间轴模板
- 数据云备份(后期)
- 专属深色主题

### 7.3 增值
- 数字壶藏证书:¥99/把
- 大师课程:单课 ¥9.9-99

---

## 八、测试策略

### 8.1 单元测试(覆盖)
- 数据模型序列化
- Repository(增删改查)
- Service 业务逻辑
- 工具函数(日期/统计)

### 8.2 UI 测试(覆盖)
- 启动流程
- 首页打卡链路
- 壶柜增删
- 详情页时间轴
- 添加壶完整流程
- 设置项切换

### 8.3 测试案例清单
见 `docs/03-test-cases.md`

---

## 九、里程碑

| 阶段 | 内容 | 状态 |
|---|---|---|
| M1 | 项目骨架 + 设计系统 + 数据层 | 本次完成 |
| M2 | 8 个核心页面 + 元服务卡片 | 本次完成 |
| M3 | 测试用例 + 文档 | 本次完成 |
| M4 | DevEco 真机调试 | 用户后续 |
| M5 | 上架华为应用市场 | 用户后续 |

---

## 十、备注

- 因 AI 端侧模型与相机权限需在真机调试,本次输出**编码完整、可在 DevEco Studio 直接打开继续开发的完整工程**;
- 所有图片资源使用 SVG/纯色 + 占位封面,避免依赖外部素材;
- 数据持久化采用 Preferences + 沙箱文件,无需服务端;
- 元服务卡片提供静态卡片定义和 EntryFormAbility,真机即可看到效果。
