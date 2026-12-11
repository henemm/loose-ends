import Foundation
@testable import LooseEnds

/// Only for the RED run of #1060: lets the tests compile against today's rule, so they fail on behaviour and not
/// on a missing name. Goes with the implementation.
extension ViewRules.NowTasks {
    var passedIDs: Set<UUID> { [] }
}

extension TaskActions {
    static func moveNow(_ now: ViewRules.NowTasks, from source: IndexSet, to destination: Int, calendar: Calendar) -> Bool {
        moveNow(now.all, anchors: now.anchorIDs, from: source, to: destination, calendar: calendar)
    }
}
