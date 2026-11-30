// Video frame -> still image -> pose landmarks (Apple Vision, on device) -> graded checkpoints.

import AVFoundation
import UIKit
import Vision

enum FrameAnalyzer {
    /// Longest side of the extracted frame, in pixels.
    static let maxSide: CGFloat = 1280

    /// Exact (frame-accurate) still image from the video, upright.
    static func image(videoURL: URL, time: Double, maxSide: CGFloat = maxSide) async throws -> CGImage {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: videoURL))
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: maxSide, height: maxSide)
        let (cgImage, _) = try await generator.image(at: CMTime(seconds: max(0, time), preferredTimescale: 600))
        return cgImage
    }

    /// Detects the athlete's pose in one frame. Runs Vision off the main thread, on device.
    /// `hint` is where the athlete is expected (their tapped blocks, or their set position).
    static func analyze(videoURL: URL, time: Double, kind: FrameKind, adjusted: Bool,
                        hint: SubjectPoint? = nil) async throws -> (RepFrame, UIImage) {
        let cgImage = try await image(videoURL: videoURL, time: time)
        let pose = try await detectPose(in: cgImage, hint: hint)
        let frame = RepFrame(kind: kind, time: time, width: Double(cgImage.width), height: Double(cgImage.height),
                             pose: pose, adjusted: adjusted)
        return (frame, UIImage(cgImage: cgImage))
    }

    static func detectPose(in image: CGImage, hint: SubjectPoint? = nil) async throws -> Pose? {
        do {
            return try await Task.detached(priority: .userInitiated) {
                try PoseDetector.detect(in: image, hint: hint)
            }.value
        } catch let error as NSError where error.domain == VNErrorDomain && error.code == VNErrorCode.internalError.rawValue
                    && error.localizedDescription.contains("Unable to setup request") {
            // Vision can't load the body-pose model here (the Simulator never can).
            throw AnalysisError.poseDetectionUnavailable
        }
    }
}

enum AnalysisError: LocalizedError {
    case poseDetectionUnavailable
    var errorDescription: String? {
        switch self {
        case .poseDetectionUnavailable:
            "Pose detection isn't available on this device, so the frames can't be checked. Your video is saved; open it on an iPhone to analyse it."
        }
    }
}

enum PoseDetector {
    private static let visionNames: [Joint: VNHumanBodyPoseObservation.JointName] = [
        .nose: .nose, .neck: .neck,
        .leftShoulder: .leftShoulder, .rightShoulder: .rightShoulder,
        .leftElbow: .leftElbow, .rightElbow: .rightElbow,
        .leftWrist: .leftWrist, .rightWrist: .rightWrist,
        .root: .root,
        .leftHip: .leftHip, .rightHip: .rightHip,
        .leftKnee: .leftKnee, .rightKnee: .rightKnee,
        .leftAnkle: .leftAnkle, .rightAnkle: .rightAnkle,
    ]

    /// Detects the athlete in an upright image. Returns nil when nobody is found.
    static func detect(in image: CGImage, hint: SubjectPoint? = nil) throws -> Pose? {
        let request = VNDetectHumanBodyPoseRequest()
        try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])

        let candidates: [Pose] = (request.results ?? []).compactMap { observation in
            guard let points = try? observation.recognizedPoints(.all) else { return nil }
            var pose: Pose = [:]
            for (joint, name) in visionNames {
                guard let point = points[name], point.confidence > 0 else { continue }
                // Vision uses a bottom-left origin; flip to top-left like the image.
                pose[joint] = Landmark(x: point.location.x, y: 1 - point.location.y, confidence: Double(point.confidence))
            }
            return pose.isEmpty ? nil : pose
        }
        return SubjectPicker.pick(candidates, hint: hint)
    }
}

/// Chooses the athlete when several people are in the frame. Testers' reps failed when someone
/// walked behind the sprinter and the detector locked onto the walker, which is common on a
/// busy track. The athlete in the blocks is set up 3–5 m from the phone, so they are almost
/// always the largest well-seen person; a tapped point (or the set-position pose, for the
/// clearance frame) beats size.
enum SubjectPicker {
    /// Fewest clearly seen joints for a candidate to count as a person.
    static let minJoints = 5
    /// How far outside a person's outline a hint may fall and still pick them (fraction of the frame).
    static let hintMargin = 0.06
    /// A hint further than this from everyone is ignored, and size decides.
    static let hintReach = 0.25

    static func pick(_ candidates: [Pose], hint: SubjectPoint?) -> Pose? {
        let people = candidates.compactMap { pose -> (pose: Pose, box: CGRect, size: Double)? in
            guard let box = pose.outline else { return nil }
            let seen = pose.values.filter { $0.confidence >= Scoring.minConfidence }
            let meanConfidence = seen.map(\.confidence).reduce(0, +) / Double(max(1, seen.count))
            return (pose, box, Double(box.width * box.height) * meanConfidence)
        }
        guard !people.isEmpty else {
            // Nobody clearly seen: fall back to the candidate with the most total confidence.
            return candidates.max { total($0) < total($1) }
        }
        if let hint {
            let p = CGPoint(x: hint.x, y: hint.y)
            let containing = people.filter { $0.box.insetBy(dx: -hintMargin, dy: -hintMargin).contains(p) }
            if let best = containing.max(by: { $0.size < $1.size }) { return best.pose }
            let nearest = people.min { distance(p, $0.box) < distance(p, $1.box) }!
            if distance(p, nearest.box) <= hintReach { return nearest.pose }
        }
        return people.max { $0.size < $1.size }!.pose
    }

    private static func total(_ pose: Pose) -> Double { pose.values.reduce(0) { $0 + $1.confidence } }

    private static func distance(_ p: CGPoint, _ r: CGRect) -> Double {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return Double(hypot(dx, dy))
    }
}

extension Dictionary where Key == Joint, Value == Landmark {
    /// Bounding box of the clearly seen joints (normalized), nil if too few were seen.
    var outline: CGRect? {
        let seen = values.filter { $0.confidence >= Scoring.minConfidence }
        guard seen.count >= SubjectPicker.minJoints else { return nil }
        let xs = seen.map(\.x), ys = seen.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }

    /// Middle of the person, used to keep following the same athlete from one frame to the next.
    var center: SubjectPoint? {
        guard let box = outline else { return nil }
        return SubjectPoint(x: Double(box.midX), y: Double(box.midY))
    }
}
