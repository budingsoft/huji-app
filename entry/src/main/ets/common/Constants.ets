/** 全局常量 */
export class HuJiConst {
  static readonly APP_NAME: string = '壶记';
  static readonly APP_VERSION: string = '1.0.0';
  static readonly APP_SLOGAN: string = '让每一把壶,都有自己的成长日记';

  // 存储 key
  static readonly PREF_NAME: string = 'huji_prefs';
  static readonly KEY_USER: string = 'user';
  static readonly KEY_THEME: string = 'theme';
  static readonly KEY_REMIND_TIME: string = 'remind_time';
  static readonly KEY_FIRST_LAUNCH: string = 'first_launch';
  static readonly KEY_CURRENT_POT_ID: string = 'current_pot_id';
  static readonly KEY_POTS: string = 'pots';
  static readonly KEY_RECORDS: string = 'records';

  // 免费用户限制
  static readonly FREE_MAX_POTS: number = 3;
  static readonly FREE_MAX_RECORDS_PER_POT: number = 30;

  // 路由
  static readonly ROUTE_HOME: string = 'pages/MainTabPage';
  static readonly ROUTE_DETAIL: string = 'pages/PotDetailPage';
  static readonly ROUTE_CHECKIN: string = 'pages/CheckInPage';
  static readonly ROUTE_ADD_POT: string = 'pages/AddPotPage';
  static readonly ROUTE_SETTINGS: string = 'pages/SettingsPage';
  static readonly ROUTE_MEMBERSHIP: string = 'pages/MembershipPage';
  static readonly ROUTE_KNOWLEDGE: string = 'pages/KnowledgePage';
  static readonly ROUTE_SHAPE_WIKI: string = 'pages/ShapeWikiPage';
  static readonly ROUTE_CLAY_WIKI: string = 'pages/ClayWikiPage';
  static readonly ROUTE_ABOUT: string = 'pages/AboutPage';
  static readonly ROUTE_CLOUD_BACKUP: string = 'pages/CloudBackupPage';
  static readonly ROUTE_AI_POT: string = 'pages/AIPotPage';
  static readonly ROUTE_EXHIBITION_LABEL: string = 'pages/ExhibitionLabelPage';
  static readonly ROUTE_GALLERY: string = 'pages/GalleryPage';

  // 通义千问 API Key（TODO: 上线前改为从服务端获取）
  // 通义千问 VL Max API Key
  static readonly AI_API_KEY: string = 'sk-a4711e5edbbe48979fbe59a5c956c931';
}

/** 器型枚举 */
export const POT_SHAPES: string[] = [
  '西施', '石瓢', '仿古', '掇球', '德钟', '汉瓦', '龙蛋', '井栏',
  '潘壶', '匏尊', '虚扁', '半月', '水平', '美人肩', '宫灯', '葫芦',
  '柱础', '思亭', '巨轮珠', '其他'
];

/** 泥料枚举 */
export const POT_CLAYS: string[] = [
  '底槽清', '原矿紫泥', '清水泥', '老段泥', '本山绿泥', '黄金段',
  '降坡泥', '朱泥', '大红袍', '小煤窑朱泥', '红皮龙', '青灰段',
  '黑星砂', '青段', '其他'
];

/** 心情标签 */
export const MOOD_TAGS: string[] = [
  '惬意', '专注', '安宁', '欣喜', '悠然', '回味', '初识', '深交'
];

/** 茶种 */
export const TEA_TYPES: string[] = [
  '生普', '熟普', '岩茶', '红茶', '绿茶', '白茶', '黄茶', '黑茶', '乌龙', '花茶', '其他'
];
