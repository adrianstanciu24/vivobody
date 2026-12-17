//
//  SoundEngine.swift
//  vivobody
//
//  Keeps foreground rest cue loading and playback off the main actor.
//

import AVFoundation

actor SoundEngine {
    static let shared = SoundEngine()
    static let restCue = "sfx-rest-done.caf"

    private var player: AVAudioPlayer?

    func playRestCue() {
        guard let url = Bundle.main.url(forResource: Self.restCue, withExtension: nil) else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient)
            let cue = try AVAudioPlayer(contentsOf: url)
            cue.volume = session.isOtherAudioPlaying ? 0.55 : 1
            player = cue
            cue.play()
        } catch {
            AppDiagnostics.audioFailed(event: "restCue", error: error)
        }
    }
}
