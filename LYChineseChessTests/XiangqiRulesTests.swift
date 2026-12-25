import XCTest
@testable import LYChineseChess

final class XiangqiRulesTests: XCTestCase {

    func testInitialBoardSetupAndFENRoundTrip() {
        let board = XiangqiBoard()
        XCTAssertEqual(board.toFEN(), XiangqiBoard.initialFEN)
        XCTAssertEqual(board.totalPieceCount, 32)
        XCTAssertEqual(board.sideToMove, .red)
        XCTAssertEqual(XiangqiRules.evaluateStatus(for: board), .playing)

        // 开局红方标准共有 44 个合法走法
        let initialMoves = XiangqiRules.generateLegalMoves(for: .red, in: board)
        XCTAssertEqual(initialMoves.count, 44)
    }

    func testHorseLegBlocking() {
        // 红马在 (4, 5)，红兵在 (4, 4) 别住上方马腿；(5, 5) 空可向右跳
        let fen = "4k4/9/9/9/4P4/4N4/9/9/9/4K4 w - - 0 1"
        guard let board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }
        let horsePos = BoardPosition(file: 4, rank: 5)
        let targets = Set(XiangqiRules.legalMoves(from: horsePos, in: board).map(\.to))

        // 上方两步 (3,3) 与 (5,3) 被 (4,4) 别马腿，必须不可达
        XCTAssertFalse(targets.contains(BoardPosition(file: 3, rank: 3)))
        XCTAssertFalse(targets.contains(BoardPosition(file: 5, rank: 3)))
        // 左右及下方未被别马腿，必须可达
        XCTAssertTrue(targets.contains(BoardPosition(file: 6, rank: 4)))
        XCTAssertTrue(targets.contains(BoardPosition(file: 6, rank: 6)))
        XCTAssertTrue(targets.contains(BoardPosition(file: 2, rank: 4)))
        XCTAssertTrue(targets.contains(BoardPosition(file: 3, rank: 7)))
    }

    func testElephantEyeBlockingAndNoRiverCross() {
        // 红相在 (4, 5) 河口，不能过河到 rank 3；右下方象眼 (5, 6) 被红兵堵住，左下方 (3, 6) 空；红帅错开到 5 列避免飞将
        let fen = "4k4/9/9/9/9/4B4/5P3/9/9/5K3 w - - 0 1"
        guard let board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }
        let elephantPos = BoardPosition(file: 4, rank: 5)
        let targets = Set(XiangqiRules.legalMoves(from: elephantPos, in: board).map(\.to))

        // 不可过河
        XCTAssertFalse(targets.contains(BoardPosition(file: 2, rank: 3)))
        XCTAssertFalse(targets.contains(BoardPosition(file: 6, rank: 3)))
        // 右下象眼被堵
        XCTAssertFalse(targets.contains(BoardPosition(file: 6, rank: 7)))
        // 左下象眼畅通
        XCTAssertTrue(targets.contains(BoardPosition(file: 2, rank: 7)))
    }

    func testFlyingGeneralRuleForbidsExposure() {
        // 黑将在 (4,0)，红帅在 (4,9)，中间只有一枚红车在 (4,5) 阻隔
        let fen = "4k4/9/9/9/9/4R4/9/9/9/4K4 w - - 0 1"
        guard let board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }
        let rookPos = BoardPosition(file: 4, rank: 5)
        let targets = Set(XiangqiRules.legalMoves(from: rookPos, in: board).map(\.to))

        // 红车不能横向离开第 4 列（否则导致将帅照面飞将）
        XCTAssertFalse(targets.contains(BoardPosition(file: 3, rank: 5)))
        XCTAssertFalse(targets.contains(BoardPosition(file: 5, rank: 5)))
        // 沿第 4 列前后移动是合法的
        XCTAssertTrue(targets.contains(BoardPosition(file: 4, rank: 4)))
        XCTAssertTrue(targets.contains(BoardPosition(file: 4, rank: 6)))
    }

    func testCannonRequiresScreenToCapture() {
        // 红炮在 (1,7)，前方 (1,4) 有一枚黑卒，(1,2) 有一枚黑马，(1,0) 有一枚黑车；红帅在 5 列避免飞将
        let fen = "1r2k4/9/1n7/9/1p7/9/9/1C7/9/5K3 w - - 0 1"
        guard let board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }
        let cannonPos = BoardPosition(file: 1, rank: 7)
        let targets = Set(XiangqiRules.legalMoves(from: cannonPos, in: board).map(\.to))

        // 不能直接吃前面的黑卒 (1,4)
        XCTAssertFalse(targets.contains(BoardPosition(file: 1, rank: 4)))
        // 可以隔着黑卒吃 (1,2) 黑马
        XCTAssertTrue(targets.contains(BoardPosition(file: 1, rank: 2)))
        // 不能跳过两子吃 (1,0) 黑车
        XCTAssertFalse(targets.contains(BoardPosition(file: 1, rank: 0)))
        // 可以走到炮架前空位 (1,5)
        XCTAssertTrue(targets.contains(BoardPosition(file: 1, rank: 5)))
    }

    func testPawnRiverCrossingAndNoBackward() {
        // 红兵 A 在 (2,6) 未过河，红兵 B 在 (6,4) 已过河；红帅在 5 列避免飞将
        let fen = "4k4/9/9/9/6P2/9/2P6/9/9/5K3 w - - 0 1"
        guard let board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }

        let uncrossedTargets = Set(XiangqiRules.legalMoves(from: BoardPosition(file: 2, rank: 6), in: board).map(\.to))
        XCTAssertEqual(uncrossedTargets, [BoardPosition(file: 2, rank: 5)])

        let crossedTargets = Set(XiangqiRules.legalMoves(from: BoardPosition(file: 6, rank: 4), in: board).map(\.to))
        XCTAssertEqual(crossedTargets, [
            BoardPosition(file: 6, rank: 3), // 向前
            BoardPosition(file: 5, rank: 4), // 向左
            BoardPosition(file: 7, rank: 4)  // 向右
        ])
        XCTAssertFalse(crossedTargets.contains(BoardPosition(file: 6, rank: 5))) // 不可后退
    }

    func testCheckmateDetection() {
        // 双车贴将绝杀：黑将在 (4,0)，红车在 (3,0) 将军，红车在 (3,1) 保护 (3,0) 并封锁第 1 行
        let mateFen = "3Rk4/3R5/9/9/9/9/9/9/9/4K4 b - - 0 1"
        guard let mateBoard = XiangqiBoard(fen: mateFen) else {
            return XCTFail("Invalid mate FEN")
        }
        let status = XiangqiRules.evaluateStatus(for: mateBoard)
        if case .finished(let winner, let reason) = status {
            XCTAssertEqual(winner, .red)
            XCTAssertEqual(reason, .checkmate)
        } else {
            XCTFail("Expected red checkmate, got \(status)")
        }
    }

    func testThreefoldRepetitionDraw() {
        var board = XiangqiBoard()
        // 双方反复来回挪车制造 3 次重复局面
        let cycle: [(String, String)] = [
            ("a0a1", "a9a8"),
            ("a1a0", "a8a9"),
            ("a0a1", "a9a8"),
            ("a1a0", "a8a9")
        ]
        for (redUcci, blackUcci) in cycle {
            guard let rm = ChessMove.from(ucci: redUcci),
                  let legalR = XiangqiRules.validateMove(from: rm.from, to: rm.to, in: board) else {
                return XCTFail("Invalid red move \(redUcci)")
            }
            board.makeMove(legalR)
            guard let bm = ChessMove.from(ucci: blackUcci),
                  let legalB = XiangqiRules.validateMove(from: bm.from, to: bm.to, in: board) else {
                return XCTFail("Invalid black move \(blackUcci)")
            }
            board.makeMove(legalB)
        }
        XCTAssertEqual(board.currentPositionRepetitionCount(), 3)
        XCTAssertEqual(XiangqiRules.evaluateStatus(for: board), .finished(winner: nil, reason: .repetitionDraw))
    }

    func testMoveProtocolJSONSerialization() throws {
        var board = XiangqiBoard()
        let move = try XCTUnwrap(ChessMove.from(ucci: "h2e2"))
        let legal = try XCTUnwrap(XiangqiRules.validateMove(from: move.from, to: move.to, in: board))
        board.makeMove(legal)

        let msg = MoveProtocolMessage(
            gameId: "test-room-01",
            moveNumber: 1,
            side: .red,
            move: legal,
            fenAfter: board.toFEN(),
            timestampMs: 1_766_556_000_000
        )
        let json = try msg.toJSONString()
        let decoded = try MoveProtocolMessage.fromJSONString(json)
        XCTAssertEqual(decoded, msg)
        XCTAssertEqual(decoded.from, CoordinatePayload(x: 7, y: 7))
        XCTAssertEqual(decoded.to, CoordinatePayload(x: 4, y: 7))
        XCTAssertEqual(decoded.ucci, "h2e2")
    }

    func testPerpetualCheckIsLossNotDraw() {
        // 红车反复左右将军黑将 3 次，必须判定为「长将违规 · 判负」（黑胜），而非重复局面和棋
        let fen = "4k4/9/9/9/9/3R5/9/9/9/3K5 w - - 0 1"
        guard var board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }
        let moves = [
            "d4e4", "e9f9",
            "e4f4", "f9e9",
            "f4e4", "e9f9",
            "e4f4", "f9e9",
            "f4e4"
        ]
        for ucci in moves {
            guard let m = ChessMove.from(ucci: ucci),
                  let legal = XiangqiRules.validateMove(from: m.from, to: m.to, in: board) else {
                return XCTFail("Invalid move \(ucci)")
            }
            board.makeMove(legal)
        }
        XCTAssertEqual(board.currentPositionRepetitionCount(), 3)
        XCTAssertEqual(
            XiangqiRules.evaluateStatus(for: board),
            .finished(winner: .black, reason: .perpetualCheckLoss)
        )
    }

    func testDeadPositionAndSixtyMoveNaturalLimitDraw() {
        // 仅剩将帅、士象与未过河兵 -> 立即自动判和
        let deadFen = "3aka3/9/4b4/9/9/9/4P4/4B4/9/3AKA3 w - - 0 1"
        guard let deadBoard = XiangqiBoard(fen: deadFen) else {
            return XCTFail("Invalid dead FEN")
        }
        XCTAssertEqual(deadBoard.attackingPieceCount, 0)
        XCTAssertEqual(
            XiangqiRules.evaluateStatus(for: deadBoard),
            .finished(winner: nil, reason: .insufficientMaterialDraw)
        )

        // 连续 60 回合（120 步）无吃子 -> 自然限着自动判和
        let sixtyFen = "4k4/9/9/9/9/4R4/9/9/9/3K5 w - - 120 65"
        guard let sixtyBoard = XiangqiBoard(fen: sixtyFen) else {
            return XCTFail("Invalid sixty-move FEN")
        }
        XCTAssertEqual(
            XiangqiRules.evaluateStatus(for: sixtyBoard),
            .finished(winner: nil, reason: .sixtyMoveDraw)
        )
    }

    func testAIAvoidsPerpetualCheckViolation() async {
        // 红方仅剩单车处于劣势（黑方多车炮在 a9/b9），已经重复将军 2 次；若再走 f4e4 将触发第 3 次长将判负
        let fen = "rc2k4/9/9/9/9/3R5/9/9/9/3K5 w - - 0 1"
        guard var board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }
        let setupMoves = [
            "d4e4", "e9f9",
            "e4f4", "f9e9",
            "f4e4", "e9f9",
            "e4f4", "f9e9"
        ]
        for ucci in setupMoves {
            guard let m = ChessMove.from(ucci: ucci),
                  let legal = XiangqiRules.validateMove(from: m.from, to: m.to, in: board) else {
                return XCTFail("Invalid setup move \(ucci)")
            }
            board.makeMove(legal)
        }

        let ai = XiangqiAI()
        let result = await ai.findBestMove(for: board, difficulty: .medium)
        guard let chosen = result?.move else {
            return XCTFail("AI should find a legal non-perpetual-check move")
        }
        var after = board
        after.makeMove(chosen)
        XCTAssertNotEqual(
            XiangqiRules.evaluateStatus(for: after),
            .finished(winner: .black, reason: .perpetualCheckLoss)
        )
    }
}
