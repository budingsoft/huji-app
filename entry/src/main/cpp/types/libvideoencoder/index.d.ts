export interface EncodeOptions {
  imagePaths: string[];
  outputPath: string;
  width?: number;
  height?: number;
  fps?: number;
  bitrate?: number;
  framesPerImage?: number;
  bgmPath?: string;
  crossFadeFrames?: number;
}

export interface EncodeResult {
  success: boolean;
  outputPath: string;
  errorMessage?: string;
}

export function applyFastStart(filePath: string): void;

export function encodeVideo(
  options: EncodeOptions,
  progressCallback?: (current: number, total: number) => void
): Promise<EncodeResult>;
