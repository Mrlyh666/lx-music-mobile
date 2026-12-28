// iOS 构建配置：排除暂无 iOS 原生实现的 fork 库
// 这些库的 JS 入口是 Proxy 保护，导入安全；iOS 侧在 JS 层做平台分支（见 src/utils/fs.ts）
module.exports = {
  dependencies: {
    'react-native-file-system': {
      platforms: { ios: null },
    },
    'react-native-local-media-metadata': {
      platforms: { ios: null },
    },
  },
}
