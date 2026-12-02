# BrightWeb ePulse

BrightWeb ePulse 是面向 Quote/0 墨水屏设备的 iOS 课表与信息终端客户端。它使用 SwiftUI 构建，通过低功耗蓝牙将课程、课程时间、设备时钟、天气设置和自定义课间画面同步到 Quote/0。

## 功能

- 编辑周一至周日的课程安排与每节课时间
- 通过蓝牙发现、连接并同步 Quote/0
- 同步时校准设备时间，并显示设备电量与传输进度
- 生成适配 296 × 152 黑白墨水屏的课表和状态画面
- 配置课间画面、睡眠时段与天气信息
- 使用本地存储保存课表和设置，不依赖项目服务器

## 环境要求

- macOS 与 Xcode 15 或更高版本
- iOS 17 或更高版本
- 支持配套 BrightWeb ePulse 固件的 Quote/0 设备
- 蓝牙功能需要使用 iPhone 真机测试

## 开始使用

1. 使用 Xcode 打开 `QuoteTimetable.xcodeproj`。
2. 在项目的 Signing & Capabilities 中选择自己的开发团队。
3. 如默认 Bundle Identifier 已被占用，请将 `dev.brightweb.epulse` 修改为自己的唯一标识。
4. 连接 iPhone 后构建并运行应用。
5. 为 Quote/0 安装配套固件，在应用中搜索设备并同步课表。

## 数据与隐私

课程、课程时间和显示设置默认保存在 iPhone 本地。数据仅在用户主动同步时通过蓝牙发送到已连接的 Quote/0，不经过项目服务器。

## 项目结构

- `QuoteTimetable/`：SwiftUI 界面、课表模型、蓝牙传输和墨水屏渲染代码
- `QuoteTimetable.xcodeproj/`：Xcode 工程配置

## 许可证

本项目使用 MIT License，详情见 `LICENSE`。
