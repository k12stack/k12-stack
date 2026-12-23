import AVFoundation
import SwiftUI
import UIKit

protocol ProbedPlayer: UIView { var playerLayer: AVPlayerLayer? { get } }

/// Scratch only: writes down where the opening and its film are, each time that changes.
@MainActor
enum Probe {
    static let env = ProcessInfo.processInfo.environment
    static let old = env["OLD"] == "1"
    static let slow = Double(env["SLOW"] ?? "0") ?? 0
    static let zero = Date.now
    static let folder = URL.documentsDirectory
    private static var lines = "", last = "", ticker: Ticker?

    static func r(_ f: CGRect) -> String { "\(Int(f.minX.rounded())),\(Int(f.minY.rounded())) \(Int(f.width.rounded()))x\(Int(f.height.rounded()))" }
    static func say(_ words: String) {
        lines += String(format: "%.2f ", Date.now.timeIntervalSince(zero)) + words + "\n"
        FileHandle.standardOutput.write(Data((String(format: "%.2f ", Date.now.timeIntervalSince(zero)) + words + "\n").utf8))
        try? lines.write(to: folder.appending(path: "probe.txt"), atomically: true, encoding: .utf8)
    }
    static func mark() { try? Data().write(to: folder.appending(path: "film-up")) }
    static func begin() {
        guard ticker == nil else { return }
        say("began, old \(old), slow \(slow)")
        ticker = Ticker()
        if env["SIDE"] == "1" {
            for s in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) where s.effectiveGeometry.interfaceOrientation.isPortrait {
                say("asking to turn"); s.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { e in Task { @MainActor in say("turn refused \(e.localizedDescription)") } }
            }
        }
    }
    static func look() {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.windows.first }).first else { return }
        var now = "window \(r(window.bounds))"
        func walk(_ v: UIView) {
            if let p = v as? ProbedPlayer, let l = p.playerLayer {
                now += " film view \(r((v.layer.presentation() ?? v.layer).convert(v.layer.bounds, to: nil)))"
                now += " picture \(r(l.videoRect)) shown \(l.isReadyForDisplay)"
                for s in l.sublayers ?? [] { now += " inner \(r((s.presentation() ?? s).frame))" }
            }
            v.subviews.forEach(walk)
        }
        walk(window)
        if now != last { last = now; say(now) }
    }
    @MainActor final class Ticker: NSObject {
        var link: CADisplayLink?
        override init() { super.init(); link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common) }
        @objc func tick() { Probe.look() }
    }
}
