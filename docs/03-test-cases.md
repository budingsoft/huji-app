# 壶记 · 测试案例覆盖说明

> 测试目录:
> - 单元测试:`entry/src/test/`
> - UI 测试:`entry/src/ohosTest/ets/test/`

## 一、单元测试覆盖

| # | 文件 | 覆盖对象 | 用例数 |
|---|---|---|---|
| U-01 | Pot.test.ets | Pot 模型创建/默认值/序列化/反序列化 | 4 |
| U-02 | Record.test.ets | PotRecord 模型 assign/序列化往返 | 2 |
| U-03 | User.test.ets | UserProfile 默认值/部分赋值 | 2 |
| U-04 | Storage.test.ets | safeJson 工具(合法/非法/null) | 3 |
| U-05 | Knowledge.test.ets | 知识库数据完整性(8 知识/12 器型/10 泥料) | 6 |
| U-06 | Utils.test.ets | UUID/日期/相对时间/同日判断/千分位 | 12 |

**单元测试合计:29 个用例**

## 二、UI / 端到端测试覆盖

| # | 用例 ID | 流程 |
|---|---|---|
| E-01 | TC01_enter_home_page | App 启动 → 进入主页 |
| E-02 | TC02_switch_to_cabinet_tab | 主页 → 壶柜 |
| E-03 | TC03_enter_add_pot | 壶柜 → 新增壶 |
| E-04 | TC04_switch_to_discover | 返回 → 发现 |
| E-05 | TC05_enter_shape_wiki | 发现 → 器型百科 |
| E-06 | TC06_switch_to_profile | 返回 → 我的 |
| E-07 | TC07_enter_membership | 我的 → 会员中心 |
| E-08 | TC08_enter_settings | 我的 → 设置 |
| E-09 | TC09_enter_about | 我的 → 关于 |
| E-10 | TC10_back_to_home | 返回主页 |

**UI 测试合计:10 个用例**

## 三、功能矩阵覆盖

| 功能模块 | 单元测试 | UI 测试 | 覆盖率 |
|---|---|---|---|
| 数据模型(Pot/Record/User) | ✅ | — | 100% |
| 工具函数(Utils) | ✅ | — | 100% |
| 知识库数据 | ✅ | — | 100% |
| 启动 / 闪屏 | — | ✅ | ✅ |
| 主页(Home) | — | ✅ | ✅ |
| 壶柜(Cabinet) | — | ✅ | ✅ |
| 添加壶(AddPot) | — | ✅ | ✅ |
| 发现(Discover) | — | ✅ | ✅ |
| 器型百科 | — | ✅ | ✅ |
| 我的(Profile) | — | ✅ | ✅ |
| 会员中心 | — | ✅ | ✅ |
| 设置 | — | ✅ | ✅ |
| 关于页 | — | ✅ | ✅ |

## 四、运行方式

### DevEco Studio 中
1. 单元测试:右键 `entry/src/test/List.test.ets` → Run
2. UI 测试:右键 `entry/src/ohosTest/ets/test/List.test.ets` → Run on Device
3. 命令行:`hvigorw test`

### 真机扩展(后续)
- 拍照打卡(需 CAMERA 权限,真机)
- 元服务卡片添加(长按桌面 → 添加卡片 → 壶记)
- 多设备协同(需双设备 + 同账号)
