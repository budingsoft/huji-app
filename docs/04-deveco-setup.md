# 壶记 · DevEco Studio 接入与运行指南

## 一、前置条件

1. **DevEco Studio 5.0 或以上**(下载:https://developer.huawei.com/consumer/cn/deveco-studio/)
2. **HarmonyOS SDK API 12** 或更高
3. 注册华为开发者账号(用于真机调试与签名)

## 二、打开项目

1. 启动 DevEco Studio
2. File → Open → 选择 `HuJi/` 目录
3. 等待自动 sync(hvigor 会自动安装依赖)

## 三、第一次构建

如果遇到 sync 报错,可以:
1. File → Sync Project with Gradle Files
2. Build → Clean Project → Rebuild Project

## 四、补图标资源

由于本项目未携带二进制图片,首次运行前需要补三张图:
- `entry/src/main/resources/base/media/app_icon.png`(应用图标 1024x1024)
- `entry/src/main/resources/base/media/start_icon.png`(启动图标)
- `AppScope/resources/base/media/app_icon.png`(应用级图标)

> 临时方案:DevEco 默认会提供占位图标,可保持为空目录直接构建。

## 五、签名配置

1. File → Project Structure → Project → Signing Configs
2. 选择 "Automatically generate signature"(开发模式)
3. 登录华为账号 → Sign In

## 六、运行

### 模拟器
- Tools → Device Manager → 创建 Phone Emulator
- Run 'entry'

### 真机
- 连接华为手机(开发者模式 + USB 调试)
- Run 'entry'

## 七、测试运行

### 单元测试
1. 右键 `entry/src/test/List.test.ets`
2. Run 'List.test'

### UI 测试(需真机或模拟器)
1. 右键 `entry/src/ohosTest/ets/test/List.test.ets`
2. Run 'List.test'

## 八、添加元服务卡片到桌面

1. 长按手机/模拟器桌面空白处
2. 选择"添加卡片"
3. 找到"壶记 · 今日养壶"
4. 选择 2x2 或 2x4 → 添加

## 九、上架华为应用市场

1. 完成签名:Build → Generate Signed Bundle/APP
2. 注册 AppGallery Connect:https://developer.huawei.com/consumer/cn/agconnect/
3. 创建应用 → 上传 .app 包
4. 提交隐私政策、用户协议、应用截图、应用描述
5. 等待审核(通常 1-3 个工作日)

## 十、常见问题

### Q: hvigor sync 失败
A: 检查网络,使用华为镜像源:`~/.npmrc` 添加 `registry=https://repo.huaweicloud.com/repository/npm/`

### Q: API 12 报红
A: SDK Manager 安装 API 12+

### Q: 元服务卡片不显示
A: 确保 `module.json5` 中已注册 `extensionAbilities`,且 `form_config.json` 路径正确

### Q: 数据不持久化
A: 检查 `EntryAbility.onCreate` 中是否调用了 `XxxRepository.getInstance().init(this.context)`
