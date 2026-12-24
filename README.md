# 中国象棋（LY Chinese Chess）

双端纯原生开发的中国象棋应用（**iOS Swift + SwiftUI** & **Android Kotlin + Jetpack Compose**），严格采用全浅色暖宣纸（`#FAF5EA`）与浅色竹木纹视觉体系，支持人机对战、本地 Elo 水平评估与跨平台实时好友联机切磋。

## 工程信息
- **App 显示名称**：`中国象棋`（App Store Connect：`LY Chinese Chess`）
- **Bundle ID / Application ID**：`com.leongyutrading.lychinesechess`
- **SKU**：`lychinesechess2026`
- **方向与外观**：双端严格竖屏锁死 + 严格全浅色暖宣纸模式（禁止深色模式），全简体中文界面。

## 双端统一 9 页流程与核心能力
1. **首次启动昵称页**：仅首次打开 App 出现，设置 1~8 位对局昵称并永久保存（iOS `UserDefaults` / Android `SharedPreferences`）。
2. **双模式首页**：当前水平与 Elo 卡片（点击进入战绩页）+「人机对战」（金棕卡）与「好友切磋」（朱红卡）两大入口。
3. **人机对战配置页**：初级 / 中级 / 高级三档 AI 难度选择 + 执红先手 / 执黑后手。
4. **人机对局页**：9×10 竹木棋盘（支持点选与防误触拖拽）、局面评估条、计时器与底部四键工具栏（悔棋 / 提示 / 新局 / 认输）。
5. **水平评估与战绩页**：环形 Elo 仪表盘、总对局与总胜率、三档难度胜率统计、近期 Elo 趋势图（iOS Swift Charts / Android Compose Canvas）与近期对局记录。
6. **好友切磋大厅**：联机状态指示徽章、「创建房间」朱红卡（4 位房号 + 复制，执红先手）与「加入房间」金棕卡（4 位独立数字输入框，执黑后手）。
7. **等待好友加入页**：大号 4 位房号、一键复制、旋转金色光环与取消等待，好友加入后自动开局。
8. **好友切磋对局页**：实时同步落子、双方昵称与计时、底部精简三键（请求悔棋 / 求和 / 认输）。
9. **交互确认与结算弹窗**：暖宣纸双按钮悔棋/求和/重开确认框；好友切磋结算标注「好友切磋不计入 Elo 评分」，提供「再来一局」与「返回大厅」。

## CI/CD 自动化发布
- **iOS TestFlight（`.github/workflows/ios-testflight.yml`）**：`macos-26` Runner 自动生成工程、执行单元测试、Cloud Signing 签名打包并上传至 TestFlight。
- **Android APK（`.github/workflows/android-build.yml`）**：`ubuntu-latest` + JDK 17 自动执行单元测试与 `./gradlew assembleDebug`，并将 `LY-Chinese-Chess-Android.apk` 上传为 GitHub Actions Artifact。

---
Thanks for playing · By 冬天梁
