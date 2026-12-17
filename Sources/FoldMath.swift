import Foundation

/// Finding the fold, as pure arithmetic over a row of column brightnesses.
///
/// Deliberately free of UIKit and Vision so it can be run and checked on its
/// own — see `Tests/FoldMathTests.swift`. `FoldSplitter` does the imaging and
/// hands the numbers here.
enum FoldMath {

    struct Candidate: Equatable {
        /// Index into the column array where the fold appears to be.
        var index: Int
        /// 0–1. How pronounced the dip is against the surrounding paper.
        var confidence: Double
    }

    /// Looks for the fold: a narrow dark valley near the middle of the card.
    ///
    /// Only a band around the centre is searched. A greeting card is folded
    /// in the middle, and widening the search just invites the shadow under
    /// the left edge to win.
    ///
    /// - Parameters:
    ///   - columns: mean brightness per column, left to right, any scale.
    ///   - bandFraction: how far either side of centre to look, as a
    ///     fraction of the width.
    ///   - minimumConfidence: below this we report nothing rather than
    ///     guessing. A wrong split is worse than no split.
    static func valley(
        in columns: [Double],
        bandFraction: Double = 0.15,
        minimumConfidence: Double = 0.18
    ) -> Candidate? {
        guard columns.count >= 16, bandFraction > 0 else { return nil }

        // Single-pixel noise looks exactly like a one-column-wide fold.
        let smoothed = smooth(columns, window: max(3, columns.count / 80))

        let centre = smoothed.count / 2
        let half = max(1, Int(Double(smoothed.count) * bandFraction))
        let lower = max(0, centre - half)
        let upper = min(smoothed.count - 1, centre + half)
        guard lower < upper else { return nil }

        let band = Array(smoothed[lower...upper])
        guard let darkest = band.enumerated().min(by: { $0.element < $1.element }) else { return nil }

        // Median, not mean: the valley we are measuring would drag a mean
        // down and flatter itself.
        let reference = median(of: band)
        guard reference > 0 else { return nil }

        let dip = (reference - darkest.element) / reference
        // A fold shadow runs roughly 10–25% darker than the paper either
        // side, so treat a quarter as thoroughly convincing.
        let confidence = min(1, max(0, dip / 0.25))
        guard confidence >= minimumConfidence else { return nil }

        return Candidate(index: lower + darkest.offset, confidence: confidence)
    }

    /// Centred moving average. Edges shrink the window rather than wrapping.
    static func smooth(_ values: [Double], window: Int) -> [Double] {
        guard window > 1, values.count > window else { return values }
        let half = window / 2
        return values.indices.map { index in
            let lower = max(0, index - half)
            let upper = min(values.count - 1, index + half)
            var total = 0.0
            for position in lower...upper { total += values[position] }
            return total / Double(upper - lower + 1)
        }
    }

    static func median(of values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2)
            ? (sorted[middle - 1] + sorted[middle]) / 2
            : sorted[middle]
    }
}
