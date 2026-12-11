//
//  Announcer.swift
//  Breaks
//
//  Chime, then a voice says what comes next: work, pause or long pause.
//  Same style as the Mac's hourly time announcement (`say` + system sound).
//

import AppKit

enum Announcer {
    static let voice = "Flo (English (US))"

    static func announce(next: BreakTimer.Mode, volume: Double) {
        let (chime, line): (String, String) = {
            switch next {
            case .shortBreak: return ("Glass", "Pomodoro done. Take a short pause.")
            case .longBreak:  return ("Glass", "Great work. Time for a long pause.")
            case .work:       return ("Hero", "Pause is over. Back to work.")
            }
        }()

        if let sound = NSSound(named: NSSound.Name(chime)) {
            sound.volume = Float(volume)
            sound.play()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            say(line, volume: volume)
        }
    }

    static func say(_ text: String, volume: Double) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        let vol = String(format: "%.2f", max(0.1, min(1, volume)))
        p.arguments = ["-v", voice, "[[volm \(vol)]] \(text)"]
        try? p.run()
    }
}
