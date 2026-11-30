//
//  RevealRubberBand.swift
//  MessagingUI
//

import Foundation

/// Applies a bounded resistance curve after a value passes either limit.
/// The curve is linear within the range and approaches `bandLength` points of
/// additional travel asymptotically outside it.
func revealRubberBandedValue(
  _ value: Double,
  minimum: Double,
  maximum: Double,
  bandLength: Double
) -> Double {
  guard value.isFinite, minimum.isFinite, maximum.isFinite,
        bandLength.isFinite, minimum <= maximum else {
    return minimum.isFinite ? minimum : 0
  }

  guard bandLength > 0, minimum != maximum else {
    return min(max(value, minimum), maximum)
  }

  if value < minimum {
    return minimum - revealRubberBandDistance(minimum - value, bandLength: bandLength)
  }
  if value > maximum {
    return maximum + revealRubberBandDistance(value - maximum, bandLength: bandLength)
  }
  return value
}

private func revealRubberBandDistance(_ distance: Double, bandLength: Double) -> Double {
  let normalizedDistance = distance / bandLength
  return bandLength * (1 - 1 / (normalizedDistance * 0.55 + 1))
}
