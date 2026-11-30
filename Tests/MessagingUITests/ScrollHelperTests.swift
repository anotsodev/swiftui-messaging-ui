import CoreFoundation
import Testing
@testable import MessagingUI

struct RevealRubberBandTests {

  @Test
  func preservesValuesWithinBoundsAndAtTheLimits() {
    #expect(revealRubberBandedValue(0, minimum: 0, maximum: 60, bandLength: 60) == 0)
    #expect(revealRubberBandedValue(24, minimum: 0, maximum: 60, bandLength: 60) == 24)
    #expect(revealRubberBandedValue(60, minimum: 0, maximum: 60, bandLength: 60) == 60)
  }

  @Test
  func overscrollMovesMonotonicallyAndRemainsWithinTheBand() {
    let upper = [60.0, 61, 70, 100, 1_000_000].map {
      revealRubberBandedValue($0, minimum: 0, maximum: 60, bandLength: 30)
    }
    let lower = [0.0, -1, -10, -100, -1_000_000].map {
      revealRubberBandedValue($0, minimum: 0, maximum: 60, bandLength: 30)
    }

    #expect(zip(upper, upper.dropFirst()).allSatisfy { $0.0 < $0.1 })
    #expect(zip(lower, lower.dropFirst()).allSatisfy { $0.0 > $0.1 })
    #expect(upper.allSatisfy { $0 >= 60 && $0 < 90 })
    #expect(lower.allSatisfy { $0 <= 0 && $0 > -30 })
  }

  @Test
  func invalidOrZeroDimensionsReturnFiniteClampedValues() {
    #expect(revealRubberBandedValue(75, minimum: 0, maximum: 60, bandLength: 0) == 60)
    #expect(revealRubberBandedValue(75, minimum: 0, maximum: 60, bandLength: -1) == 60)
    #expect(revealRubberBandedValue(75, minimum: 10, maximum: 10, bandLength: 20) == 10)
    #expect(revealRubberBandedValue(75, minimum: 20, maximum: 10, bandLength: 20) == 20)
    #expect(revealRubberBandedValue(.nan, minimum: 0, maximum: 60, bandLength: 20) == 0)
  }
}

@MainActor
struct ScrollGeometryCallbackSchedulerTests {

  @Test
  func coalescesPendingValuesAndDefersDelivery() {
    let scheduler = ScrollGeometryCallbackScheduler<Int>()
    var delivered: [Int] = []
    scheduler.handler = { delivered.append($0) }

    scheduler.schedule(1)
    scheduler.schedule(2)

    #expect(delivered.isEmpty)
    runMainRunLoopTurn()
    #expect(delivered == [2])
  }

  @Test
  func cancellationDropsPendingCallback() {
    let scheduler = ScrollGeometryCallbackScheduler<Int>()
    var delivered: [Int] = []
    scheduler.handler = { delivered.append($0) }
    scheduler.schedule(1)

    scheduler.handler = nil
    runMainRunLoopTurn()

    #expect(delivered.isEmpty)
  }

  @Test
  func cancellationReleasesPendingHandlerCapture() {
    final class Token {}

    let scheduler = ScrollGeometryCallbackScheduler<Int>()
    var token: Token? = Token()
    weak var weakToken = token
    scheduler.handler = { [token] _ in _ = token }
    scheduler.schedule(1)
    token = nil
    #expect(weakToken != nil)

    scheduler.handler = nil

    #expect(weakToken == nil)
  }

  @Test
  func deallocationDropsPendingCallbackAndReleasesCapture() {
    final class Token {}

    var delivered: [Int] = []
    var scheduler: ScrollGeometryCallbackScheduler<Int>? = ScrollGeometryCallbackScheduler()
    var token: Token? = Token()
    weak var weakToken = token
    scheduler?.handler = { [token] value in
      withExtendedLifetime(token) {}
      delivered.append(value)
    }
    scheduler?.schedule(1)
    token = nil
    #expect(weakToken != nil)

    scheduler = nil
    #expect(weakToken == nil)
    runMainRunLoopTurn()
    #expect(delivered.isEmpty)
  }

  @Test
  func reentrantSchedulingRunsOnTheFollowingTurn() {
    let scheduler = ScrollGeometryCallbackScheduler<Int>()
    var delivered: [Int] = []
    scheduler.handler = { value in
      delivered.append(value)
      if value == 1 {
        scheduler.schedule(2)
        CFRunLoopStop(CFRunLoopGetMain())
      }
    }
    scheduler.schedule(1)

    runMainRunLoopTurn()
    #expect(delivered == [1])
    runMainRunLoopTurn()
    #expect(delivered == [1, 2])
  }

  private func runMainRunLoopTurn() {
    CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 0.02, true)
  }
}
