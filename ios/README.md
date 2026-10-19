# 昆虫世界 iOS / iPadOS

面向 iPhone 与 iPad 的原生 SwiftUI + Metal 图鉴。63 个可交互昆虫模型、图鉴、讲解、测验、笔记、照片、离线问答和对照台均随 App 打包；运行时不依赖 WebView 或 Three.js。

## 本地开发

```bash
npm run build:metal-assets
cd ios && xcodegen generate
xcodebuild -project InsectWorld.xcodeproj -scheme InsectWorld \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
cd .. && npm run ios:release-preflight
```

配置好 Apple Distribution profile 后，可用 `npm run ios:archive` 完成 Metal 资产生成、XcodeGen、签名归档、归档预检和 App Store 导出；没有匹配 profile 时，脚本会在导出前明确失败。

修改 `src/three/builders` 或 `src/data` 后，重新执行 `npm run build:metal-assets`，以同步 Metal 网格、中英文目录和服务端 AI 权威目录。该命令不会删除已经生成的其他语言目录；翻译目录需要单独按翻译流程更新。

## 发布前必须完成

- 在 Apple Developer 账户中为 `com.xinghebit.insectworld` 配置发布团队和 Distribution 证书；仓库不保存证书或私钥，`project.yml` 中的团队 ID 仍需按发布者账号核对。
- 使用真机完成 Metal 性能、暗色模式、照片选择与分享验证；模拟器不能替代该项。
- 在 App Store Connect 填写真实、公开可访问的隐私政策 URL 与支持 URL；自 1.1.0 (4) 起开放 AI Pro 在线讲解（`InsectWorldReleaseFeatures.aiSubscriptionsEnabled = true`），App Privacy 须按 `AppStore/metadata.md` 末尾的说明申报“其他用户内容”和“购买记录”（均为 App 功能、未关联身份、未用于追踪），与 `PrivacyInfo.xcprivacy` 保持一致。提交前须完成两档订阅商品配置、服务器部署与真机 Sandbox 验证。
- 上传前检查最终图标、截图、年龄分级、版权/内容授权和审核备注。iNaturalist 只在用户主动点按后于浏览器打开，不能表述为 App 内托管照片。
