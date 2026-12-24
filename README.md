# 中国象棋（LY Chinese Chess）

纯原生 **Swift + SwiftUI** 开发的 iOS 中国象棋人机对战应用（支持 iPhone 与 iPad 竖屏），采用全浅色暖宣纸与竹木纹东方美学设计。

## 基础工程信息
- **App 显示名称**：`中国象棋`（App Store Connect：`LY Chinese Chess`）
- **Bundle ID**：`com.leongyutrading.lychinesechess`
- **SKU**：`lychinesechess2026`
- **最低系统**：iOS 17.0+（零第三方依赖，原生 SwiftUI + Swift Charts + AVFoundation）
- **方向与外观**：严格竖屏锁死（iPhone & iPad）+ 严格浅色模式

## 核心功能（第一阶段）
1. **完整中国象棋规则引擎（纯 Swift）**
   - 车、马（别马腿）、相/象（塞象眼、不过河）、仕/士（九宫）、帅/将（九宫、飞将照面）、炮（隔子炮架吃子）、兵/卒（过河前直走、过河后可横走、不可后退）。
   - 完整判定：将军、应将、绝杀、困毙、三次重复局面判和、六十回合自然限着和棋、无攻杀子力和棋。
   - 支持悔棋（人机模式一次撤销双方各一步）、提示、新局与认输。
2. **三档纯 Swift AI 引擎（后台异步搜索）**
   - Alpha-Beta 剪枝 + MVV-LVA 吃子排序 + 杀手启发 + 历史启发 + 置换表 + 迭代加深 + 静态搜索。
   - **初级（入门新手）**：深度 2 层、关闭静态搜索、纯子力评估、前 4~5 候选按权重随机（含约 20% 失误率）。
   - **中级（业余进阶）**：深度 3~4 层、有限静态搜索（2~3 层）、精简开局库（3~4 步）、子力 + PST、前 2 候选随机。
   - **高级（挑战高手）**：迭代加深 5~6 层（限时 1.5~2.0s，残局自动加深）、完整静态搜索、主流开局库（6~8 步，中炮/屏风马/反宫马/顺炮/仙人指路/飞相局等）、子力 + PST + 机动性/护将/炮架/过河兵奖励、0 随机失误。
3. **本地 Elo 水平评估与战绩**
   - 初始 Elo `1200`，赢/输按难度动态结算（初级 +10/-25，中级 +25/-15，高级 +45/-5）。
   - 段位称号：`新手入门` / `业余初级` / `业余中级` / `业余高手` / `棋坛名家`。
   - 环形 Elo 仪表盘、三档胜率统计、原生 **Swift Charts** 近期积分走势图与近期对局记录。
4. **跨平台解耦协议（为第二阶段预留）**
   - `MoveProtocol.swift` 定义标准起止坐标 JSON 走子报文与 `OpponentMoveProvider` 协议，便于第二阶段接入 `wss://yuqk.com/ly/chess/ws` 跨平台联机对战及后续原生 Android 移植。

## 本地打开与 CI/CD
- 本地 macOS 生成 Xcode 工程：
  ```bash
  brew install xcodegen
  xcodegen generate --spec project.yml
  open LYChineseChess.xcodeproj
  ```
- GitHub Actions（`.github/workflows/ios-testflight.yml`）运行在 `macos-26` Runner，推送至 `main` 后自动执行单元测试、Release 归档、App Store Connect API Key 云端自动签名与 TestFlight 自动上传。

---
Thanks for playing · By 冬天梁
