import Foundation
import JalonsCore
import JalonsSnapshot

/// Le relevé `-releveICloud` : ce que ce Mac publierait, et ce que la zone contient, en comptes et en heures.
enum ICloudSurvey {
    static func report(snapshots: [RoadmapSnapshot], desired: [DesiredRecord], stored: [StoredRecord]?,
                       missingReason: String?, mac: String) -> (instantanes: String, icloud: String) {
        ("", "")
    }

    static func write(to directory: String) async -> Int32 { 1 }
}
