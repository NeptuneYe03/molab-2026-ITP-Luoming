# Burrow 多模态笔记本

这是 iOS 17+ SwiftUI 源文件包。先在 Xcode 创建 iOS App 工程，再导入下面的文件。首页 My Burrow 的「＋」可以新增纯文字、照片、书签，或者把它们放在同一条记录里。书签卡片显示域名和网址，点开会打开网页。

## 1. 新建 Xcode 工程

- 选 iOS → App。Product Name 写 Burrow，Interface 选 SwiftUI，Language 选 Swift，Storage 选 None（如有）。
- 在 Burrow App target 的 General 中确认最低版本为 iOS 17 或更新。记下实际 Bundle Identifier。
- 先运行一次默认模板，确认模拟器可以打开。

## 2. 注册 Firebase App

- 在 Firebase Console 创建一个 Burrow 项目。在项目首页添加 Apple App，填刚才的 Bundle Identifier。
- 下载 Burrow 对应的 GoogleService-Info.plist。把文件拖进 Xcode 的 Burrow App 文件组，勾选 Burrow target，并选择复制文件。最终文件名应为 GoogleService-Info.plist。

官方指南 https://firebase.google.com/docs/ios/setup

## 3. 开启 Firebase 服务并发布规则

- Authentication → Get started → Sign-in method → Anonymous → Enable → Save。
- Firestore Database → Create database → Standard edition。如提示选择安全模式，选 Production mode。创建后，在 Firestore 的 Rules 页粘贴本包的 firestore.rules 全文，再点 Publish。
- Storage → Get started，按页面提示创建默认 bucket。Cloud Storage for Firebase 需要启用 Blaze 按量计费方案，启用前请先确认你愿意开通。建好后，在 Storage 的 Rules 页粘贴本包的 storage.rules 全文，再点 Publish。
- 如果你先测试纸条和书签，可以稍后开通 Storage。代码只会在笔记有照片时调用 Storage。开通 Storage 后，重新下载配置文件，确认其中有 STORAGE_BUCKET，并替换 Xcode 里的旧文件。

匿名账号让同一安装可以在重启后继续访问自己的笔记。这版没有跨设备登录。换手机或重装后，不能依靠匿名身份找回旧笔记。

官方指南
- https://firebase.google.com/docs/auth/ios/anonymous-auth
- https://firebase.google.com/docs/firestore/quickstart
- https://firebase.google.com/docs/storage/ios/start
- https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024

## 4. 导入源码和 Swift Package

- 在 Xcode 点 File → Add Package Dependencies，输入 https://github.com/firebase/firebase-ios-sdk.git 。
- 把 FirebaseCore、FirebaseAuth、FirebaseFirestore、FirebaseStorage 产品加到 Burrow target。
- 将本包 BurrowApp.swift 和 ContentView.swift 的内容覆盖进 Xcode 同名文件。工程只保留一个 @main。
- 把 BurrowNotebook.swift 和 BurrowComposer.swift 拖进 Burrow App 文件组，并勾选 Burrow target。两个 .rules 文件分别粘贴到 Firebase Console，不用导入 Xcode。
- 在 Burrow target → Info 增加 Boolean 类型的 FirebaseAppDelegateProxyEnabled，设为 NO。
- 在同一页增加 Privacy - Camera Usage Description（NSCameraUsageDescription），值可填 “Burrow uses your camera to attach a photo to a note.”

## 5. 验证

1. 选 iPhone 模拟器按 ⌘R，打开 My Burrow。
2. 点「＋」写一条 Week 09 test 并保存。回到 Firestore → Data，查看 users → 你的匿名 UID → notes。
3. 新增一条 apple.com。保存后点书签卡片，确认能打开网页。
4. 如果已配置 Storage，先用 Choose photo 选图，或连接真机用 Take photo。保存后查看 Storage → Files → users → 你的 UID → notePhotos。
5. 退出再打开 App，确认记录可以重新载入。若看到权限错误，核对 Xcode 中的 PROJECT_ID、Anonymous 开关和两份 Rules 是否已经 Publish。
