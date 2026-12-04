import Foundation
import JalonsSnapshot
import Security

/// Les droits iCloud signés dans l'app en cours.
enum ICloudEntitlements {
    /// Pourquoi l'app ne peut pas toucher à CloudKit ; nil quand ses droits conviennent.
    static func missingReason(read: (String) -> Any? = ICloudEntitlements.signedValue) -> String? {
        "à écrire"
    }

    static func signedValue(_ key: String) -> Any? { nil }
}
