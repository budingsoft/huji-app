# 壶记 真机 UI 导航地图

> 设备分辨率: 1316x2832 | 设备: 3EV0224B14013210
> 生成日期: 2026-04-12
> hdc 路径: `"/mnt/f/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"`

## 快速命令参考

```bash
# 设置 HDC 别名（每个终端会话执行一次）
HDC="/mnt/f/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"

# 截图（必须用 .jpeg）
"$HDC" shell snapshot_display -f /data/local/tmp/s.jpeg
"$HDC" file recv /data/local/tmp/s.jpeg "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\screenshots\\xxx.jpeg"

# 控件树（不带 -p 参数）
"$HDC" shell uitest dumpLayout

# 点击 / 滑动 / 返回
"$HDC" shell uitest uiInput click <x> <y>
"$HDC" shell uitest uiInput swipe <x1> <y1> <x2> <y2> <speed>
"$HDC" shell uitest uiInput keyEvent Back

# 启动 / 停止应用
"$HDC" shell aa start -a EntryAbility -b com.budinginfo.huji
"$HDC" shell aa force-stop com.budinginfo.huji

# 安装 HAP（Windows 路径）
"$HDC" install "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\entry\\build\\default\\outputs\\default\\entry-default-signed.hap"

# 编译
cmd.exe /c "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\build_run.bat"

# 日志
"$HDC" shell hilog -r     # 清空
"$HDC" shell hilog -x 2>&1 | grep "budinginfo.huji"

# file recv 必须用 Windows 路径 F:\\...，不能用 Linux /mnt/f/... 路径
```

## 完整构建-部署-测试闭环

```bash
HDC="/mnt/f/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"

# 1. 停止旧应用
"$HDC" shell aa force-stop com.budinginfo.huji

# 2. 编译
cmd.exe /c "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\build_run.bat" 2>&1 | grep -E "ERROR|FAIL|SUCCESS"

# 3. 安装
"$HDC" install "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\entry\\build\\default\\outputs\\default\\entry-default-signed.hap"

# 4. 启动
"$HDC" shell aa start -a EntryAbility -b com.budinginfo.huji

# 5. 截图验证（等 splash 过后）
"$HDC" shell snapshot_display -f /data/local/tmp/s.jpeg
"$HDC" file recv /data/local/tmp/s.jpeg "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\screenshots\\verify.jpeg"
```

---

## 底部 Tab 导航（全局可用）

| Tab    | 坐标         | 说明         |
|--------|-------------|-------------|
| 首页   | (164, 2737) | 今日推荐壶 + 打卡统计 |
| 壶柜   | (493, 2723) | 我的藏壶列表  |
| 发现   | (822, 2723) | 知识百科 + AI 功能 |
| 我的   | (1151, 2737)| 个人中心 + 设置入口 |

---

## 页面导航路径

### 1. 首页 (HomePage)
- **路径**: 启动应用 → Splash → 自动进入
- **页面标题**: "午后一盏,清心"
- **功能按钮**:
  - `⌗` 打卡日历 → (1033, 317)
  - `⚙` 设置入口 → (1169, 317)
  - "为它拍一张今日的样子" 打卡按钮 → 壶卡片区域
  - "图库" → (658, 2423) — 需向下滑动才能看到

### 2. 壶柜 (CabinetPage)
- **路径**: 点击 Tab "壶柜" (493, 2723)
- **页面标题**: "壶柜"
- **工具栏按钮**:
  - `🔍` 搜索 → (783, 270)
  - `☰` 列表视图 → (933, 269)
  - `◈` 网格视图 → (1071, 269)
  - `+` 添加壶 → (1193, 269) → 进入 AddPotPage
- **排序按钮**:
  - "最近养护" → (196, 402)
  - "添加时间" → (470, 402)
  - "按名称" → (723, 402)
- **筛选按钮**:
  - "分组 ▾" → (173, 532)
  - "筛选" → (389, 532)
- **壶卡片（点击进入壶详情）**:
  - 壶1 "西施 · 拙朴" → (350, 1077)
  - 壶2 "石瓢 · 听雨" → (966, 1077)
  - 壶3 "仿古 · 清欢" → (350, 2026)

### 3. 发现 (DiscoverPage)
- **路径**: 点击 Tab "发现" (822, 2723)
- **页面标题**: "发现"
- **功能入口**:
  - "工艺师职称查询" → (658, 1118) → CraftsmanWikiPage
  - "AI 智能识壶" → (658, 1448) → AIPotPage
  - "壶藏识别" → (658, 1797) → PotIdentifyPage
  - "器型族谱" → (255, 2206) → ShapeGraphPage
  - "泥料图鉴" → (659, 2206) → ClayGraphPage
  - "师承图谱" → (1062, 2206) → LineagePage

### 4. 我的 (ProfilePage)
- **路径**: 点击 Tab "我的" (1151, 2737)
- **页面标题**: "茶友"（用户昵称区域）
- **菜单行**:
  - "会员中心" → (658, 1115) → MembershipPage
  - "高级统计" → (658, 1377) → StatsPage
  - "设置" → (658, 1639) → SettingsPage
  - "关于壶记" → (658, 1901) → AboutPage

---

## 二级页面

### 5. 会员中心 (MembershipPage)
- **路径**: 我的 → 会员中心 (658, 1115)
- **返回**: keyEvent Back
- **功能按钮**:
  - "立即试用" → (1071, 1201)

### 6. 高级统计 (StatsPage)
- **路径**: 我的 → 高级统计 (658, 1377)
- **返回**: keyEvent Back
- **功能**: 图表展示，无操作按钮

### 7. 设置 (SettingsPage)
- **路径**: 我的 → 设置 (658, 1639)
- **返回**: keyEvent Back 或点击 `‹` (84, 252)
- **功能行**:
  - 每日打卡提醒开关 (Toggle) → (1139, 600)
  - "提醒时间" → (658, 811) — 点击 +1 小时循环
  - "我的统计" → (658, 1130)
  - "备份数据" → (658, 1317) — 导出 ZIP
  - "恢复数据" → (658, 1504) — 从 ZIP 导入
  - "华为云空间自动备份" → (658, 1691) → CloudBackupPage
  - "重建藏品识别指纹" → (658, 1907)
  - "清空所有数据" → (658, 2119) — 需输入"删除" + 身份认证
  - "版本 v1.0.0" → (658, 2434)
  - "用户协议" → (658, 2621) → AgreementPage
  - "隐私政策" → (658, 2773) → AgreementPage

### 8. 关于壶记 (AboutPage)
- **路径**: 我的 → 关于壶记 (658, 1901)
- **返回**: keyEvent Back

### 9. 工艺师查询 (CraftsmanWikiPage)
- **路径**: 发现 → 工艺师职称查询 (658, 1118)
- **返回**: keyEvent Back
- **筛选标签**:
  - "全部" → (161, 675)
  - "国大师" → (396, 675)
  - "陶艺大师" → (673, 675)
  - "省大师" → (947, 675)
  - "省名人" → (1200, 675)
- 列表可滚动，点击条目进入 CraftsmanDetailPage

### 10. AI 识壶 (AIPotPage)
- **路径**: 发现 → AI 智能识壶 (658, 1448)
- **返回**: keyEvent Back
- **功能**: 预留功能页面

### 11. 壶藏识别 (PotIdentifyPage)
- **路径**: 发现 → 壶藏识别 (658, 1797)
- **返回**: keyEvent Back

### 12. 器型族谱 (ShapeGraphPage)
- **路径**: 发现 → 器型族谱 (255, 2206)
- **返回**: keyEvent Back

### 13. 泥料图鉴 (ClayGraphPage)
- **路径**: 发现 → 泥料图鉴 (659, 2206)
- **返回**: keyEvent Back

### 14. 师承图谱 (LineagePage)
- **路径**: 发现 → 师承图谱 (1062, 2206)
- **返回**: keyEvent Back
- **按钮**: "↺" 重置 → (1139, 2808)

### 15. 新藏一壶 (AddPotPage)
- **路径**: 壶柜 → `+` (1193, 269)
- **返回**: keyEvent Back

### 16. 壶详情 (PotDetailPage)
- **路径**: 壶柜 → 点击任一壶卡片
- **返回**: `‹` (76, 284) 或 keyEvent Back
- **功能按钮**:
  - `⋯` 更多菜单 → (1210, 284)
  - "为它拍一张今日的样子" 打卡 → (763, 2636)

### 17. 华为云空间备份 (CloudBackupPage)
- **路径**: 设置 → 华为云空间自动备份 (658, 1691)
- **返回**: keyEvent Back
- **按钮**: "前往系统设置开启自动备份" → (658, 2370)

### 18. 用户协议 (AgreementPage - terms)
- **路径**: 设置 → 用户协议 (658, 2621)
- **返回**: keyEvent Back

### 19. 隐私政策 (AgreementPage - privacy)
- **路径**: 设置 → 隐私政策 (658, 2773)
- **返回**: keyEvent Back

---

## 常用导航操作序列

```bash
HDC="/mnt/f/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"

# 从任意位置回到首页
"$HDC" shell aa force-stop com.budinginfo.huji
"$HDC" shell aa start -a EntryAbility -b com.budinginfo.huji
# 等 splash 2-3 秒

# 首页 → 设置页
"$HDC" shell uitest uiInput click 1151 2737    # 我的
"$HDC" shell uitest uiInput click 658 1639      # 设置

# 首页 → 壶详情（第一把壶）
"$HDC" shell uitest uiInput click 493 2723      # 壶柜
"$HDC" shell uitest uiInput click 350 1077      # 第一把壶

# 首页 → 工艺师查询
"$HDC" shell uitest uiInput click 822 2723      # 发现
"$HDC" shell uitest uiInput click 658 1118      # 工艺师查询

# 首页 → 添加壶
"$HDC" shell uitest uiInput click 493 2723      # 壶柜
"$HDC" shell uitest uiInput click 1193 269      # +

# 返回上一页
"$HDC" shell uitest uiInput keyEvent Back
```

## 辅助脚本

### scripts/snapshot.sh — 一键截图 + 控件树 + 交互元素提取

```bash
#!/bin/bash
HDC="/mnt/f/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"
PAGE=${1:-page}
DIR="/mnt/f/ClaudeCode/HarmoneyChahu/HuJi/screenshots"

"$HDC" shell snapshot_display -f /data/local/tmp/s.jpeg > /dev/null 2>&1
"$HDC" file recv /data/local/tmp/s.jpeg "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\screenshots\\${PAGE}.jpeg" > /dev/null 2>&1

LAYOUT=$("$HDC" shell uitest dumpLayout 2>&1 | grep -oP 'layout_\d+\.json')
if [ -n "$LAYOUT" ]; then
    "$HDC" file recv "/data/local/tmp/$LAYOUT" "F:\\ClaudeCode\\HarmoneyChahu\\HuJi\\screenshots\\${PAGE}_layout.json" > /dev/null 2>&1
    python3 /mnt/f/ClaudeCode/HarmoneyChahu/HuJi/scripts/observe.py "$DIR/${PAGE}_layout.json"
else
    echo "控件树获取失败"
fi
```

### scripts/observe.py — 控件树解析器

```python
#!/usr/bin/env python3
"""从控件树中提取页面标题和所有可交互元素"""
import json, re, sys

def parse_bounds(bounds_str):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', bounds_str)
    if m:
        x1, y1, x2, y2 = map(int, m.groups())
        return (x1+x2)//2, (y1+y2)//2
    return None, None

def extract(node, results=None, depth=0):
    if results is None:
        results = []
    attrs = node.get('attributes', {})
    text = attrs.get('text', '')
    comp_type = attrs.get('type', '')
    bounds = attrs.get('bounds', '')
    clickable = attrs.get('clickable', '') == 'true'
    scrollable = attrs.get('scrollable', '') == 'true'
    enabled = attrs.get('enabled', 'true') == 'true'
    if (clickable or scrollable) and bounds and text:
        cx, cy = parse_bounds(bounds)
        if cx:
            results.append({
                'text': text, 'type': comp_type,
                'x': cx, 'y': cy, 'bounds': bounds,
                'clickable': clickable, 'scrollable': scrollable,
                'enabled': enabled
            })
    for child in node.get('children', []):
        extract(child, results, depth+1)
    return results

def find_title(node):
    attrs = node.get('attributes', {})
    text = attrs.get('text', '')
    bounds = attrs.get('bounds', '')
    if text and bounds:
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', bounds)
        if m:
            y1 = int(m.group(2))
            w = int(m.group(3)) - int(m.group(1))
            if y1 < 400 and w > 100 and len(text) < 20:
                return text
    for child in node.get('children', []):
        t = find_title(child)
        if t: return t
    return None

if __name__ == '__main__':
    layout_file = sys.argv[1] if len(sys.argv) > 1 else 'current_layout.json'
    with open(layout_file) as f:
        tree = json.load(f)
    title = find_title(tree)
    elements = extract(tree)
    print(f"页面: {title or '未知'}")
    print(f"可交互元素({len(elements)}):")
    for el in elements:
        actions = []
        if el['clickable']: actions.append('click')
        if el['scrollable']: actions.append('scroll')
        dis = ' [DISABLED]' if not el['enabled'] else ''
        print(f"  [{','.join(actions)}] \"{el['text']}\" → ({el['x']},{el['y']}){dis}")
```

---

## 注意事项

1. **截图格式**: 必须用 `.jpeg`，不支持 `.png`
2. **dumpLayout**: 不能带 `-p` 参数，直接 `uitest dumpLayout`
3. **file recv/install**: 必须用 Windows 路径 `F:\\...`，不能用 WSL 路径
4. **坐标可能变化**: 如果 UI 布局修改，坐标需要重新校准（用 dumpLayout 获取最新 bounds）
5. **Splash 等待**: 启动应用后需要等 2-3 秒 splash 动画结束才能操作
6. **返回键**: 大部分页面支持 `keyEvent Back`，但连续多次 Back 可能退出应用
