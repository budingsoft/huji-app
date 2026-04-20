import { router } from '@kit.ArkUI';
import { HuJiColor, HuJiSize, HuJiFont } from '../common/Theme';
import { HuJiNavBar } from '../components/HuJiNavBar';
import { HuJiConst } from '../common/Constants';

@Entry
@Component
struct AgreementPage {
  @State title: string = '用户协议';
  @State content: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string> | undefined;
    const type = params?.type ?? 'terms';
    if (type === 'privacy') {
      this.title = '隐私政策';
      this.content = AgreementPage.privacyText();
    } else {
      this.title = '用户协议';
      this.content = AgreementPage.termsText();
    }
  }

  build() {
    Column() {
      Row().height(44);
      HuJiNavBar({ title: this.title });

      Scroll() {
        Column() {
          Text(this.content)
            .fontSize(HuJiSize.FONT_BODY_M)
            .fontColor(HuJiColor.TEXT_SECONDARY)
            .lineHeight(24)
            .width('100%');

          // 底部留白
          Row().height(80);
        }
        .width('92%')
        .alignSelf(ItemAlign.Center)
        .padding({ top: HuJiSize.SPACE_L });
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring);
    }
    .width('100%')
    .height('100%')
    .backgroundColor(HuJiColor.BG_PRIMARY);
  }

  private static termsText(): string {
    return `壶记用户服务协议

更新日期：2026 年 4 月 10 日
生效日期：2026 年 4 月 10 日

欢迎使用「壶记」（以下简称"本应用"）。请在使用前仔细阅读本协议。

一、服务说明

本应用是一款紫砂壶养护记录工具，为用户提供以下功能：
· 紫砂壶信息管理与收藏记录
· 每日养护打卡与时间轴记录
· 包浆变化照片存档
· 养壶知识百科与工艺师资料
· 数据本地备份与云端备份

二、账号与数据

1. 本应用支持本地使用，无需注册即可使用基础功能。
2. 云备份功能需要登录华为账号，登录即视为同意华为账号相关服务条款。
3. 用户对其账号下的所有操作和数据负责。

三、用户行为规范

用户在使用本应用时，应遵守以下规范：
1. 不得利用本应用从事违法违规活动。
2. 不得对本应用进行反编译、反汇编或其他逆向工程操作。
3. 不得利用本应用传播违法、有害信息。

四、知识产权

1. 本应用的所有内容（包括但不限于界面设计、图标、文案、代码）均受知识产权法保护。
2. 用户上传的照片和文字内容，知识产权归用户所有。
3. 本应用仅在提供服务所必需的范围内使用用户内容。

五、免责声明

1. 本应用提供的养壶知识仅供参考，不构成专业鉴定建议。
2. 因不可抗力、系统维护等原因导致的服务中断，本应用不承担责任。
3. 用户因未及时备份导致的数据丢失，本应用不承担责任。

六、会员服务

1. 本应用提供免费版和会员版。当前为免费推广期，所有功能均免费开放。
2. 推广期结束后，部分高级功能将需要开通会员使用。
3. 会员服务的具体内容和价格以应用内展示为准。

七、协议变更

我们可能会适时修改本协议。修改后的协议将在本应用内公布，继续使用即视为同意修改后的协议。

八、联系方式

如有任何问题或建议，请通过以下方式联系我们：
· 应用内反馈
· 邮箱：support@huji-app.com

九、适用法律

本协议适用中华人民共和国法律。因本协议引起的争议，由本应用运营方所在地人民法院管辖。`;
  }

  private static privacyText(): string {
    return `壶记隐私政策

更新日期：2026 年 4 月 10 日
生效日期：2026 年 4 月 10 日

「壶记」（以下简称"我们"）非常重视您的隐私。本政策说明我们如何收集、使用和保护您的个人信息。

一、信息收集

我们收集的信息包括：

1. 您主动提供的信息
   · 紫砂壶名称、作者、泥料等藏品信息
   · 养护打卡的照片和文字记录
   · 昵称等个人资料

2. 自动收集的信息
   · 设备型号、操作系统版本（用于兼容性优化）
   · 应用崩溃日志（用于改善稳定性）

3. 第三方服务
   · 使用云备份时，通过华为账号服务获取您的账号标识
   · 我们不会获取您的华为账号密码

二、信息使用

我们仅在以下场景使用您的信息：
· 提供和改善应用功能
· 云端备份与数据同步
· 应用性能优化和问题排查
· 遵守法律法规要求

三、信息存储

1. 本地存储：您的壶藏数据和照片默认存储在设备本地，不会自动上传。
2. 云端存储：仅当您主动使用云备份功能时，数据才会上传至华为云服务器。
3. 存储地点：云端数据存储于中国大陆的华为云数据中心。
4. 存储期限：账号存续期间持续保存，账号注销后 30 天内删除。

四、信息共享

我们不会向第三方出售、出租或分享您的个人信息，以下情况除外：
· 获得您的明确同意
· 法律法规要求
· 保护我们或公众的合法权益

五、信息安全

我们采取以下措施保护您的信息：
· 数据传输全程 HTTPS 加密
· 云端数据使用华为云安全存储
· 访问控制：仅您本人可访问自己的备份数据

六、您的权利

您有权：
· 访问和导出您的所有数据（通过本地 ZIP 备份功能）
· 修改或删除您的任何数据
· 关闭云备份功能
· 注销账号并删除所有云端数据
· 关闭每日打卡提醒

七、未成年人保护

本应用不针对 14 周岁以下的未成年人。如您是未成年人的监护人，发现被监护人使用本应用，请联系我们处理。

八、权限说明

本应用申请的系统权限及用途：
· 相机权限：用于拍摄打卡照片（仅在您主动拍照时使用）
· 相册读写权限：用于选择和保存照片
· 网络权限：用于云备份功能
· 通知权限：用于每日打卡提醒

九、政策更新

我们可能会更新本政策。重大变更将在应用内通知您。

十、联系我们

如有隐私相关问题，请联系：
· 邮箱：privacy@huji-app.com
· 我们将在 15 个工作日内回复您的请求。`;
  }
}
