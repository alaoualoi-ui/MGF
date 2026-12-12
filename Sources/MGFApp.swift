
import SwiftUI
import AVKit
import AVFoundation
import Combine
import UIKit
import CoreMedia
import CoreVideo

// MARK: - APP

@main
struct MGFApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

// MARK: - PIP MANAGER

final class PiPManager: NSObject, ObservableObject,
    AVPictureInPictureControllerDelegate,
    AVPictureInPictureSampleBufferPlaybackDelegate {

    @Published var isPiPActive = false
    @Published var canStartPiP = false
    @Published var statusMessage = "MGF جاهز"

    @Published var targetDistance = 7
    @Published var rollsHistory: [Int] = []
    @Published var customNote = ""

    @Published var selectedMultiplier = "x1"

    @Published var showNextRolls = true
    @Published var showRollNumber = false

    let playerLayer = AVSampleBufferDisplayLayer()

    private var pipController: AVPictureInPictureController?
    private var timer: Timer?
    private var pipObservation: NSKeyValueObservation?

    private var pendingPiPStart = false
    private var frameCounter: Int64 = 0

    override init() {
        super.init()

        playerLayer.videoGravity = .resizeAspect

        setupAudioSession()
        setupPiP()
    }

    // MARK: AUDIO

    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(
                .playback,
                mode: .moviePlayback,
                options: [.mixWithOthers]
            )

            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            statusMessage = "خطأ في إعداد الصوت"
        }
    }

    // MARK: PIP SETUP

    private func setupPiP() {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            statusMessage = "الجهاز لا يدعم PiP"
            return
        }

        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: playerLayer,
            playbackDelegate: self
        )

        let controller = AVPictureInPictureController(
            contentSource: source
        )

        controller.delegate = self
        controller.canStartPictureInPictureAutomaticallyFromInline = false

        pipController = controller

        pipObservation = controller.observe(
            \.isPictureInPicturePossible,
            options: [.initial, .new]
        ) { [weak self] controller, _ in

            DispatchQueue.main.async {
                guard let self = self else { return }

                self.canStartPiP = controller.isPictureInPicturePossible
                self.checkPiPReadiness()
            }
        }

        startRenderingFrames()
    }

    // MARK: START / STOP

    func togglePiP() {
        guard let controller = pipController else {
            statusMessage = "PiP غير متاح"
            return
        }

        if controller.isPictureInPictureActive {
            pendingPiPStart = false
            controller.stopPictureInPicture()
            return
        }

        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            statusMessage = "PiP غير مدعوم"
            return
        }

        pendingPiPStart = true
        statusMessage = "جاري تجهيز النافذة..."

        playerLayer.flush()
        renderCurrentFrame()

        checkPiPReadiness()
    }

    private func checkPiPReadiness() {
        guard pendingPiPStart,
              let controller = pipController,
              controller.isPictureInPicturePossible else {
            return
        }

        pendingPiPStart = false
        statusMessage = "جاري تشغيل النافذة..."

        controller.startPictureInPicture()
    }

    // MARK: DICE CALCULATOR

    var estimatedRolls: Int {
        let distance = max(0, targetDistance)
        return Int(ceil(Double(distance) / 6.0))
    }

    func addRoll(_ value: Int) {
        guard (1...6).contains(value) else { return }

        rollsHistory.insert(value, at: 0)

        if rollsHistory.count > 20 {
            rollsHistory.removeLast()
        }

        targetDistance = max(0, targetDistance - value)

        renderCurrentFrame()
    }

    func resetRolls() {
        rollsHistory.removeAll()
        renderCurrentFrame()
    }

    // MARK: FRAME TIMER

    private func startRenderingFrames() {
        timer?.invalidate()

        timer = Timer.scheduledTimer(
            withTimeInterval: 0.5,
            repeats: true
        ) { [weak self] _ in
            self?.renderCurrentFrame()
        }
    }

    // MARK: RENDER FRAME

    private func renderCurrentFrame() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.renderCurrentFrame()
            }
            return
        }

        if playerLayer.status == .failed {
            playerLayer.flush()
        }

        guard playerLayer.isReadyForMoreMediaData else {
            return
        }

        let image = renderBoardImage()

        guard let cgImage = image.cgImage else { return }

        var pixelBuffer: CVPixelBuffer?

        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]

        let result = CVPixelBufferCreate(
            kCFAllocatorDefault,
            cgImage.width,
            cgImage.height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &pixelBuffer
        )

        guard result == kCVReturnSuccess,
              let buffer = pixelBuffer else {
            return
        }

        CVPixelBufferLockBaseAddress(buffer, [])

        defer {
            CVPixelBufferUnlockBaseAddress(buffer, [])
        }

        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: CVPixelBufferGetWidth(buffer),
            height: CVPixelBufferGetHeight(buffer),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo:
                CGImageAlphaInfo.premultipliedFirst.rawValue |
                CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return
        }

        context.draw(
            cgImage,
            in: CGRect(
                x: 0,
                y: 0,
                width: cgImage.width,
                height: cgImage.height
            )
        )

        var format: CMVideoFormatDescription?

        let formatResult = CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: buffer,
            formatDescriptionOut: &format
        )

        guard formatResult == noErr,
              let format = format else {
            return
        }

        frameCounter += 1

        let presentationTime = CMTime(
            value: frameCounter,
            timescale: 2
        )

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 2),
            presentationTimeStamp: presentationTime,
            decodeTimeStamp: .invalid
        )

        var sampleBuffer: CMSampleBuffer?

        let sampleResult = CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: buffer,
            formatDescription: format,
            sampleTiming: &timing,
            sampleBufferOut: &sampleBuffer
        )

        guard sampleResult == noErr,
              let sample = sampleBuffer else {
            return
        }

        playerLayer.enqueue(sample)

        checkPiPReadiness()
    }

    // MARK: DISPLAY IMAGE

    private func renderBoardImage() -> UIImage {
        let size = CGSize(width: 640, height: 360)

        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { context in

            UIColor(
                red: 0.03,
                green: 0.05,
                blue: 0.09,
                alpha: 1
            ).setFill()

            context.fill(CGRect(origin: .zero, size: size))

            let titleStyle: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 32),
                .foregroundColor: UIColor.systemBlue
            ]

            "MGF MONOPOLY HELPER".draw(
                at: CGPoint(x: 25, y: 20),
                withAttributes: titleStyle
            )

            let textStyle: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 25),
                .foregroundColor: UIColor.white
            ]

            "Distance: \(targetDistance)".draw(
                at: CGPoint(x: 25, y: 85),
                withAttributes: textStyle
            )

            "Estimated rolls: \(estimatedRolls)".draw(
                at: CGPoint(x: 25, y: 135),
                withAttributes: textStyle
            )

            "Multiplier: \(selectedMultiplier)".draw(
                at: CGPoint(x: 25, y: 185),
                withAttributes: textStyle
            )

            let history = rollsHistory.prefix(8)
                .map(String.init)
                .joined(separator: ", ")

            "Dice: \(history.isEmpty ? "-" : history)".draw(
                at: CGPoint(x: 25, y: 235),
                withAttributes: textStyle
            )

            let note = customNote.isEmpty ? "MGF Ready" : customNote

            note.draw(
                at: CGPoint(x: 25, y: 285),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 20),
                    .foregroundColor: UIColor.systemCyan
                ]
            )
        }
    }

    // MARK: PIP DELEGATE

    func pictureInPictureControllerDidStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        DispatchQueue.main.async {
            self.isPiPActive = true
            self.statusMessage = "PiP يعمل"
        }
    }

    func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        DispatchQueue.main.async {
            self.isPiPActive = false
            self.statusMessage = "PiP متوقف"
        }
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        DispatchQueue.main.async {
            self.isPiPActive = false
            self.pendingPiPStart = false
            self.statusMessage = "فشل PiP: \(error.localizedDescription)"
        }
    }

    // MARK: PLAYBACK DELEGATE

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        setPlaying playing: Bool
    ) {
    }

    func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        CMTimeRange(
            start: .zero,
            duration: CMTime(seconds: 3600, preferredTimescale: 600)
        )
    }

    func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        false
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion: @escaping () -> Void
    ) {
        completion()
    }

    // MARK: CLEANUP

    deinit {
        timer?.invalidate()
        pipObservation?.invalidate()
    }
}

// MARK: - PIP VIEW

struct PiPLayerView: UIViewRepresentable {

    let manager: PiPManager

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black

        manager.playerLayer.frame = view.bounds
        view.layer.addSublayer(manager.playerLayer)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        manager.playerLayer.frame = uiView.bounds
    }
}

// MARK: - MAIN INTERFACE

struct ContentView: View {

    @StateObject private var manager = PiPManager()

    private let background = Color(
        red: 0.035,
        green: 0.05,
        blue: 0.09
    )

    private let blue = Color(
        red: 0.08,
        green: 0.55,
        blue: 1
    )

    private let multipliers = [
        "x1", "x2", "x3", "x5",
        "x10", "x20", "x50", "x100"
    ]

    var body: some View {
        ZStack {
            background.ignoresSafeArea()

            VStack(spacing: 12) {

                // HEADER

                HStack {
                    VStack(alignment: .leading) {
                        Text("MGF")
                            .font(.system(size: 30, weight: .black))
                            .foregroundColor(blue)

                        Text("MONOPOLY HELPER")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.gray)
                    }

                    Spacer()

                    Circle()
                        .fill(manager.isPiPActive ? .green : .gray)
                        .frame(width: 12, height: 12)

                    Text(manager.isPiPActive ? "ACTIVE" : "READY")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                }
                .padding()

                ScrollView {
                    VStack(spacing: 16) {

                        // MULTIPLIER

                        sectionTitle("DICE MULTIPLIER")

                        LazyVGrid(
                            columns: Array(
                                repeating: GridItem(.flexible()),
                                count: 4
                            ),
                            spacing: 8
                        ) {
                            ForEach(multipliers, id: \.self) { item in
                                Button {
                                    manager.selectedMultiplier = item
                                    manager.renderCurrentFrame()
                                } label: {
                                    Text(item)
                                        .font(.headline.bold())
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(
                                            manager.selectedMultiplier == item
                                            ? blue
                                            : Color.white.opacity(0.10)
                                        )
                                        .cornerRadius(8)
                                }
                            }
                        }

                        // DISTANCE

                        sectionTitle("TARGET DISTANCE")

                        Text("\(manager.targetDistance)")
                            .font(.system(size: 45, weight: .black))
                            .foregroundColor(blue)

                        Slider(
                            value: Binding(
                                get: { Double(manager.targetDistance) },
                                set: {
                                    manager.targetDistance = Int($0)
                                    manager.renderCurrentFrame()
                                }
                            ),
                            in: 0...100,
                            step: 1
                        )
                        .tint(blue)

                        HStack {
                            Text("Estimated rolls")
                                .foregroundColor(.white)

                            Spacer()

                            Text("\(manager.estimatedRolls)")
                                .font(.title2.bold())
                                .foregroundColor(.cyan)
                        }

                        // DICE INPUT

                        sectionTitle("DICE HISTORY")

                        LazyVGrid(
                            columns: Array(
                                repeating: GridItem(.flexible()),
                                count: 3
                            ),
                            spacing: 10
                        ) {
                            ForEach(1...6, id: \.self) { number in
                                Button {
                                    manager.addRoll(number)
                                } label: {
                                    Text("🎲 \(number)")
                                        .font(.title3.bold())
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding()
                                        .background(blue.opacity(0.75))
                                        .cornerRadius(9)
                                }
                            }
                        }

                        Text(
                            manager.rollsHistory.isEmpty
                            ? "No rolls yet"
                            : manager.rollsHistory.map(String.init)
                                .joined(separator: "  •  ")
                        )
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)

                        Button("RESET HISTORY") {
                            manager.resetRolls()
                        }
                        .foregroundColor(.red)
                        .padding(.vertical, 5)

                        // NOTE

                        sectionTitle("CUSTOM NOTE")

                        TextField(
                            "Write a note...",
                            text: $manager.customNote
                        )
                        .padding()
                        .background(Color.white)
                        .cornerRadius(8)
                        .onChange(of: manager.customNote) { _ in
                            manager.renderCurrentFrame()
                        }

                        // PIP

                        sectionTitle("FLOATING WINDOW")

                        PiPLayerView(manager: manager)
                            .frame(height: 130)
                            .background(.black)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(blue, lineWidth: 1)
                            )

                        Button {
                            manager.togglePiP()
                        } label: {
                            HStack {
                                Image(systemName: "pip")
                                Text(
                                    manager.isPiPActive
                                    ? "STOP FLOATING WINDOW"
                                    : "START FLOATING WINDOW"
                                )
                            }
                            .font(.headline.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(blue)
                            .cornerRadius(10)
                        }

                        Text(manager.statusMessage)
                            .font(.footnote)
                            .foregroundColor(.yellow)
                            .multilineTextAlignment(.center)

                        Text("SHUAIB IPA © 2026")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func sectionTitle(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.headline.bold())
                .foregroundColor(blue)

            Spacer()
        }
    }
}
