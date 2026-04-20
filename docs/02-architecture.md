# 壶记 · 架构与目录说明

## 一、分层架构

```
┌────────────────────────────────────────────┐
│  Presentation Layer (Pages + Components)    │
│  · 15 Pages, 7 共享组件                      │
├────────────────────────────────────────────┤
│  Service Layer                              │
│  · UserService                              │
│  · PotRepository                            │
│  · RecordRepository                         │
│  · KnowledgeData(静态)                     │
├────────────────────────────────────────────┤
│  Storage Layer                              │
│  · HuJiStorage(Preferences 封装)           │
├────────────────────────────────────────────┤
│  Model Layer                                │
│  · Pot / PotRecord / UserProfile / Knowledge│
├────────────────────────────────────────────┤
│  HarmonyOS Kits                             │
│  · ArkUI / ArkData / Ability / Form         │
└────────────────────────────────────────────┘
```

## 二、单例与生命周期

| Service | 生命周期 | 说明 |
|---|---|---|
| HuJiStorage | App 全局 | EntryAbility.onCreate 时初始化 |
| PotRepository | App 全局 | 内存 + Preferences |
| RecordRepository | App 全局 | 内存 + Preferences |
| UserService | App 全局 | 内存 + Preferences |

## 三、数据流

```
User Action
   ↓
Page (@State)
   ↓
Service.method()
   ↓
Repository.add/update/remove
   ↓
HuJiStorage.set(key, json)
   ↓
preferences.flush()
```

## 四、状态管理

- 单页状态:`@State`
- 跨组件:`@Prop` / `@Link`
- 全局:Service 单例 + 页面 onPageShow 主动 refresh

## 五、扩展点

### 1. 新增页面
1. 在 `pages/` 创建 `XxxPage.ets`(必须 `@Entry`)
2. 在 `resources/base/profile/main_pages.json` 注册路径
3. 用 `router.pushUrl({ url: 'pages/XxxPage' })` 跳转

### 2. 新增数据模型
1. 在 `model/` 创建类
2. 在 `service/` 创建 `XxxRepository`
3. 在 `EntryAbility.onCreate` 中初始化

### 3. 集成相机/相册
```ts
import { photoAccessHelper } from '@kit.MediaLibraryKit';

const picker = new photoAccessHelper.PhotoViewPicker();
const result = await picker.select({
  MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
  maxSelectNumber: 1
});
const uri = result.photoUris[0];
```

### 4. 集成华为支付
```ts
import { purchase } from '@kit.IAPKit';
await purchase.purchaseProduct(...);
```

## 六、性能优化点

- ForEach 使用稳定 key
- LazyForEach 时间轴长列表(后期)
- 图片懒加载(后期)
- 元服务卡片定时刷新 1 小时
