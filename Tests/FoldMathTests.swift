import Foundation

// A self-check for the only genuinely novel logic in the app.
//
// Deliberately not XCTest: this needs no Xcode, no simulator and no test
// target. Run it with
//
//   swiftc -O Sources/FoldMath.swift Tests/FoldMathTests.swift -o /tmp/foldtest && /tmp/foldtest
//
// It exits non-zero if the fold detector starts lying.

// MARK: - Synthetic cards

/// A row of column brightnesses standing in for a photographed card:
/// even paper, optionally with a fold shadow dipped into it.
func columns(
    width: Int = 400,
    paper: Double = 200,
    foldAt: Double? = nil,
    depth: Double = 44,
    spread: Double = 3,
    noise: Double = 0,
    seed: UInt64 = 1
) -> [Double] {
    var random = SplitMix(seed: seed)
    let foldIndex = foldAt.map { $0 * Double(width - 1) }

    return (0..<width).map { x in
        var value = paper
        if let foldIndex {
            // Gaussian dip — a crease shadow has soft edges, not a cliff.
            let distance = Double(x) - foldIndex
            value -= depth * exp(-(distance * distance) / (2 * spread * spread))
        }
        if noise > 0 {
            value += (random.nextUnit() * 2 - 1) * noise
        }
        return value
    }
}

/// Small deterministic generator so a failure is always reproducible.
struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func nextUnit() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= (z >> 31)
        return Double(z >> 11) / Double(1 << 53)
    }
}

// MARK: - Checks

@main
enum FoldMathTests {
    static var failures = 0

    static func check(_ passed: Bool, _ what: String) {
        if passed {
            print("  ok    \(what)")
        } else {
            print("  FAIL  \(what)")
            failures += 1
        }
    }

    static func main() {
        print("FoldMath")

        // A clear crease down the middle is what we are built to find.
        if let found = FoldMath.valley(in: columns(foldAt: 0.5)) {
            let position = Double(found.index) / 399
            check(abs(position - 0.5) < 0.02, "centred fold found at \(String(format: "%.3f", position))")
            check(found.confidence > 0.6, "centred fold is confident (\(String(format: "%.2f", found.confidence)))")
        } else {
            check(false, "centred fold found")
            check(false, "centred fold is confident")
        }

        // Flat paper is a card photographed closed, or a spread with no
        // shadow. Guessing here would split someone's card for no reason.
        check(FoldMath.valley(in: columns()) == nil, "flat paper reports no fold")

        // Sensor noise must not read as a crease.
        check(FoldMath.valley(in: columns(noise: 4)) == nil, "noise alone reports no fold")

        // Cards photographed slightly off-square still fold near the middle.
        if let found = FoldMath.valley(in: columns(foldAt: 0.56)) {
            let position = Double(found.index) / 399
            check(abs(position - 0.56) < 0.02, "off-centre fold found at \(String(format: "%.3f", position))")
        } else {
            check(false, "off-centre fold found")
        }

        // A dark edge or a spine-coloured stripe away from the middle is not
        // a fold, and the search band is what stops us chasing it.
        check(FoldMath.valley(in: columns(foldAt: 0.2, depth: 70)) == nil,
              "dark band outside the search band is ignored")

        // A shallow gradient across the card — uneven lighting — is no fold.
        let litFromOneSide = (0..<400).map { 170.0 + Double($0) * 0.1 }
        check(FoldMath.valley(in: litFromOneSide) == nil, "uneven lighting reports no fold")

        // Degenerate input must not trap.
        check(FoldMath.valley(in: []) == nil, "empty input reports no fold")
        check(FoldMath.valley(in: [1, 2, 3]) == nil, "too few columns reports no fold")
        check(FoldMath.valley(in: columns(paper: 0)) == nil, "all-black input reports no fold")

        // A faint crease should still be caught — the case most likely to
        // regress if the threshold gets nudged.
        check(FoldMath.valley(in: columns(foldAt: 0.5, depth: 16)) != nil, "faint fold is still found")

        print("smooth / median")
        check(FoldMath.smooth([1, 2, 3, 4, 5, 6, 7, 8], window: 3).count == 8,
              "smooth preserves length")
        check(FoldMath.smooth([5, 5, 5, 5, 5, 5, 5, 5], window: 3) == [5, 5, 5, 5, 5, 5, 5, 5],
              "smooth leaves a flat line alone")
        check(FoldMath.median(of: [3, 1, 2]) == 2, "median of odd count")
        check(FoldMath.median(of: [4, 1, 2, 3]) == 2.5, "median of even count")
        check(FoldMath.median(of: []) == 0, "median of nothing")

        print("")
        if failures == 0 {
            print("all checks passed")
            exit(0)
        } else {
            print("\(failures) check(s) failed")
            exit(1)
        }
    }
}
