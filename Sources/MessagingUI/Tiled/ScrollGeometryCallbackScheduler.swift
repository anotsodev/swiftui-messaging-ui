//
//  ScrollGeometryCallbackScheduler.swift
//  MessagingUI
//

import CoreFoundation

/// Defers a scroll-geometry callback until the main run loop is about to wait.
/// Multiple updates in one turn are coalesced to the newest value.
@MainActor
final class ScrollGeometryCallbackScheduler<Value> {

  var handler: ((Value) -> Void)? {
    didSet {
      if handler == nil {
        cancelPendingDelivery()
      }
    }
  }

  private var pendingValue: Value?
  private var observer: CFRunLoopObserver?

  func schedule(_ value: Value) {
    guard handler != nil else { return }
    pendingValue = value
    guard observer == nil else { return }

    let observer = CFRunLoopObserverCreateWithHandler(
      kCFAllocatorDefault,
      CFRunLoopActivity.beforeWaiting.rawValue,
      false,
      0
    ) { [weak self] _, _ in
      MainActor.assumeIsolated {
        self?.deliverPendingValue()
      }
    }

    self.observer = observer
    CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    // A callback may schedule again while the loop is entering its wait
    // phase. Wake it so the newly installed observer is serviced promptly.
    CFRunLoopWakeUp(CFRunLoopGetMain())
  }

  private func deliverPendingValue() {
    guard let observer else { return }
    CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
    self.observer = nil

    // Clear the current value before calling user code. A reentrant schedule
    // then installs a fresh observer for the next run-loop activity.
    guard let value = pendingValue else { return }
    pendingValue = nil
    handler?(value)
  }

  private func cancelPendingDelivery() {
    pendingValue = nil
    guard let observer else { return }
    CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
    self.observer = nil
  }
}
