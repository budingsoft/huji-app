import { http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

// 通义千问 API 请求体类型定义
interface QwenTextContent {
  type: string;
  text: string;
}

interface QwenImageUrl {
  url: string;
}

interface QwenImageContent {
  type: string;
  image_url: QwenImageUrl;
}

interface QwenSystemMessage {
  role: string;
  content: string;
}

interface QwenUserMessage {
  role: string;
  content: Array<QwenTextContent | QwenImageContent>;
}

interface QwenRequestBody {
  model: string;
  messages: Array<QwenSystemMessage | QwenUserMessage>;
  temperature?: number;
  max_tokens?: number;
}

interface QwenChoiceMessage {
  content: string;
}

interface QwenChoice {
  message: QwenChoiceMessage;
}

interface QwenResponse {
  choices: QwenChoice[];
}

/**
 * AI 识壶结果
 */
export interface AIPotResult {
  shape: string;          // 器型
  shapeConfidence: string; // 置信度描述
  clay: string;           // 泥料
  clayConfidence: string;
  capacity: string;       // 估计容量
  priceRange: string;     // 估价区间
  era: string;            // 年代/风格
  craftsmanship: string;  // 工艺判断（全手工/半手工/机车）
  teaSuggestion: string;  // 适泡茶类
  careTip: string;        // 养壶建议
  summary: string;        // 综合点评
}

/**
 * AI 识壶服务（单例）
 * 调用通义千问 VL（qwen-vl-plus）进行紫砂壶图片识别
 *
 * 使用前需要：
 * 1. 在阿里云开通通义千问 API：https://dashscope.console.aliyun.com/
 * 2. 获取 API Key
 * 3. 调用 setApiKey() 配置
 */
export class AIPotService {
  private static instance: AIPotService | null = null;
  // TODO: 上线前改为从服务端获取，不要硬编码在客户端
  private apiKey: string = '';
  private model: string = 'qwen-vl-max';
  private baseUrl: string = 'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions';

  static getInstance(): AIPotService {
    if (!AIPotService.instance) {
      AIPotService.instance = new AIPotService();
    }
    return AIPotService.instance;
  }

  setApiKey(key: string): void {
    this.apiKey = key;
  }

  isConfigured(): boolean {
    return this.apiKey.length > 0;
  }

  /**
   * 识别紫砂壶
   * @param imagePath 本地图片路径（file:// 开头或绝对路径）
   */
  async identify(imagePath: string): Promise<AIPotResult> {
    if (!this.apiKey) {
      throw new Error('API Key 未配置');
    }

    const base64 = await this.imageToBase64(imagePath);
    const imgUrl: QwenImageUrl = { url: `data:image/jpeg;base64,${base64}` };
    const imgContent: QwenImageContent = { type: 'image_url', image_url: imgUrl };

    // === 第1步：短提示识别器型（准确率最高） ===
    const step1Text: QwenTextContent = {
      type: 'text',
      text: '这把紫砂壶是什么器型？从德钟、仿古、西施、石瓢、掇球、井栏、秦权、汉瓦、龙蛋、潘壶、匏尊、虚扁、半月、美人肩、宫灯、葫芦、容天、思亭、笑樱、梨形、柱础中选一个最接近的，说明理由。'
    };
    const step1Msg: QwenUserMessage = { role: 'user', content: [step1Text, imgContent] };
    const step1Body: QwenRequestBody = { model: this.model, messages: [step1Msg] };

    const step1Content = await this.callApi(JSON.stringify(step1Body));

    // 从第1步提取器型名称
    const shapeMatch = step1Content.match(/\*\*([^*]{1,6})\*\*/);
    const detectedShape = shapeMatch ? shapeMatch[1].replace('壶', '') : '未识别';

    // === 第2步：基于已识别器型和第1步描述，补充完整信息（不再传图片，节省时间） ===
    const step2Prompt = `以下是对一把紫砂壶的鉴定描述：\n\n${step1Content}\n\n请基于以上描述，输出 JSON 格式的完整分析（放在\`\`\`json代码块中）：\n\`\`\`json\n{"shape":"${detectedShape}","shapeConfidence":"高/中/低","clay":"泥料","clayConfidence":"高/中/低","capacity":"容量","priceRange":"估价","era":"年代风格","craftsmanship":"工艺","teaSuggestion":"适泡茶类","careTip":"养壶建议","summary":"50字综合点评"}\n\`\`\``;
    const step2SysMsg: QwenSystemMessage = { role: 'system', content: '你是紫砂壶鉴赏专家。请根据鉴定描述输出结构化 JSON。' };
    const step2UserMsg: QwenSystemMessage = { role: 'user', content: step2Prompt };
    const step2Body: QwenRequestBody = { model: 'qwen-plus', messages: [step2SysMsg, step2UserMsg] };

    const step2Content = await this.callApi(JSON.stringify(step2Body));

    return this.parseResult(step2Content);
  }

  /** 调用 API 并返回文本内容 */
  private async callApi(requestBody: string): Promise<string> {
    const httpRequest = http.createHttp();
    try {
      const response = await httpRequest.request(this.baseUrl, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${this.apiKey}`,
        },
        extraData: requestBody,
        connectTimeout: 30000,
        readTimeout: 120000,
      });

      if (response.responseCode !== 200) {
        throw new Error(`API 请求失败: ${response.responseCode}`);
      }

      const body = JSON.parse(response.result as string) as QwenResponse;
      if (!body.choices || body.choices.length === 0) {
        throw new Error('API 返回为空');
      }

      return body.choices[0].message.content || '';
    } finally {
      httpRequest.destroy();
    }
  }

  // ===================== 提示词构造 =====================

  private buildSystemPrompt(): string {
    return `这是一把紫砂壶，请判断它的器型。从德钟、仿古、西施、石瓢、掇球、井栏、秦权、汉瓦、龙蛋、潘壶、匏尊、虚扁、半月、水平、美人肩、宫灯、葫芦、容天、思亭、笑樱、梨形、柱础中选一个最接近的，说明理由。

然后输出完整分析 JSON（放在\`\`\`json代码块中）：

\`\`\`json
{
  "shape": "器型名称",
  "shapeConfidence": "高/中/低",
  "clay": "泥料名称",
  "clayConfidence": "高/中/低",
  "capacity": "估计容量",
  "priceRange": "估价区间",
  "era": "年代或风格",
  "craftsmanship": "全手工/半手工/机车/无法判断",
  "teaSuggestion": "适合泡什么茶",
  "careTip": "一句话养壶建议",
  "summary": "综合点评"
}
\`\`\`

如果照片不是紫砂壶，shape 填"非紫砂壶"。`;
  }

  // ===================== 图片处理 =====================

  private async imageToBase64(imagePath: string): Promise<string> {
    // 去掉 file:// 前缀
    let realPath = imagePath;
    if (realPath.startsWith('file://')) {
      realPath = realPath.substring(7);
    }

    const stat = fs.statSync(realPath);
    const buf = new ArrayBuffer(stat.size);
    const file = fs.openSync(realPath, fs.OpenMode.READ_ONLY);
    fs.readSync(file.fd, buf);
    fs.closeSync(file);

    const base64Helper = new util.Base64Helper();
    return base64Helper.encodeToStringSync(new Uint8Array(buf));
  }

  // ===================== 结果解析 =====================

  private parseResult(content: string): AIPotResult {
    // 尝试提取 JSON（可能被 markdown 包裹）
    let jsonStr = content;
    const jsonMatch = content.match(/\{[\s\S]*\}/);
    if (jsonMatch) {
      jsonStr = jsonMatch[0];
    }

    try {
      const obj = JSON.parse(jsonStr) as Record<string, string>;
      return {
        shape: obj['shape'] ?? '未识别',
        shapeConfidence: obj['shapeConfidence'] ?? '—',
        clay: obj['clay'] ?? '未识别',
        clayConfidence: obj['clayConfidence'] ?? '—',
        capacity: obj['capacity'] ?? '—',
        priceRange: obj['priceRange'] ?? '—',
        era: obj['era'] ?? '—',
        craftsmanship: obj['craftsmanship'] ?? '—',
        teaSuggestion: obj['teaSuggestion'] ?? '—',
        careTip: obj['careTip'] ?? '—',
        summary: obj['summary'] ?? '—',
      };
    } catch (_) {
      // JSON 解析失败时返回原文作为 summary
      return {
        shape: '未识别',
        shapeConfidence: '—',
        clay: '未识别',
        clayConfidence: '—',
        capacity: '—',
        priceRange: '—',
        era: '—',
        craftsmanship: '—',
        teaSuggestion: '—',
        careTip: '—',
        summary: content.substring(0, 200),
      };
    }
  }
}
