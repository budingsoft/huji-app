# Claude Code 驱动鸿蒙 NEXT 探索性 UI 测试 —— 实操指南

## 第一步：环境准备

### 1.1 安装 Claude Code

```bash
# 需要 Node.js >= 18
npm install -g @anthropic-ai/claude-code

# 设置 API Key
export ANTHROPIC_API_KEY="sk-ant-xxxx"

# 验证安装
claude --version
```

### 1.2 安装并配置 hdc

hdc（HarmonyOS Device Connector）是鸿蒙的设备调试工具，等价于 Android 的 ADB。

```bash
# hdc 随 DevEco Studio 一起安装，路径通常是：
# macOS: ~/Library/Huawei/Sdk/hmscore/<version>/toolchains/
# Windows: C:\Users\<user>\AppData\Local\Huawei\Sdk\hmscore\<version>\toolchains\
# Linux: ~/Huawei/Sdk/hmscore/<version>/toolchains/

# 添加到 PATH（以 macOS 为例）
export PATH="$PATH:$HOME/Library/Huawei/Sdk/hmscore/5.0.0/toolchains"

# 验证连接
hdc list targets
# 应输出设备序列号，如：FMR0224C13000649
```

### 1.3 验证设备基础能力

在开始之前，手动验证以下命令都能正常执行：

```bash
# ① 截图
hdc shell snapshot_display -f /data/local/tmp/screen.png
hdc file recv /data/local/tmp/screen.png ./test_screen.png

# ② 导出控件树
hdc shell uitest dumpLayout -p /data/local/tmp
# 查看生成的文件名
hdc shell ls -t /data/local/tmp/layout_*.json | head -1
# 拉取到本地
hdc file recv /data/local/tmp/layout_xxx.json ./test_layout.json
# 打开看看内容结构
cat ./test_layout.json | python3 -m json.tool | head -50

# ③ 模拟点击（点击屏幕中央，坐标根据你的设备分辨率调整）
hdc shell uitest uiInput click 540 1200

# ④ 模拟滑动（向上滑动）
hdc shell uitest uiInput swipe 540 1500 540 500 600

# ⑤ 模拟返回键
hdc shell uitest uiInput keyEvent Back

# ⑥ 启动应用
hdc shell aa start -a EntryAbility -b com.example.myapp

# ⑦ 查看日志（检查崩溃）
hdc hilog | grep -E "FATAL|Error|crash" | head -20
```

> **重要**：如果 `uitest dumpLayout` 不可用，检查设备是否开启了开发者模式和 USB 调试。部分设备需要在开发者选项中额外开启「调试布局边界」。

---

## 第二步：创建项目结构

```bash
mkdir harmonyos-explorer && cd harmonyos-explorer

# 创建项目结构
mkdir -p scripts reports screenshots logs
```

### 2.1 核心文件：`CLAUDE.md`

这是 Claude Code 每次启动时自动加载的项目上下文文件，**是整个方案最关键的配置**。

创建 `CLAUDE.md`：

```markdown
# HarmonyOS NEXT 探索性 UI 测试项目

## 你是谁
你是一个鸿蒙应用探索性测试智能体。你的任务是自动探索应用的 UI，发现潜在的 Bug。

## 设备信息
- 设备序列号: 通过 `hdc list targets` 获取
- 被测应用包名: com.example.myapp (根据实际修改)
- 主 Ability: EntryAbility (根据实际修改)
- 屏幕分辨率: 1080x2340 (根据实际修改)

## 核心命令速查

### 截图（拉到本地供你分析）
hdc shell snapshot_display -f /data/local/tmp/s.png && hdc file recv /data/local/tmp/s.png ./screenshots/current.png

### 获取控件树
hdc shell uitest dumpLayout -p /data/local/tmp && LATEST=$(hdc shell ls -t /data/local/tmp/layout_*.json | head -1 | tr -d '\r\n') && hdc file recv "$LATEST" ./current_layout.json

### 操作命令
- 点击: hdc shell uitest uiInput click <x> <y>
- 双击: hdc shell uitest uiInput doubleClick <x> <y>
- 长按: hdc shell uitest uiInput longClick <x> <y>
- 滑动: hdc shell uitest uiInput swipe <startX> <startY> <endX> <endY> <speed>
  - 上滑: swipe 540 1800 540 600 600
  - 下滑: swipe 540 600 540 1800 600
  - 左滑: swipe 900 1200 200 1200 600
  - 右滑: swipe 200 1200 900 1200 600
- 输入文字: hdc shell uitest uiInput inputText <x> <y> "<text>"
- 按键: hdc shell uitest uiInput keyEvent <keyName>
  - 返回: keyEvent Back
  - 主页: keyEvent Home
  - 最近任务: keyEvent RecentApps
- 启动应用: hdc shell aa start -a EntryAbility -b com.example.myapp
- 停止应用: hdc shell aa force-stop com.example.myapp

### 日志检查
hdc hilog -T "begin" | grep -iE "fatal|error|exception|crash|anr" | tail -20

## 探索策略

### 每一步操作的标准流程
1. **获取控件树** → 解析 JSON，提取所有可交互元素（clickable=true, scrollable=true）
2. **截图** → 视觉分析当前页面，识别页面类型和功能
3. **决策** → 基于探索记忆，选择一个未执行过的操作
4. **执行** → 调用对应的 uiInput 命令
5. **验证** → 再次截图+控件树，对比操作前后变化
6. **检测** → 检查是否存在异常（见下方检测清单）
7. **记录** → 更新探索记忆和 Bug 报告

### 页面识别与记忆
- 用控件树的关键元素（页面标题、核心控件 id/text）作为页面指纹
- 维护一个 `explored_pages.json` 文件记录已访问页面和已执行操作
- 避免在同一个页面重复执行相同操作
- 如果连续 3 次回到同一个页面，尝试不同的探索路径

### 探索优先级
1. 优先探索还没点过的按钮/入口
2. 其次尝试列表滚动查看更多内容
3. 然后尝试文本输入框（输入测试数据）
4. 最后尝试手势操作（左右滑动等）

## Bug 检测清单

### L1: 崩溃检测（每步必查）
- 执行操作后，检查 hilog 是否有 FATAL/crash 关键字
- 检查前台应用是否变化（应用闪退回桌面）
- 控件树获取失败可能意味着应用卡死

### L2: UI 显示异常（截图分析）
- 文字被截断或溢出容器
- 元素重叠遮挡
- 图片未加载（显示占位图或空白）
- 布局错乱（元素位置明显不对）
- 深色/浅色模式适配问题
- 文字过小无法阅读

### L3: 交互异常（操作前后对比）
- 点击可点击元素后页面无变化
- 返回键不起作用或跳转到错误页面
- 输入文字后未正确显示
- 加载状态一直不消失（疑似卡住）

### L4: 控件树异常（结构化检查）
- bounds 为 [0,0][0,0] 的可见元素
- text 和 description 都为空的按钮
- clickable=true 但 enabled=false 且无视觉禁用提示
- 同一区域多个可点击元素重叠

## 输出格式

### Bug 报告写入 reports/bugs.md
每个 Bug 包含：
- Bug ID（递增编号）
- 严重级别（P0-崩溃 / P1-功能 / P2-显示 / P3-体验）
- 复现路径（从启动到触发的完整操作序列）
- 截图文件名
- 控件树片段（如有相关）
- 异常日志（如有）

### 探索进度写入 explored_pages.json
```

### 2.2 权限配置：`.claude/settings.json`

```bash
mkdir -p .claude
```

创建 `.claude/settings.json`：

```json
{
  "permissions": {
    "allow": [
      "Bash(hdc:*)",
      "Bash(cat:*)",
      "Bash(python3:*)",
      "Bash(mkdir:*)",
      "Bash(ls:*)",
      "Bash(cp:*)",
      "Bash(grep:*)",
      "Read(*)",
      "Write(reports/*)",
      "Write(explored_pages.json)",
      "Write(screenshots/*)"
    ]
  }
}
```

> 这些权限设置让 Claude Code 自动执行 hdc 命令和文件操作时不用每次手动确认。

### 2.3 辅助脚本：`scripts/observe.sh`

这个脚本一次性完成「截图 + 控件树」的获取，减少 Claude Code 每轮的命令数：

```bash
#!/bin/bash
# scripts/observe.sh - 一次性获取当前 UI 状态
# 用法: ./scripts/observe.sh [screenshot_name]

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
SHOT_NAME=${1:-"screen_$TIMESTAMP"}

echo "=== 截图 ==="
hdc shell snapshot_display -f /data/local/tmp/s.png
hdc file recv /data/local/tmp/s.png "./screenshots/${SHOT_NAME}.png"
echo "截图已保存: screenshots/${SHOT_NAME}.png"

echo ""
echo "=== 控件树 ==="
hdc shell uitest dumpLayout -p /data/local/tmp
LATEST=$(hdc shell ls -t /data/local/tmp/layout_*.json 2>/dev/null | head -1 | tr -d '\r\n')
if [ -n "$LATEST" ]; then
    hdc file recv "$LATEST" "./current_layout.json"
    echo "控件树已保存: current_layout.json"
    echo ""
    echo "=== 可交互元素摘要 ==="
    python3 -c "
import json
with open('current_layout.json') as f:
    tree = json.load(f)

def extract(node, depth=0):
    attrs = node.get('attributes', {})
    clickable = attrs.get('clickable', 'false') == 'true'
    scrollable = attrs.get('scrollable', 'false') == 'true'
    text = attrs.get('text', '')
    desc = attrs.get('description', '')
    comp_type = attrs.get('type', '')
    bounds = attrs.get('bounds', '')
    enabled = attrs.get('enabled', 'true') == 'true'

    if clickable or scrollable:
        label = text or desc or comp_type
        action = []
        if clickable: action.append('click')
        if scrollable: action.append('scroll')
        status = '' if enabled else ' [DISABLED]'
        print(f\"  {'  '*depth}[{','.join(action)}] {label} {bounds}{status}\")

    for child in node.get('children', []):
        extract(child, depth+1)

extract(tree)
"
else
    echo "⚠️ 未获取到控件树文件"
fi

echo ""
echo "=== 错误日志检查 ==="
hdc hilog -t 3 2>/dev/null | grep -iE "fatal|error|exception|crash|anr" | tail -5 || echo "无异常日志"
```

```bash
chmod +x scripts/observe.sh
```

### 2.4 辅助脚本：`scripts/parse_bounds.py`

从 bounds 字符串中计算点击中心坐标：

```python
#!/usr/bin/env python3
"""从控件树中提取可交互元素及其中心坐标"""
import json, sys, re

def parse_bounds(bounds_str):
    """将 '[100,200][300,400]' 解析为中心坐标 (200, 300)"""
    match = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', bounds_str)
    if match:
        x1, y1, x2, y2 = map(int, match.groups())
        return ((x1 + x2) // 2, (y1 + y2) // 2)
    return None

def extract_interactive(node, results=None, depth=0):
    if results is None:
        results = []
    
    attrs = node.get('attributes', {})
    clickable = attrs.get('clickable', 'false') == 'true'
    scrollable = attrs.get('scrollable', 'false') == 'true'
    enabled = attrs.get('enabled', 'true') == 'true'
    bounds = attrs.get('bounds', '')
    text = attrs.get('text', '')
    desc = attrs.get('description', '')
    comp_type = attrs.get('type', '')
    comp_id = attrs.get('id', '')
    
    if (clickable or scrollable) and bounds:
        center = parse_bounds(bounds)
        if center:
            results.append({
                'type': comp_type,
                'text': text,
                'description': desc,
                'id': comp_id,
                'bounds': bounds,
                'center': center,
                'clickable': clickable,
                'scrollable': scrollable,
                'enabled': enabled,
                'depth': depth
            })
    
    for child in node.get('children', []):
        extract_interactive(child, results, depth + 1)
    
    return results

if __name__ == '__main__':
    layout_file = sys.argv[1] if len(sys.argv) > 1 else 'current_layout.json'
    with open(layout_file) as f:
        tree = json.load(f)
    
    elements = extract_interactive(tree)
    
    print(f"共发现 {len(elements)} 个可交互元素:\n")
    for i, el in enumerate(elements):
        label = el['text'] or el['description'] or el['type']
        actions = []
        if el['clickable']: actions.append('click')
        if el['scrollable']: actions.append('scroll')
        status = ' ⚠️DISABLED' if not el['enabled'] else ''
        cx, cy = el['center']
        print(f"  [{i}] {label} ({','.join(actions)}) → tap({cx}, {cy}){status}")
    
    # 输出为 JSON 供 Claude 使用
    with open('interactive_elements.json', 'w') as f:
        json.dump(elements, f, ensure_ascii=False, indent=2)
    print(f"\n详细数据已写入 interactive_elements.json")
```

---

## 第三步：手动引导模式（先跑通流程）

在写自动化之前，先在 Claude Code 交互模式下手动完成一次完整的探索循环。

```bash
cd harmonyos-explorer
claude
```

进入 Claude Code 后，输入以下 prompt 启动探索：

```
请帮我对鸿蒙应用进行探索性 UI 测试。

被测应用包名: com.example.myapp
主 Ability: EntryAbility

请按照 CLAUDE.md 中的策略执行：
1. 先启动应用
2. 执行 observe.sh 获取当前 UI 状态
3. 分析截图和控件树，告诉我你看到了什么
4. 选择一个操作执行
5. 再次 observe，检查结果
6. 重复以上过程，探索 5 个页面

每步操作后都告诉我你的发现和思考过程。
```

**预期 Claude Code 的行为**：

```
Claude: 好的，我来启动探索性测试。

> 执行: hdc shell aa start -a EntryAbility -b com.example.myapp
应用已启动。

> 执行: bash scripts/observe.sh step_01_launch
截图已保存，我来分析...

> 读取: screenshots/step_01_launch.png
这是应用的首页，我看到：
- 顶部导航栏，标题"我的应用"
- 中间区域有一个商品列表，显示 4 个商品卡片
- 底部有 Tab 导航：首页、分类、购物车、我的

> 读取: current_layout.json
控件树显示共有 12 个可点击元素...

我决定先点击"分类"Tab，探索分类页面。

> 执行: hdc shell uitest uiInput click 360 2280
...
```

在这个阶段你需要观察：
- Claude 是否正确理解了控件树结构
- 截图分析是否准确
- 操作是否成功执行
- 页面跳转是否被正确检测

根据观察调整 `CLAUDE.md` 中的指导策略。

---

## 第四步：MCP Server 方案（推荐生产方案）

为设备操作创建一个 MCP Server，让 Claude Code 通过结构化工具接口（而非裸 Bash 命令）与设备交互。

### 4.1 创建 MCP Server

```bash
mkdir -p mcp-server && cd mcp-server
npm init -y
npm install @anthropic-ai/sdk @modelcontextprotocol/sdk zod
```

创建 `mcp-server/index.js`：

```javascript
#!/usr/bin/env node
const { McpServer } = require("@modelcontextprotocol/sdk/server/mcp.js");
const { StdioServerTransport } = require("@modelcontextprotocol/sdk/server/stdio.js");
const { z } = require("zod");
const { execSync } = require("child_process");
const fs = require("fs");
const path = require("path");

const server = new McpServer({
  name: "harmonyos-device",
  version: "1.0.0",
});

// 获取设备ID
function getDeviceId() {
  const output = execSync("hdc list targets").toString().trim();
  const devices = output.split("\n").filter(Boolean);
  if (devices.length === 0) throw new Error("No device connected");
  return devices[0].trim();
}

// 执行 hdc 命令
function hdc(...args) {
  const deviceId = getDeviceId();
  const cmd = `hdc -t ${deviceId} ${args.join(" ")}`;
  try {
    return execSync(cmd, { timeout: 30000 }).toString().trim();
  } catch (e) {
    return `ERROR: ${e.message}`;
  }
}

// ============ 工具注册 ============

server.tool(
  "screenshot",
  "截取设备屏幕截图，保存到本地并返回文件路径",
  { name: z.string().optional().describe("截图文件名（不含扩展名）") },
  async ({ name }) => {
    const fileName = name || `screen_${Date.now()}`;
    const remotePath = "/data/local/tmp/s.png";
    const localPath = path.resolve(`./screenshots/${fileName}.png`);
    
    fs.mkdirSync("./screenshots", { recursive: true });
    hdc("shell", "snapshot_display", "-f", remotePath);
    hdc("file", "recv", remotePath, localPath);
    
    return {
      content: [{
        type: "text",
        text: `截图已保存到 ${localPath}\n请使用 Read 工具查看此图片进行视觉分析。`
      }]
    };
  }
);

server.tool(
  "get_ui_tree",
  "获取当前页面的控件树（JSON 格式），包含所有 UI 元素的属性",
  {},
  async () => {
    hdc("shell", "uitest", "dumpLayout", "-p", "/data/local/tmp");
    
    // 获取最新的 layout 文件
    const lsOutput = hdc("shell", "ls", "-t", "/data/local/tmp/layout_*.json");
    const latestFile = lsOutput.split("\n")[0].trim();
    
    if (!latestFile || latestFile.includes("ERROR")) {
      return { content: [{ type: "text", text: "ERROR: 无法获取控件树，请检查设备连接和应用状态" }] };
    }
    
    const localPath = "./current_layout.json";
    hdc("file", "recv", latestFile, localPath);
    
    const tree = JSON.parse(fs.readFileSync(localPath, "utf-8"));
    
    // 提取可交互元素摘要
    const interactive = [];
    function extract(node) {
      const a = node.attributes || {};
      if (a.clickable === "true" || a.scrollable === "true") {
        const bounds = a.bounds || "";
        const match = bounds.match(/\[(\d+),(\d+)\]\[(\d+),(\d+)\]/);
        const center = match
          ? { x: (parseInt(match[1]) + parseInt(match[3])) >> 1, y: (parseInt(match[2]) + parseInt(match[4])) >> 1 }
          : null;
        interactive.push({
          type: a.type, text: a.text, id: a.id,
          bounds, center,
          clickable: a.clickable === "true",
          scrollable: a.scrollable === "true",
          enabled: a.enabled !== "false"
        });
      }
      (node.children || []).forEach(extract);
    }
    extract(tree);
    
    return {
      content: [{
        type: "text",
        text: `控件树已获取，共 ${interactive.length} 个可交互元素:\n\n` +
          interactive.map((el, i) => {
            const label = el.text || el.id || el.type;
            const pos = el.center ? `→ tap(${el.center.x}, ${el.center.y})` : "";
            const status = el.enabled ? "" : " [DISABLED]";
            return `[${i}] ${label} ${pos}${status}`;
          }).join("\n") +
          `\n\n完整控件树已保存到 current_layout.json`
      }]
    };
  }
);

server.tool(
  "tap",
  "点击屏幕指定坐标",
  {
    x: z.number().describe("X 坐标"),
    y: z.number().describe("Y 坐标"),
  },
  async ({ x, y }) => {
    const result = hdc("shell", "uitest", "uiInput", "click", String(x), String(y));
    return { content: [{ type: "text", text: `已点击 (${x}, ${y})\n${result}` }] };
  }
);

server.tool(
  "long_press",
  "长按屏幕指定坐标",
  {
    x: z.number().describe("X 坐标"),
    y: z.number().describe("Y 坐标"),
  },
  async ({ x, y }) => {
    const result = hdc("shell", "uitest", "uiInput", "longClick", String(x), String(y));
    return { content: [{ type: "text", text: `已长按 (${x}, ${y})\n${result}` }] };
  }
);

server.tool(
  "swipe",
  "在屏幕上执行滑动操作",
  {
    direction: z.enum(["up", "down", "left", "right"]).describe("滑动方向"),
    speed: z.number().optional().describe("滑动速度，默认 600"),
  },
  async ({ direction, speed = 600 }) => {
    // 基于 1080x2340 分辨率的默认滑动坐标，根据实际设备调整
    const swipes = {
      up:    { x1: 540, y1: 1800, x2: 540, y2: 600 },
      down:  { x1: 540, y1: 600,  x2: 540, y2: 1800 },
      left:  { x1: 900, y1: 1200, x2: 200, y2: 1200 },
      right: { x1: 200, y1: 1200, x2: 900, y2: 1200 },
    };
    const s = swipes[direction];
    const result = hdc("shell", "uitest", "uiInput", "swipe",
      String(s.x1), String(s.y1), String(s.x2), String(s.y2), String(speed));
    return { content: [{ type: "text", text: `已向${direction}滑动\n${result}` }] };
  }
);

server.tool(
  "input_text",
  "在指定位置输入文字（先点击输入框，再输入）",
  {
    x: z.number().describe("输入框 X 坐标"),
    y: z.number().describe("输入框 Y 坐标"),
    text: z.string().describe("要输入的文字"),
  },
  async ({ x, y, text }) => {
    hdc("shell", "uitest", "uiInput", "click", String(x), String(y));
    await new Promise(r => setTimeout(r, 500)); // 等待键盘弹出
    const result = hdc("shell", "uitest", "uiInput", "inputText", String(x), String(y), `"${text}"`);
    return { content: [{ type: "text", text: `已在 (${x}, ${y}) 输入: ${text}\n${result}` }] };
  }
);

server.tool(
  "press_key",
  "模拟按键操作",
  {
    key: z.enum(["Back", "Home", "RecentApps"]).describe("按键名称"),
  },
  async ({ key }) => {
    const result = hdc("shell", "uitest", "uiInput", "keyEvent", key);
    return { content: [{ type: "text", text: `已按 ${key} 键\n${result}` }] };
  }
);

server.tool(
  "launch_app",
  "启动被测应用",
  {
    bundle: z.string().describe("应用包名，如 com.example.myapp"),
    ability: z.string().optional().describe("Ability 名称，默认 EntryAbility"),
  },
  async ({ bundle, ability = "EntryAbility" }) => {
    hdc("shell", "aa", "force-stop", bundle);
    await new Promise(r => setTimeout(r, 1000));
    const result = hdc("shell", "aa", "start", "-a", ability, "-b", bundle);
    await new Promise(r => setTimeout(r, 2000)); // 等待应用启动
    return { content: [{ type: "text", text: `已启动 ${bundle}/${ability}\n${result}` }] };
  }
);

server.tool(
  "check_logs",
  "检查设备日志中的错误和崩溃信息",
  {
    seconds: z.number().optional().describe("检查最近多少秒的日志，默认 10"),
  },
  async ({ seconds = 10 }) => {
    const result = hdc("hilog", "-t", String(seconds));
    const errors = result.split("\n")
      .filter(line => /fatal|error|exception|crash|anr/i.test(line))
      .slice(-20);
    
    if (errors.length === 0) {
      return { content: [{ type: "text", text: "✅ 最近日志中无异常" }] };
    }
    return {
      content: [{
        type: "text",
        text: `⚠️ 发现 ${errors.length} 条异常日志:\n\n${errors.join("\n")}`
      }]
    };
  }
);

// 启动服务器
async function main() {
  const transport = new StdioServerTransport();
  await server.connect(transport);
}
main();
```

### 4.2 注册 MCP Server

在项目根目录创建 `.mcp.json`：

```json
{
  "mcpServers": {
    "harmonyos-device": {
      "command": "node",
      "args": ["./mcp-server/index.js"],
      "cwd": "."
    }
  }
}
```

验证 MCP Server 注册成功：

```bash
cd harmonyos-explorer
claude
# 进入后输入:
# /mcp
# 应该能看到 harmonyos-device 服务器及其注册的工具列表
```

---

## 第五步：无人值守自动探索

### 5.1 单次探索（Headless 模式）

```bash
claude -p "
你是鸿蒙应用探索性测试智能体。请对应用 com.example.myapp 执行探索性 UI 测试。

执行流程：
1. 使用 launch_app 启动应用
2. 使用 get_ui_tree + screenshot 观察当前状态
3. 分析可交互元素，选择一个执行
4. 操作后再次观察，检查是否有异常
5. 使用 check_logs 检查崩溃
6. 重复以上步骤，尽量覆盖不同页面

目标：探索至少 10 个不同页面，记录所有发现的问题。
最终输出一份 reports/bugs.md 报告。
" --allowedTools "mcp__harmonyos-device__*,Bash(*),Read(*),Write(*)" \
  --max-turns 80
```

### 5.2 定向探索（针对特定功能）

```bash
claude -p "
请测试应用 com.example.myapp 的登录功能：
1. 启动应用，进入登录页面
2. 测试以下场景：
   - 空用户名空密码点击登录
   - 只输入用户名点击登录
   - 输入错误格式的手机号
   - 输入超长文本（50 个字符）
   - 输入特殊字符 <script>alert(1)</script>
   - 快速连续点击登录按钮 5 次
3. 每个场景都截图记录结果
4. 输出测试报告到 reports/login_test.md
" --allowedTools "mcp__harmonyos-device__*,Bash(*),Read(*),Write(*)" \
  --max-turns 50
```

### 5.3 CI/CD 集成脚本

创建 `scripts/run_test.sh`：

```bash
#!/bin/bash
# scripts/run_test.sh - CI/CD 集成入口
# 用法: ./scripts/run_test.sh <app_bundle> [max_turns] [max_budget_usd]

APP_BUNDLE=${1:?"请提供应用包名"}
MAX_TURNS=${2:-80}
MAX_BUDGET=${3:-5.00}
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
REPORT_DIR="reports/run_${TIMESTAMP}"

mkdir -p "$REPORT_DIR"

echo "=============================="
echo "鸿蒙 NEXT 探索性 UI 测试"
echo "应用: $APP_BUNDLE"
echo "最大步数: $MAX_TURNS"
echo "预算上限: \$$MAX_BUDGET"
echo "报告目录: $REPORT_DIR"
echo "=============================="

# 检查设备连接
if ! hdc list targets | grep -q .; then
    echo "❌ 错误: 未检测到已连接的鸿蒙设备"
    exit 1
fi

# 执行测试
claude -p "
你是鸿蒙应用探索性测试智能体。

被测应用: $APP_BUNDLE
报告目录: $REPORT_DIR

任务：
1. 启动应用并执行全面的探索性 UI 测试
2. 尽可能覆盖更多页面和功能
3. 检测并记录所有异常（崩溃、UI 异常、交互问题）
4. 每个 Bug 都要有截图证据
5. 最终生成测试报告 $REPORT_DIR/report.md

报告需包含：
- 测试概要（覆盖页面数、执行步数、发现 Bug 数）
- Bug 列表（含严重级别、复现路径、截图）
- 探索覆盖率分析
- 建议的后续测试重点
" --allowedTools "mcp__harmonyos-device__*,Bash(*),Read(*),Write(*)" \
  --max-turns "$MAX_TURNS" \
  --output-format json > "$REPORT_DIR/raw_output.json" 2>&1

echo ""
echo "✅ 测试完成，报告位于: $REPORT_DIR/"
echo "查看报告: cat $REPORT_DIR/report.md"
```

```bash
chmod +x scripts/run_test.sh

# 运行
./scripts/run_test.sh com.example.myapp 80 5.00
```

---

## 第六步：进阶优化

### 6.1 探索记忆机制

在 `CLAUDE.md` 中补充记忆管理指导：

```markdown
## 探索记忆管理

在探索过程中，你需要维护 `explored_pages.json`，格式如下：

{
  "pages": {
    "page_fingerprint_1": {
      "name": "首页",
      "visited_count": 3,
      "screenshot": "screenshots/step_01.png",
      "interactive_elements": ["商品列表", "搜索框", "分类Tab", "购物车Tab", "我的Tab"],
      "explored_actions": ["click_分类Tab", "click_购物车Tab", "scroll_up"],
      "unexplored_actions": ["click_搜索框", "click_我的Tab", "scroll_down"]
    }
  },
  "action_history": [
    {"step": 1, "page": "首页", "action": "click", "target": "分类Tab", "result": "navigated_to_分类页"},
    {"step": 2, "page": "分类页", "action": "click", "target": "电子产品", "result": "navigated_to_商品列表"}
  ],
  "bugs_found": 0,
  "total_steps": 0
}

页面指纹生成规则：取控件树中的页面标题 + 前 3 个核心控件的 type 和 text 拼接后取前 50 字符。
```

### 6.2 多设备并行测试

如果有多台鸿蒙设备：

```bash
# 获取所有设备ID
DEVICES=$(hdc list targets | tr '\n' ' ')

# 对每个设备启动独立的测试进程
for DEVICE in $DEVICES; do
    claude -p "
    使用设备 $DEVICE 测试应用 com.example.myapp。
    所有 hdc 命令使用 'hdc -t $DEVICE' 前缀。
    报告输出到 reports/device_${DEVICE}/
    " --allowedTools "Bash(*),Read(*),Write(*)" \
      --max-turns 50 &
done

wait
echo "所有设备测试完成"
```

### 6.3 自定义 Stop Hook（防止过早结束）

在 `.claude/settings.json` 中添加：

```json
{
  "hooks": {
    "Stop": [{
      "type": "command",
      "command": "python3 -c \"import json; pages=json.load(open('explored_pages.json',encoding='utf-8')).get('pages',{}); total=len(pages); print(f'已探索 {total} 个页面'); exit(0 if total >= 10 else 1)\""
    }]
  }
}
```

> 这个 Hook 会在 Claude 想要结束时检查是否已探索了足够多的页面，如果不够会提示继续。

---

## 最终项目结构

```
harmonyos-explorer/
├── CLAUDE.md                    # Claude Code 上下文（核心配置）
├── .claude/
│   └── settings.json            # 权限和 Hook 配置
├── .mcp.json                    # MCP Server 注册
├── mcp-server/
│   ├── package.json
│   └── index.js                 # MCP Server 实现
├── scripts/
│   ├── observe.sh               # 一键获取 UI 状态
│   ├── parse_bounds.py          # 控件坐标解析
│   └── run_test.sh              # CI/CD 入口脚本
├── screenshots/                 # 截图存放
├── reports/                     # 测试报告
│   └── bugs.md
├── logs/                        # 日志存放
├── explored_pages.json          # 探索记忆
└── current_layout.json          # 最新控件树
```

---

## 常见问题

**Q: `uitest dumpLayout` 报错怎么办？**
A: 确认设备开发者模式已开启，尝试 `hdc shell uitest help` 看 uitest 是否可用。部分系统版本需要先执行 `hdc shell aa test` 启动 uitest daemon。

**Q: 截图拉取很慢？**
A: 改用 JPEG 格式：`snapshot_display -f /data/local/tmp/s.jpeg`，文件更小传输更快。

**Q: Claude 的视觉分析不够精确？**
A: 不要依赖 Claude 视觉分析来获取精确坐标，始终以控件树的 bounds 字段为准。截图分析主要用于：判断页面类型、检测视觉异常（布局错乱、图片缺失）、理解业务上下文。

**Q: 探索陷入循环怎么办？**
A: 在 CLAUDE.md 中加入规则："如果连续 3 步的页面指纹相同，按 Back 返回上一页并选择不同的操作路径"。同时确保 `explored_pages.json` 正确记录了已访问状态。

**Q: Token 消耗太高？**
A: 1) 控件树可以只传摘要（可交互元素列表）而非完整 JSON；2) 截图压缩到 800px 宽度；3) 常规导航只用控件树不截图，仅在检测到可疑变化时截图分析。
