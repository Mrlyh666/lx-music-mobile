import { Platform } from 'react-native'
import { temporaryDirectoryPath, readDir, unlink, extname } from '@/utils/fs'

let _readPic: (path: string, cachePath: string) => Promise<string>

if (Platform.OS === 'android') {
  // eslint-disable-next-line @typescript-eslint/no-var-requires
  _readPic = require('react-native-local-media-metadata').readPic
} else {
  // iOS：该库暂无原生实现，功能入口在 iOS 上禁用
  _readPic = async() => {
    throw new Error('Local media metadata is not supported on iOS yet')
  }
}

export type { MusicMetadata, MusicMetadataFull } from 'react-native-local-media-metadata'

let cleared = false
const picCachePath = temporaryDirectoryPath + '/local-media-metadata'

export const scanAudioFiles = async(dirPath: string) => {
  const files = await readDir(dirPath)
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  return files.filter((file: any) => {
    if (file.mimeType?.startsWith('audio/')) return true
    if (extname(String(file?.name ?? '')) === 'ogg') return true
    return false
  }).map((file: any) => file)
}

const clearPicCache = async() => {
  await unlink(picCachePath)
  cleared = true
}

export const readPic = async(dirPath: string): Promise<string> => {
  if (!cleared) await clearPicCache()
  return _readPic(dirPath, picCachePath)
}

// iOS 上这些功能暂不可用，提供占位实现避免崩溃（签名放宽以兼容调用方）
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const readMetadata = async(..._args: any[]) => {
  throw new Error('Local media metadata is not supported on iOS yet')
}
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const writeMetadata = async(..._args: any[]) => {
  throw new Error('Local media metadata is not supported on iOS yet')
}
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const writePic = async(..._args: any[]) => {
  throw new Error('Local media metadata is not supported on iOS yet')
}
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const readLyric = async(..._args: any[]) => {
  throw new Error('Local media metadata is not supported on iOS yet')
}
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const writeLyric = async(..._args: any[]) => {
  throw new Error('Local media metadata is not supported on iOS yet')
}
