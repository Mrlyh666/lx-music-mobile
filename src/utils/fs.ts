import { Platform } from 'react-native'
import RNFS from 'react-native-fs'
import { fromByteArray, toByteArray } from 'react-native-quick-base64'
import pako from 'pako'
import type {
  OpenDocumentOptions,
  Encoding,
  HashAlgorithm,
} from 'react-native-file-system'

let FileSystem: any
let Dirs: any
let AndroidScoped: any
let _getExternalStoragePaths: any

if (Platform.OS === 'android') {
  // eslint-disable-next-line @typescript-eslint/no-var-requires
  const rnFileSystem = require('react-native-file-system')
  FileSystem = rnFileSystem.FileSystem
  Dirs = rnFileSystem.Dirs
  AndroidScoped = rnFileSystem.AndroidScoped
  _getExternalStoragePaths = rnFileSystem.getExternalStoragePaths
}

export type {
  FileType,
  OpenDocumentOptions,
  Encoding,
  HashAlgorithm,
} from 'react-native-file-system'

interface FileType {
  name: string
  path: string
  isDirectory: boolean
  isFile: boolean
  lastModified: number
  canRead: boolean
  data: string
  mimeType: string
  size: number
}

const isAndroid = Platform.OS === 'android'

export const extname = (name: string) => name.lastIndexOf('.') > 0 ? name.substring(name.lastIndexOf('.') + 1) : ''

// 目录路径：Android 走 react-native-file-system，iOS 走 react-native-fs
export const temporaryDirectoryPath = isAndroid ? Dirs.CacheDir : RNFS.CachesDirectoryPath
export const externalStorageDirectoryPath = isAndroid ? Dirs.SDCardDir : RNFS.DocumentDirectoryPath
export const privateStorageDirectoryPath = isAndroid ? Dirs.DocumentDir : RNFS.DocumentDirectoryPath

// Android 专属（SAF 存储框架），iOS 上直接拒绝
export const getExternalStoragePaths = async(is_removable?: boolean) => {
  if (!isAndroid) throw new Error('Not supported on iOS')
  return _getExternalStoragePaths(is_removable)
}

export const selectManagedFolder = async(isPersist: boolean = false) => {
  if (!isAndroid) throw new Error('Not supported on iOS')
  return AndroidScoped.openDocumentTree(isPersist)
}
export const selectFile = async(options: OpenDocumentOptions) => {
  if (!isAndroid) throw new Error('Not supported on iOS')
  return AndroidScoped.openDocument(options)
}
export const removeManagedFolder = async(path: string) => {
  if (!isAndroid) throw new Error('Not supported on iOS')
  return AndroidScoped.releasePersistableUriPermission(path)
}
export const getManagedFolders = async() => {
  if (!isAndroid) return []
  return AndroidScoped.getPersistedUriPermissions()
}

export const getPersistedUriList = async() => {
  if (!isAndroid) return []
  return AndroidScoped.getPersistedUriPermissions()
}

// ============ 文件操作：iOS 用 react-native-fs 实现，形状对齐 react-native-file-system ============

const mapRNFSItem = (item: any): FileType => ({
  name: String(item.name),
  path: String(item.path),
  isDirectory: typeof item.isDirectory == 'function' ? item.isDirectory() : item.isDirectory,
  isFile: typeof item.isFile == 'function' ? item.isFile() : item.isFile,
  lastModified: item.mtime ? new Date(String(item.mtime)).getTime() : 0,
  canRead: true,
  data: '',
  mimeType: '',
  size: item.size,
})

export const readDir = async(path: string) => {
  if (isAndroid) return FileSystem.ls(path)
  const items = await RNFS.readDir(path)
  return items.map(mapRNFSItem)
}

export const unlink = async(path: string) => {
  if (isAndroid) return FileSystem.unlink(path)
  return RNFS.unlink(path)
}

export const mkdir = async(path: string) => {
  if (isAndroid) return FileSystem.mkdir(path)
  return RNFS.mkdir(path)
}

export const stat = async(path: string) => {
  if (isAndroid) return FileSystem.stat(path)
  const info = await RNFS.stat(path)
  return {
    name: info.name,
    path: info.path,
    isDirectory: info.isDirectory(),
    isFile: info.isFile(),
    lastModified: info.mtime ? new Date(info.mtime).getTime() : 0,
    canRead: true,
    data: '',
    mimeType: '',
    size: info.size,
  }
}
export const hash = async(path: string, algorithm: HashAlgorithm) => {
  if (isAndroid) return FileSystem.hash(path, algorithm)
  return RNFS.hash(path, algorithm)
}

export const readFile = async(path: string, encoding?: Encoding) => {
  if (isAndroid) return FileSystem.readFile(path, encoding)
  return RNFS.readFile(path, encoding)
}

// export const copyFile = async(fromPath: string, toPath: string) => FileSystem.cp(fromPath, toPath)

export const moveFile = async(fromPath: string, toPath: string) => {
  if (isAndroid) return FileSystem.mv(fromPath, toPath)
  await RNFS.moveFile(fromPath, toPath)
}

// ============ gzip：Android 走原生实现，iOS 用 pako（与 Android GZIPOutputStream 互通） ============

export const gzipFile = async(fromPath: string, toPath: string) => {
  if (isAndroid) return FileSystem.gzipFile(fromPath, toPath)
  const data = await RNFS.readFile(fromPath)
  const compressed = pako.gzip(data)
  await RNFS.writeFile(toPath, fromByteArray(compressed), 'base64')
}

export const unGzipFile = async(fromPath: string, toPath: string) => {
  if (isAndroid) return FileSystem.unGzipFile(fromPath, toPath)
  const data = await RNFS.readFile(fromPath, 'base64')
  const decompressed = pako.ungzip(toByteArray(data))
  await RNFS.writeFile(toPath, fromByteArray(decompressed), 'base64')
}

export const gzipString = async(data: string, encoding?: Encoding) => {
  if (isAndroid) return FileSystem.gzipString(data, encoding)
  const compressed = pako.gzip(encoding == 'base64' ? toByteArray(data) : data)
  return fromByteArray(compressed)
}

export const unGzipString = async(data: string, encoding?: Encoding) => {
  if (isAndroid) return FileSystem.unGzipString(data, encoding)
  const bytes = toByteArray(data)
  if (encoding == 'base64') return fromByteArray(pako.ungzip(bytes))
  // eslint-disable-next-line @typescript-eslint/no-unsafe-return
  return pako.ungzip(bytes, { to: 'string' })
}

export const existsFile = async(path: string) => {
  if (isAndroid) return FileSystem.exists(path)
  return RNFS.exists(path)
}

export const rename = async(path: string, name: string) => {
  if (isAndroid) return FileSystem.rename(path, name)
  const parentPath = path.substring(0, path.lastIndexOf('/'))
  await RNFS.moveFile(path, `${parentPath}/${name}`)
}

export const writeFile = async(path: string, data: string, encoding?: Encoding) => {
  if (isAndroid) return FileSystem.writeFile(path, data, encoding)
  return RNFS.writeFile(path, data, encoding)
}

export const appendFile = async(path: string, data: string, encoding?: Encoding) => {
  if (isAndroid) return FileSystem.appendFile(path, data, encoding)
  return RNFS.appendFile(path, data, encoding)
}

export const downloadFile = (url: string, path: string, options: Omit<RNFS.DownloadFileOptions, 'fromUrl' | 'toFile'> = {}) => {
  if (!options.headers) {
    options.headers = {
      'User-Agent': 'Mozilla/5.0 (Linux; Android 10; Pixel 3) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/79.0.3945.79 Mobile Safari/537.36',
    }
  }
  return RNFS.downloadFile({
    fromUrl: url, // URL to download file from
    toFile: path, // Local filesystem path to save the file to
    ...options,
  })
}

export const stopDownload = (jobId: number) => {
  RNFS.stopDownload(jobId)
}
