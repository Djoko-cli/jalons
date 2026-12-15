import CoreGraphics
import Foundation
import ImageIO
import Vision
// Mesure une zone d'une capture : la première ligne reconnue (Vision) dont le texte, sans espaces ni accents, contient
// l'argument 2 (minuscules, sans accents), élargie à gauche du triangle. Sortie : « orange=N framboise=K ecart=M » (pixels
// orange ; pixels framboise, le rose des étapes avec vous ; pixels qui s'écartent du fond, pris au coin haut gauche de la
// zone), l'écart toujours en dernier (captures.sh le lit par `${mesure##*ecart=}`), ou « introuvable ».
// Témoin : `zone-capture --temoin` classe les couleurs connues (framboises clair, sombre et à contraste accru ; violets,
// oranges, accent, rouge, blanc, noir du système) et sort en erreur au premier écart.
// Usage : zone-capture <image.png> <fragment> [gauche|sous]
//   gauche : la zone à gauche du fragment seul (la boîte du fragment dans la ligne, sans son texte) : là où seul un
//            signe posé devant le texte peut se trouver (le triangle d'une compacte ancienne, hors du « 5/9 » orange).
//   sous   : la zone sous la ligne reconnue (une étiquette), à son aplomb : là où se dessine l'anneau ou le triangle
//            de la minimale, sous l'étiquette « Minimale ».
//   Sans mode : la ligne élargie à gauche, comme avant (l'heure de l'écran verrouillé).
/// Orange : le triangle d'un état ancien, l'orange du système en clair comme en sombre.
func estOrange(_ r: Int, _ g: Int, _ b: Int) -> Bool { r >= 200 && g >= 100 && g <= 200 && b <= 70 }
/// Framboise : #E3367F (clair), #FF5C9D (sombre) et leurs variantes à contraste accru ; ni le violet ni l'orange du système.
func estFramboise(_ r: Int, _ g: Int, _ b: Int) -> Bool { r >= 180 && g <= 150 && b >= 80 && b <= 200 && r - g >= 90 }

if CommandLine.arguments.count == 2 && CommandLine.arguments[1] == "--temoin" {
    let couleurs: [(String, Int, Int, Int, Bool)] = [
        ("framboise clair", 227, 54, 127, true), ("framboise sombre", 255, 92, 157, true),
        ("framboise contraste clair", 194, 31, 102, true), ("framboise contraste sombre", 255, 133, 184, true),
        ("violet clair", 175, 82, 222, false), ("violet sombre", 191, 90, 242, false),
        ("orange clair", 255, 149, 0, false), ("orange sombre", 255, 159, 10, false),
        ("accent", 0, 122, 255, false), ("rouge", 255, 59, 48, false), ("blanc", 255, 255, 255, false), ("noir", 0, 0, 0, false),
    ]
    var ecarts = 0
    for (nom, r, g, b, attendu) in couleurs {
        let lu = estFramboise(r, g, b)
        if lu != attendu { ecarts += 1 }
        print("\(lu == attendu ? "ok" : "KO") \(nom) : framboise=\(lu ? "oui" : "non")")
    }
    exit(ecarts == 0 ? 0 : 1)
}

let url = URL(fileURLWithPath: CommandLine.arguments[1])
let fragment = CommandLine.arguments[2]
let mode = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : ""
guard ["", "gauche", "sous"].contains(mode) else { print("mode inconnu"); exit(1) }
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

var boite = ligne.boundingBox
// En mode « gauche », la boîte du fragment seul dans la ligne : si Vision lit le signe et le texte dans une même ligne,
// la boîte de la ligne commencerait au signe et la zone le laisserait de côté. Le fragment se cherche sans casse ni accents
// (un seul mot : le texte brut garde ses espaces).
if mode == "gauche", let candidat = ligne.topCandidates(1).first, let plage = candidat.string.range(of: fragment, options: [.caseInsensitive, .diacriticInsensitive]),
   let precise = try? candidat.boundingBox(for: plage) {
    boite = precise.boundingBox
}
let h = boite.height * Double(hauteur)
var x0 = max(0, Int(boite.minX * Double(largeur) - 2.2 * h)), x1 = min(largeur - 1, Int(boite.maxX * Double(largeur)) + 4)
var y0 = max(0, Int((1 - boite.maxY) * Double(hauteur)) - 3), y1 = min(hauteur - 1, Int((1 - boite.minY) * Double(hauteur)) + 3)
if mode == "gauche" {
    x0 = max(0, Int(boite.minX * Double(largeur) - 2.2 * h)); x1 = max(x0, Int(boite.minX * Double(largeur)) - 1)
} else if mode == "sous" {
    x0 = max(0, Int(boite.minX * Double(largeur)) - 4); x1 = min(largeur - 1, x0 + Int(6 * h))
    y0 = min(hauteur - 1, Int((1 - boite.minY) * Double(hauteur)) + 4); y1 = min(hauteur - 1, y0 + Int(6 * h))
}
func pixel(_ x: Int, _ y: Int) -> (Int, Int, Int) {
    let i = (y * largeur + x) * 4
    return (Int(pixels[i]), Int(pixels[i + 1]), Int(pixels[i + 2]))
}
let fond = pixel(x0, y0)
var orange = 0, framboise = 0, ecart = 0
for y in y0...y1 {
    for x in x0...x1 {
        let (r, g, b) = pixel(x, y)
        if estOrange(r, g, b) { orange += 1 }
        if estFramboise(r, g, b) { framboise += 1 }
        if abs(r - fond.0) + abs(g - fond.1) + abs(b - fond.2) > 90 { ecart += 1 }
    }
}
print("orange=\(orange) framboise=\(framboise) ecart=\(ecart)")
