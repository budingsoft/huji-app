import { media } from '@kit.MediaKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';

/**
 * 数字展馆环境音播放服务
 * 单例 · 循环播放 rawfile/audio/ambient.mp3
 *
 * 注意:需要由用户或开发者在 entry/src/main/resources/rawfile/audio/ 放入
 *      ambient.mp3(煮水声 / 风铃 / 禅意白噪音等),否则 start() 会静默失败
 */
export class AmbientAudioService {
  private static instance: AmbientAudioService | null = null;
  private player: media.AVPlayer | null = null;
  private _playing: boolean = false;
  private _available: boolean = true;   // 音频资源是否可用,首次失败后置 false

  static getInstance(): AmbientAudioService {
    if (!AmbientAudioService.instance) {
      AmbientAudioService.instance = new AmbientAudioService();
    }
    return AmbientAudioService.instance;
  }

  isPlaying(): boolean {
    return this._playing;
  }

  /** 音频是否可用(首次尝试播放失败后会变 false,用于 UI 灰显) */
  isAvailable(): boolean {
    return this._available;
  }

  /** 开始循环播放环境音 */
  async start(ctx: common.UIAbilityContext | common.Context): Promise<boolean> {
    if (this._playing) return true;
    if (!this._available) return false;

    try {
      if (!this.player) {
        this.player = await media.createAVPlayer();
        this.player.loop = true;
        this.player.on('error', (err: BusinessError) => {
          console.error(`AmbientAudio error: code=${err.code}, msg=${err.message}`);
          this._available = false;
          this._playing = false;
        });
        this.player.on('stateChange', (state: string) => {
          if (state === 'initialized') {
            this.player?.prepare().catch((e: BusinessError) => {
              console.error(`AmbientAudio prepare error: ${e.message}`);
              this._available = false;
            });
          } else if (state === 'prepared') {
            this.player?.play().catch((e: BusinessError) => {
              console.error(`AmbientAudio play error: ${e.message}`);
              this._available = false;
            });
          } else if (state === 'playing') {
            this._playing = true;
          } else if (state === 'paused' || state === 'stopped') {
            this._playing = false;
          }
        });
      }

      // 从 rawfile 读取音频描述符
      const resourceManager = (ctx as common.UIAbilityContext).resourceManager
        || (ctx as common.Context).resourceManager;
      if (!resourceManager) {
        this._available = false;
        return false;
      }

      const fileDescriptor = await resourceManager.getRawFd('audio/ambient.mp3');
      this.player.fdSrc = {
        fd: fileDescriptor.fd,
        offset: fileDescriptor.offset,
        length: fileDescriptor.length
      };
      return true;
    } catch (e) {
      const msg = (e as Record<string, Object>)['message'] as string || '未知错误';
      console.error(`AmbientAudio start failed: ${msg}`);
      this._available = false;
      this._playing = false;
      return false;
    }
  }

  /** 停止并释放 */
  async stop(): Promise<void> {
    if (!this.player) {
      this._playing = false;
      return;
    }
    try {
      await this.player.stop();
      await this.player.reset();
      this._playing = false;
    } catch (e) {
      const msg = (e as Record<string, Object>)['message'] as string || '未知错误';
      console.error(`AmbientAudio stop error: ${msg}`);
    }
  }

  /** 彻底释放(页面销毁时调用) */
  async release(): Promise<void> {
    if (this.player) {
      try {
        await this.player.release();
      } catch (_e) {}
      this.player = null;
    }
    this._playing = false;
  }
}
