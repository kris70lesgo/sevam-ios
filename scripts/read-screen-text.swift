import AppKit
import Vision

guard CommandLine.arguments.count > 1 else {
    FileHandle.standardError.write(Data("Usage: swift scripts/read-screen-text.swift screenshot.png ...\n".utf8))
    exit(1)
}

for path in CommandLine.arguments.dropFirst() {
    guard let image = NSImage(contentsOfFile: path) else {
        FileHandle.standardError.write(Data("Cannot read image: \(path)\n".utf8))
        exit(1)
    }
    var rect = CGRect(origin: .zero, size: image.size)
    guard let cgImage = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
        FileHandle.standardError.write(Data("Cannot decode image: \(path)\n".utf8))
        exit(1)
    }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    try VNImageRequestHandler(cgImage: cgImage).perform([request])
    print("\n\(path)")
    for observation in (request.results ?? []).sorted(by: { $0.boundingBox.midY > $1.boundingBox.midY }) {
        if let text = observation.topCandidates(1).first?.string {
            print(String(format: "%.3f %.3f %@", 1 - observation.boundingBox.midY, observation.boundingBox.minX, text))
        }
    }
}
