//
//  Announcer.swift
//  Breaks
//
//  Chime, then a recorded natural voice says what comes next.
//  Clips live in Breaks/Sounds (made once with the free Google Chirp 3 HD
//  voice "Zephyr"). No speech engine runs at run time.
//

import AppKit

enum Announcer {
    private static var current: NSSound?

    static func announce(next: BreakTimer.Mode, volume: Double) {
        let (chime, clip): (String, String) = {
            switch next {
            case .shortBreak: return ("Glass", "voice-short-break")
            case .longBreak:  return ("Glass", "voice-long-break")
            case .work:       return ("Hero", "voice-work")
            }
        }()

        if let sound = NSSound(named: NSSound.Name(chime)) {
            sound.volume = Float(volume)
            sound.play()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard let url = Bundle.main.url(forResource: clip, withExtension: "wav"),
                  let voice = NSSound(contentsOf: url, byReference: true) else { return }
            voice.volume = Float(volume)
            current = voice
            voice.play()
        }
    }
}
