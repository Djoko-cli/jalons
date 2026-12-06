import Foundation

public struct Pied: Sendable, Equatable {
    public var texte: String
    public var avertit: Bool
    public init(texte: String, avertit: Bool) {
        self.texte = texte
        self.avertit = avertit
    }
}
