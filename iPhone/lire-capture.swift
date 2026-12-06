import Foundation
import Vision
// Lit le texte d'une capture (Vision, sur le Mac, hors ligne) : une ligne reconnue par ligne de sortie.
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let requete = VNRecognizeTextRequest()
requete.recognitionLevel = .accurate
requete.recognitionLanguages = ["fr-FR"]
requete.usesLanguageCorrection = false
try VNImageRequestHandler(url: url).perform([requete])
for observation in requete.results ?? [] {
    if let texte = observation.topCandidates(1).first?.string { print(texte) }
}
