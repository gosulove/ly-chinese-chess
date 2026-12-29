import XCTest
@testable import LYChineseChess

@MainActor
final class RatingStoreTests: XCTestCase {

    func testInitialEloAndRankTiers() {
        XCTAssertEqual(RankTier.tier(for: 1149).title, "新手入门")
        XCTAssertEqual(RankTier.tier(for: 1150).title, "业余初级")
        XCTAssertEqual(RankTier.tier(for: 1349).title, "业余初级")
        XCTAssertEqual(RankTier.tier(for: 1350).title, "业余中级")
        XCTAssertEqual(RankTier.tier(for: 1549).title, "业余中级")
        XCTAssertEqual(RankTier.tier(for: 1550).title, "业余高手")
        XCTAssertEqual(RankTier.tier(for: 1749).title, "业余高手")
        XCTAssertEqual(RankTier.tier(for: 1750).title, "棋坛名家")
    }

    func testEloDeltasAndPersistence() {
        let suiteName = "com.leongyutrading.lychinesechess.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = RatingStore(defaults: defaults, storageKey: "test_profile")
        XCTAssertEqual(store.currentElo, 1200)

        // 赢初级 +10 -> 1210
        store.recordMatch(difficulty: .easy, playerSide: .red, result: .win, endReason: .checkmate, totalRounds: 24, durationSeconds: 120)
        XCTAssertEqual(store.currentElo, 1210)

        // 输初级 -25 -> 1185
        store.recordMatch(difficulty: .easy, playerSide: .black, result: .loss, endReason: .resignation, totalRounds: 18, durationSeconds: 90)
        XCTAssertEqual(store.currentElo, 1185)

        // 赢中级 +25 -> 1210
        store.recordMatch(difficulty: .medium, playerSide: .red, result: .win, endReason: .checkmate, totalRounds: 36, durationSeconds: 240)
        XCTAssertEqual(store.currentElo, 1210)

        // 输中级 -15 -> 1195
        store.recordMatch(difficulty: .medium, playerSide: .red, result: .loss, endReason: .checkmate, totalRounds: 30, durationSeconds: 200)
        XCTAssertEqual(store.currentElo, 1195)

        // 赢高级 +45 -> 1240
        store.recordMatch(difficulty: .hard, playerSide: .red, result: .win, endReason: .checkmate, totalRounds: 50, durationSeconds: 420)
        XCTAssertEqual(store.currentElo, 1240)

        // 输高级 -5 -> 1235
        store.recordMatch(difficulty: .hard, playerSide: .black, result: .loss, endReason: .stalemate, totalRounds: 44, durationSeconds: 310)
        XCTAssertEqual(store.currentElo, 1235)

        // 大师难度 Elo 增量验证
        XCTAssertEqual(RatingStore.eloDelta(for: .master, result: .win), 65)
        XCTAssertEqual(RatingStore.eloDelta(for: .master, result: .loss), -2)

        // 重新加载验证本地持久化
        let reloaded = RatingStore(defaults: defaults, storageKey: "test_profile")
        XCTAssertEqual(reloaded.currentElo, 1235)
        XCTAssertEqual(reloaded.totalGames, 6)
        XCTAssertEqual(reloaded.totalWins, 3)
        XCTAssertEqual(reloaded.totalLosses, 3)
        XCTAssertEqual(reloaded.stats(for: .hard).wins, 1)
        XCTAssertEqual(reloaded.stats(for: .hard).losses, 1)
    }

    func testNicknameValidationAndPersistence() {
        let suiteName = "com.leongyutrading.lychinesechess.tests.nick.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = RatingStore(defaults: defaults, storageKey: "test_profile", nicknameKey: "test_nick")
        XCTAssertFalse(store.hasConfiguredNickname)
        XCTAssertFalse(store.saveInitialNickname("   "))
        XCTAssertFalse(store.saveInitialNickname("九个字的超级长昵称"))
        XCTAssertTrue(store.saveInitialNickname("冬天梁"))
        XCTAssertTrue(store.hasConfiguredNickname)
        XCTAssertEqual(store.playerNickname, "冬天梁")

        let reloaded = RatingStore(defaults: defaults, storageKey: "test_profile", nicknameKey: "test_nick")
        XCTAssertTrue(reloaded.hasConfiguredNickname)
        XCTAssertEqual(reloaded.playerNickname, "冬天梁")
    }
}
