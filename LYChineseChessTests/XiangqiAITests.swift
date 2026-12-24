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
}
