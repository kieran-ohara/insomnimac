import Foundation
import IOKit.pwr_mgt
import Testing

@Suite(.serialized) struct PowerAssertionTests {}

struct HeldAssertion {
    let id: IOPMAssertionID
    let type: String
    let timeoutSeconds: Int?
    let timeoutAction: String?
}

func assertionsHeldByThisProcess() -> [HeldAssertion] {
    var byProcess: Unmanaged<CFDictionary>?
    guard IOPMCopyAssertionsByProcess(&byProcess) == kIOReturnSuccess,
          let all = byProcess?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
    else {
        return []
    }
    let mine = all.first { $0.key.int32Value == getpid() }?.value ?? []
    return mine.map {
        HeldAssertion(
            id: ($0["AssertionId"] as? NSNumber)?.uint32Value ?? 0,
            type: $0["AssertType"] as? String ?? "",
            timeoutSeconds: ($0["TimeoutSeconds"] as? NSNumber)?.intValue,
            timeoutAction: $0["TimeoutAction"] as? String
        )
    }
}

func releaseEveryAssertionHeldByThisProcess() {
    for assertion in assertionsHeldByThisProcess() {
        IOPMAssertionRelease(assertion.id)
    }
}
