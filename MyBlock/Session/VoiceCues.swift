// Spoken start commands. Testers found tone-only cues confusing, so MyBlock says
// "On your marks" and "Set" like a starter, then fires the gun.
//
// The lines are rendered once with the iPhone's built-in speech voice into audio files, then
// played like every other cue. Playing from a file keeps the exact timing the start needs:
// the length of "Set" is known, so the random hold still runs from the end of the word.
//
// To use a real recorded voice instead, add `voice-marks.wav`, `voice-set.wav` (and optionally
// `voice-walk.wav`, `voice-complete.wav`, `voice-finished.wav`) to Resources/Audio. Bundled
// files win over the synthesized ones.

import AVFoundation

enum VoiceCues {
    /// Bump to re-render the files after changing a line or the voice settings.
    private static let renderVersion = "v1"

    /// Renders any missing lines and hands the files to the cue player. Safe to call more than once.
    static func prepare(player: CuePlayer = .shared) {
        Task.detached(priority: .utility) {
            var files: [Cue: URL] = [:]
            let voice = preferredVoice()
            let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("VoiceCues", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let voiceTag = (voice?.identifier ?? "default").replacingOccurrences(of: ".", with: "_")

            for cue in Cue.allCases {
                guard let line = cue.spokenLine else { continue }
                if let bundled = Bundle.main.url(forResource: "voice-\(cue.rawValue)", withExtension: "wav") {
                    files[cue] = bundled
                    continue
                }
                let url = folder.appendingPathComponent("\(cue.rawValue)-\(renderVersion)-\(voiceTag).caf")
                if !FileManager.default.fileExists(atPath: url.path) {
                    do {
                        try await SpeechFileRenderer().render(line, cue: cue, voice: voice, to: url)
                    } catch {
                        try? FileManager.default.removeItem(at: url)
                        continue
                    }
                }
                files[cue] = url
            }
            player.installVoice(files)
        }
    }

    /// The clearest installed English voice: premium, then enhanced, then the default, never a novelty voice.
    private static func preferredVoice() -> AVSpeechSynthesisVoice? {
        let english = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.hasPrefix("en") && !$0.voiceTraits.contains(.isNoveltyVoice)
                && !$0.voiceTraits.contains(.isPersonalVoice)
        }
        func rank(_ v: AVSpeechSynthesisVoice) -> Int {
            let quality = switch v.quality {
            case .premium: 3
            case .enhanced: 2
            default: 1
            }
            let locale = v.language == "en-US" ? 2 : (v.language == "en-GB" ? 1 : 0)
            return quality * 10 + locale
        }
        return english.max { rank($0) < rank($1) } ?? AVSpeechSynthesisVoice(language: "en-US")
    }
}

extension Cue {
    /// What a starter would say for this cue, or nil for cues that stay as tones.
    var spokenLine: String? {
        switch self {
        case .walk: "Walk to your blocks."
        case .marks: "On your marks."
        case .set: "Set."
        case .complete: "Done. Your feedback is ready."
        case .finished: "All reps done. Your feedback is ready."
        default: nil
        }
    }
}

/// Writes one utterance to an audio file with `AVSpeechSynthesizer.write`.
private final class SpeechFileRenderer: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    private let synthesizer = AVSpeechSynthesizer()
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Error>?
    private var file: AVAudioFile?
    private var failure: Error?

    func render(_ text: String, cue: Cue, voice: AVSpeechSynthesisVoice?, to url: URL) async throws {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        // A starter's delivery: slower and lower for the commands, plain for the status lines.
        let command = cue == .marks || cue == .set
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * (command ? 0.88 : 1.0)
        utterance.pitchMultiplier = command ? 0.9 : 1.0
        utterance.volume = 1
        utterance.preUtteranceDelay = 0
        utterance.postUtteranceDelay = 0
        synthesizer.delegate = self

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            lock.withLock { self.continuation = continuation }
            synthesizer.write(utterance) { [weak self] buffer in
                guard let self, let pcm = buffer as? AVAudioPCMBuffer else { return }
                if pcm.frameLength == 0 {
                    self.complete()
                    return
                }
                self.lock.withLock {
                    do {
                        if self.file == nil {
                            self.file = try AVAudioFile(forWriting: url, settings: pcm.format.settings,
                                                        commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
                        }
                        try self.file?.write(from: pcm)
                    } catch {
                        self.failure = error
                    }
                }
            }
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        complete()
    }

    /// Resumes once, whichever of the empty final buffer or the delegate arrives first.
    private func complete() {
        let (continuation, error, wrote) = lock.withLock { () -> (CheckedContinuation<Void, Error>?, Error?, Bool) in
            let c = self.continuation
            self.continuation = nil
            let wrote = self.file != nil
            self.file = nil // closes the file
            return (c, self.failure, wrote)
        }
        guard let continuation else { return }
        if let error {
            continuation.resume(throwing: error)
        } else if !wrote {
            continuation.resume(throwing: CocoaError(.fileWriteUnknown))
        } else {
            continuation.resume()
        }
    }
}
