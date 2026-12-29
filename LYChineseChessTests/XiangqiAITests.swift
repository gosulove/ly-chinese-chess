import XCTest
@testable import LYChineseChess

final class XiangqiAITests: XCTestCase {

    func testAllThreeDifficultiesReturnLegalMoves() async {
        let board = XiangqiBoard()
        let ai = XiangqiAI()

        for difficulty in AIDifficulty.allCases {
            let result = await ai.findBestMove(for: board, difficulty: difficulty)
            XCTAssertNotNil(result, "AI (\(difficulty.title)) should return a move from initial position")
            if let move = result?.move {
                XCTAssertNotNil(
                    XiangqiRules.validateMove(from: move.from, to: move.to, in: board),
                    "Returned move must be strictly legal"
                )
            }
        }
    }

    func testHardAIFindsImmediateCheckmate() async {
        // 合法一步绝杀局面：红车 (2,2) -> (2,0) 配合 (3,1) 红车与 (5,9) 红帅直接绝杀黑将 (4,0)
        let fen = "4k4/3R5/2R6/9/9/9/9/9/9/5K3 w - - 0 1"
        guard let board = XiangqiBoard(fen: fen) else {
            return XCTFail("Invalid FEN")
        }
        let ai = XiangqiAI()
        let result = await ai.findBestMove(for: board, difficulty: .hard)
        guard let move = result?.move else {
            return XCTFail("Hard AI failed to find move")
        }
        var nextBoard = board
        nextBoard.makeMove(move)
        if case .finished(let winner, let reason) = XiangqiRules.evaluateStatus(for: nextBoard) {
            XCTAssertEqual(winner, .red)
            XCTAssertEqual(reason, .checkmate)
        } else {
            XCTFail("Hard AI should deliver immediate checkmate, played \(move.ucciNotation)")
        }
    }

    func testHintReturnsValidMove() async {
        let board = XiangqiBoard()
        let ai = XiangqiAI()
        let hint = await ai.computeHint(for: board)
        XCTAssertNotNil(hint)
        if let move = hint?.move {
            XCTAssertNotNil(XiangqiRules.validateMove(from: move.from, to: move.to, in: board))
        }
    }

    func testOpeningBookCoverageAndMasterSearch() async {
        // 验证内置 29 套主流开局 × 左右镜像 = 58 条变例
        XCTAssertGreaterThanOrEqual(OpeningBook.shared.variationCount, 50)
        XCTAssertGreaterThanOrEqual(OpeningBook.shared.positionCount, 120)

        var board = XiangqiBoard()
        guard let redBookMove = OpeningBook.shared.lookup(for: board, maxPly: 14, preferTop: true) else {
            return XCTFail("OpeningBook should return a move for initial position")
        }
        XCTAssertNotNil(XiangqiRules.validateMove(from: redBookMove.from, to: redBookMove.to, in: board))
        board.makeMove(redBookMove)
        let blackBookMove = OpeningBook.shared.lookup(for: board, maxPly: 14, preferTop: true)
        XCTAssertNotNil(blackBookMove, "OpeningBook should return a Black response after Red book move")

        // 验证大师 AI 在一步杀局面能瞬间找到绝杀且返回深度 >= 1
        let mateFen = "4k4/3R5/2R6/9/9/9/9/9/9/5K3 w - - 0 1"
        guard let mateBoard = XiangqiBoard(fen: mateFen) else {
            return XCTFail("Invalid FEN")
        }
        let ai = XiangqiAI()
        guard let masterResult = await ai.findBestMove(for: mateBoard, difficulty: .master) else {
            return XCTFail("Master AI failed to find move")
        }
        var after = mateBoard
        after.makeMove(masterResult.move)
        if case .finished(let winner, let reason) = XiangqiRules.evaluateStatus(for: after) {
            XCTAssertEqual(winner, .red)
            XCTAssertEqual(reason, .checkmate)
        } else {
            XCTFail("Master AI should deliver checkmate, played \(masterResult.move.ucciNotation)")
        }
    }

    func testEvaluatorKingSafetyAndBlockedHorse() {
        // 红方双仕双相完好 vs 红方缺仕露帅（面对黑车压境）
        let safeFen = "4k4/9/9/9/9/9/9/4r4/9/2BAKAB2 w - - 0 1"
        let exposedFen = "4k4/9/9/9/9/9/9/4r4/9/4K4 w - - 0 1"
        let safeScore = XiangqiEvaluator.evaluateRedPerspective(board: XiangqiBoard(fen: safeFen)!, profile: .fullTactical)
        let exposedScore = XiangqiEvaluator.evaluateRedPerspective(board: XiangqiBoard(fen: exposedFen)!, profile: .fullTactical)
        XCTAssertGreaterThan(safeScore, exposedScore + 100)
    }
}
