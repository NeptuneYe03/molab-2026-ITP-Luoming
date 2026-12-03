# MemoryHouses：Xcode 起步代码（第一阶段：不连 Firebase）

这套代码先把所有数据存在手机本地（一个 JSON 文件），不需要 Firebase 就能在 Xcode 里跑起来。
以后连 Firebase 时，只需要改 `RoomStore.swift` 里标着 `// FIREBASE:` 的那些地方，界面代码不用动。

## 文件说明

| 文件 | 内容 |
|------|------|
| `MemoryHousesApp.swift` | App 入口；根据有没有名字，决定显示名字页还是首页 |
| `Theme.swift` | 颜色、字体、胶囊按钮、首字母头像、提示条 |
| `Models.swift` | 数据模型：Member、Room、Photo、OpenRecord、DoorState |
| `Profile.swift` | 你是谁：名字和随机 id（存在本机）；开发用的「切换身份」 |
| `RoomStore.swift` | 所有数据操作：建房间、加入、上传、先到先得排门、拆门、删除后补位 |
| `Helpers.swift` | 20 扇门的格子布局、手绘抖动边框、固定随机数、图片压缩 |
| `HouseViews.swift` | 房子插画、门上的花纹、单扇门（含翻盖动画）、拍立得卡片 |
| `Screens.swift` | 名字页、首页（左右滑动）、房间页、建房间 / 加入房间页 |
| `Sheets.swift` | 我的照片、成员与房间号、设置（含开发者菜单） |
| `SampleArt.swift` | 开发用的示例图片，一键填充测试数据 |

## 怎么放进 Xcode（大约 5 分钟）

1. 打开 Xcode → **File → New → Project → iOS → App**
   - Product Name 填 `MemoryHouses`
   - Interface 选 **SwiftUI**，Language 选 **Swift**
   - Storage 选 **None**，不要勾选 Tests
2. 在左侧项目里选中蓝色项目图标 → TARGETS → General，把 **Minimum Deployments 改成 iOS 17.0**
3. 在左侧文件列表里**删掉 `ContentView.swift`**（选 Move to Trash）
4. 把这个文件夹里的 **10 个 `.swift` 文件**全部拖进 Xcode 左侧的 `MemoryHouses` 文件夹
   - 弹窗里勾选 **Copy items if needed**，并确认 **Add to targets: MemoryHouses** 已勾选
   - 如果提示 `MemoryHousesApp.swift` 已存在，选择替换（Replace）
5. 顶部运行目标选 **iPhone 17 Pro** 模拟器，按 **⌘R** 运行

## 跑起来以后，一个人这样测试

1. 输入名字 → 首页最后一页「Build a room」建一个房间
2. 点房间右上角的头像排 → 往下滑到 **Developer** → 点 **Fill with test photos**
   （会加入 Test Ana、Test Ben 两个测试朋友，并替他们放 8 张示例图）
3. 回到房间，点门 → 翻开就是「from Test Ana」✓
4. 点 **My photos** 上传几张你自己的照片 → 你放的门上会贴「you」，你自己拆不了
5. 右上角齿轮 → **Developer · switch identity** → 选 **Be Test Ana**
   → 现在你是 Ana，可以去拆你刚才放的照片
6. 再切回 **Be me** → 你的门上会显示「you · 1✓」

> 开发者菜单只在 Debug 编译里出现（`#if DEBUG`），以后打包上架不会显示。
> 第一阶段两个模拟器之间**不会**同步数据，因为数据存在各自的本地；连上 Firebase（To-Do 第 7 天）之后，就可以开两个模拟器互相测试了。

## 字体（可选）

不加字体也能跑：标题会自动用 Apple 自带的衬线字体（New York）。
如果想用 Fraunces 和 Poppins：

1. 从 Google Fonts 下载 .ttf 文件，拖进项目（勾选 target）
2. 在 Info.plist 里添加 `Fonts provided by application`（`UIAppFonts`），把文件名一个个填进去
3. 如果字体没生效，多半是代码里写的字体名和字体文件里的真实名字不一样。可以临时加一行 `print(UIFont.familyNames)` 打印出所有字体名，再把 `Theme.swift` 里的 `"Fraunces"`、`"Poppins"` 换成打印出来的名字

## 常见问题

- **报错 `'Observable' is only available in iOS 17`** → 第 2 步的最低版本没改成 iOS 17
- **报错 `Invalid redeclaration of 'MemoryHousesApp'`** → Xcode 自动生成的那个 App 文件还在，删掉一个，只留这里的
- **想清空所有数据重来** → 在模拟器里长按 App 图标删除，重新运行
