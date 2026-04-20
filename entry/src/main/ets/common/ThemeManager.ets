/**
 * 主题管理(会员专属切换)
 *
 * 4 套中式主题:
 *   - dizuo  紫泥(默认,免费)
 *   - zhuni  朱泥红(VIP)
 *   - duan   段泥黄(VIP)
 *   - benlu  本山绿(VIP)
 */
import { HuJiStorage } from '../service/Storage';

export interface ThemeProfile {
  key: string;
  name: string;
  vipOnly: boolean;
  bgPrimary: string;
  bgSecondary: string;
  surface: string;
  surfaceElevated: string;
  brandPrimary: string;
  brandSecondary: string;
  brandAccent: string;
  brandDark: string;
  textPrimary: string;
  textSecondary: string;
  textTertiary: string;
  divider: string;
}

const THEMES: ThemeProfile[] = [
  {
    key: 'dizuo',
    name: '底槽清(默认)',
    vipOnly: false,
    bgPrimary: '#0F0B08',
    bgSecondary: '#1A130D',
    surface: '#221912',
    surfaceElevated: '#2C2018',
    brandPrimary: '#B8743D',
    brandSecondary: '#8C4A2B',
    brandAccent: '#D4AF7A',
    brandDark: '#5C3220',
    textPrimary: '#F5EEE3',
    textSecondary: '#C5B8A5',
    textTertiary: '#7A6F60',
    divider: '#33271D'
  },
  {
    key: 'zhuni',
    name: '朱泥红',
    vipOnly: true,
    bgPrimary: '#0E0707',
    bgSecondary: '#180D0B',
    surface: '#241310',
    surfaceElevated: '#321A15',
    brandPrimary: '#C04830',
    brandSecondary: '#8E2B1B',
    brandAccent: '#E89A7A',
    brandDark: '#5A1D12',
    textPrimary: '#F5EAE5',
    textSecondary: '#C8B0A5',
    textTertiary: '#806A60',
    divider: '#3A2018'
  },
  {
    key: 'duan',
    name: '段泥黄',
    vipOnly: true,
    bgPrimary: '#0F0B05',
    bgSecondary: '#1B140A',
    surface: '#251B0E',
    surfaceElevated: '#322512',
    brandPrimary: '#C8923A',
    brandSecondary: '#8E6420',
    brandAccent: '#E8C575',
    brandDark: '#5C3F12',
    textPrimary: '#F5EFD8',
    textSecondary: '#C5B89A',
    textTertiary: '#7A6F50',
    divider: '#33291A'
  },
  {
    key: 'benlu',
    name: '本山绿',
    vipOnly: true,
    bgPrimary: '#080C08',
    bgSecondary: '#0E1610',
    surface: '#152018',
    surfaceElevated: '#1C2A20',
    brandPrimary: '#7A9856',
    brandSecondary: '#506838',
    brandAccent: '#B5C885',
    brandDark: '#33401E',
    textPrimary: '#EAF3DC',
    textSecondary: '#B0BC9A',
    textTertiary: '#6A7560',
    divider: '#1F2D20'
  }
];

const KEY_THEME = 'huji_theme_key';

export class ThemeManager {
  private static current: ThemeProfile = THEMES[0];
  private static loaded: boolean = false;

  static themes(): ThemeProfile[] {
    return THEMES;
  }

  static load(): void {
    if (ThemeManager.loaded) return;
    const k = HuJiStorage.getInstance().getString(KEY_THEME, 'dizuo');
    const t = THEMES.find(x => x.key === k);
    if (t) ThemeManager.current = t;
    ThemeManager.loaded = true;
  }

  static get(): ThemeProfile {
    if (!ThemeManager.loaded) ThemeManager.load();
    return ThemeManager.current;
  }

  static async set(key: string): Promise<boolean> {
    const t = THEMES.find(x => x.key === key);
    if (!t) return false;
    ThemeManager.current = t;
    await HuJiStorage.getInstance().setString(KEY_THEME, key);
    return true;
  }

  static currentKey(): string {
    return ThemeManager.get().key;
  }
}
