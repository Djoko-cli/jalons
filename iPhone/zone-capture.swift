import CoreGraphics
import Foundation
import ImageIO
import Vision
// Mesure une zone d'une capture : la première ligne reconnue (Vision) dont le texte, sans espaces ni accents, contient
// l'argument 2 (minuscules, sans accents), élargie à gauche du triangle. Sortie : « orange=N ecart=M » (pixels orange ;
// pixels qui s'écartent du fond, pris au coin haut gauche de la zone) ou « introuvable ».
// Usage : zone-capture <image.png> <fragment>
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let fragment = CommandLine.arguments[2]
guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    print("illisible"); exit(1)
}
let largeur = image.width, hauteur = image.height
var pixels = [UInt8](repeating: 0, count: largeur * hauteur * 4)
let contexte = CGContext(data: &pixels, width: largeur, height: hauteur, bitsPerComponent: 8, bytesPerRow: largeur * 4,
                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
contexte.draw(image, in: CGRect(x: 0, y: 0, width: largeur, height: hauteur))

func normalise(_ s: String) -> String {
    String(s.replacingOccurrences(of: "а", with: "a").replacingOccurrences(of: "с", with: "c").replacingOccurrences(of: "м", with: "m")
        .replacingOccurrences(of: "М", with: "M").replacingOccurrences(of: "А", with: "A").replacingOccurrences(of: "С", with: "C").folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).filter { !$0.isWhitespace })
}
let requete = VNRecognizeTextRequest()
requete.recognitionLevel = .accurate
requete.recognitionLanguages = ["fr-FR"]
requete.usesLanguageCorrection = false
try VNImageRequestHandler(cgImage: image).perform([requete])
guard let ligne = (requete.results ?? []).first(where: { observation in
    observation.topCandidates(1).first.map { normalise($0.string).contains(fragment) } ?? false
}) else { print("introuvable"); exit(0) }

let boite = ligne.boundingBox
let h = boite.height * Double(hauteur)
let x0 = max(0, Int(boite.minX * Double(largeur) - 2.2 * h)), x1 = min(largeur - 1, Int(boite.maxX * Double(largeur)) + 4)
let y0 = max(0, Int((1 - boite.maxY) * Double(hauteur)) - 3), y1 = min(hauteur - 1, Int((1 - boite.minY) * Double(hauteur)) + 3)
func pixel(_ x: Int, _ y: Int) -> (Int, Int, Int) {
    let i = (y * largeur + x) * 4
    return (Int(pixels[i]), Int(pixels[i + 1]), Int(pixels[i + 2]))
}
let fond = pixel(x0, y0)
var orange = 0, ecart = 0
for y in y0...y1 {
    for x in x0...x1 {
        let (r, g, b) = pixel(x, y)
        if r >= 200 && g >= 100 && g <= 200 && b <= 70 { orange += 1 }
        if abs(r - fond.0) + abs(g - fond.1) + abs(b - fond.2) > 90 { ecart += 1 }
    }
}
print("orange=\(orange) ecart=\(ecart)")
