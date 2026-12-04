import Foundation
import JalonsSnapshot
import Security

/// Les droits iCloud signés dans l'app en cours. Ils se lisent avant tout appel à CloudKit.
enum ICloudEntitlements {
    static let servicesKey = "com.apple.developer.icloud-services"
    static let containersKey = "com.apple.developer.icloud-container-identifiers"
    static let environmentKey = "com.apple.developer.icloud-container-environment"

    /// Pourquoi l'app ne peut pas toucher à CloudKit ; nil quand ses droits conviennent.
    static func missingReason(read: (String) -> Any? = ICloudEntitlements.signedValue) -> String? {
        let services = read(servicesKey)
        let hasService = (services as? String) == "*" || (services as? [String])?.contains("CloudKit") == true
        let hasContainer = (read(containersKey) as? [String])?.contains(CloudSchema.container) == true
        guard hasService, hasContainer else { return "app construite sans profil" }
        guard (read(environmentKey) as? String) == "Production" else { return "environnement iCloud autre que Production" }
        return nil
    }

    /// La valeur signée dans l'app en cours, nil si elle n'y est pas.
    static func signedValue(_ key: String) -> Any? {
        guard let task = SecTaskCreateFromSelf(nil) else { return nil }
        return SecTaskCopyValueForEntitlement(task, key as CFString, nil)
    }
}
