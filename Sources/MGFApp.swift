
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

class PiPManager: NSObject, ObservableObject,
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
    @Published var godView = false
    @Published var advanceConsole = false

    @Published var stealthMode = false
    @Published var disableAutoRoll = false
    @Published var skipRailRoad = false
    @Published var prisonBreak = false
    @Published var fortuneTeller = false
    @Published var blessedTycoon = false

    var playerLayer: AVSampleBufferDisplayLayer?

    private var pipController: AVPictureInPictureController?
    private var timer: Timer?
    private var pipObservation: NSKeyValueObservation?

    private var pendingPiPStart = false
    private var frameCounter: Int64 = 0

    override init() {
        super.init()

        setupAudioSession()
        setupPiP()
        startRenderingFrames()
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

        guard AVPictureInPictureController
            .isPictureInPictureSupported() else {

            statusMessage = "الجهاز لا يدعم PiP"
            return
        }

        let layer = AVSampleBufferDisplayLayer()

        layer.videoGravity = .resizeAspect
        playerLayer = layer

        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: layer,
            playbackDelegate: self
        )

        let controller = AVPictureInPictureController(
            contentSource: source
        )

        pipController = controller
        controller.delegate = self

        controller.canStartPictureInPictureAutomaticallyFromInline = false

        pipObservation = controller.observe(
            \.isPictureInPicturePossible,
            options: [.initial, .new]
        ) { [weak self] controller, _ in

            DispatchQueue.main.async {
                self?.canStartPiP =
                    controller.isPictureInPicturePossible
            }
        }
    }

    // MARK: START PIP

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

        guard AVPictureInPictureController
            .isPictureInPictureSupported() else {

            statusMessage = "PiP غير مدعوم"
            return
        }

        pendingPiPStart = true
        statusMessage = "جاري تجهيز مصدر العرض..."

        playerLayer?.flush()

        renderCurrentFrame()

        DispatchQueue.main.asyncAfter(
            deadline: .now() + 8
        ) { [weak self] in

            guard let self = self,
                  self.pendingPiPStart else {
                return
            }

            self.pendingPiPStart = false

            if !controller.isPictureInPictureActive {
                self.statusMessage =
                    "مصدر العرض لم يصبح جاهزاً. تحقق من إعدادات PiP."
            }
        }
    }

    private func checkPiPReadiness() {

        guard pendingPiPStart,
              let controller = pipController else {
            return
        }

        guard controller.isPictureInPicturePossible else {
            return
        }

        pendingPiPStart = false
        statusMessage = "جاري تشغيل النافذة..."

        controller.startPictureInPicture()
    }

    // MARK: ROLLS

    func addRoll(_ value: Int) {

        rollsHistory.insert(value, at: 0)

        if rollsHistory.count > 20 {
            rollsHistory.removeLast()
        }

        renderCurrentFrame()
    }

    func resetRolls() {
        rollsHistory.removeAll()
        renderCurrentFrame()
    }

    // MARK: VIDEO FRAMES

    private func startRenderingFrames() {

        timer?.invalidate()

        timer = Timer.scheduledTimer(
            withTimeInterval: 0.5,
            repeats: true
        ) { [weak self] _ in

            self?.renderCurrentFrame()
        }
    }

    private func renderCurrentFrame() {

        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.renderCurrentFrame()
            }
            return
        }

        guard let layer = playerLayer else {
            return
        }

        if layer.status == .failed {
            layer.flush()
        }

        guard layer.isReadyForMoreMediaData else {
            return
        }

        let image = renderBoardImage()

        var pixelBuffer: CVPixelBuffer?

        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]

        let result = CVPixelBufferCreate(
            kCFAllocatorDefault,
            Int(image.size.width),
            Int(image.size.height),
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &pixelBuffer
        )

        guard result == kCVReturnSuccess,
              let buffer = pixelBuffer,
              let cgImage = image.cgImage else {
            return
        }

        CVPixelBufferLockBaseAddress(buffer, [])

        if let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: CVPixelBufferGetWidth(buffer),
            height: CVPixelBufferGetHeight(buffer),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo:
                CGImageAlphaInfo.premultipliedFirst.rawValue |
                CGBitmapInfo.byteOrder32Little.rawValue
        ) {

            context.draw(
                cgImage,
                in: CGRect(
                    x: 0,
                    y: 0,
                    width: image.size.width,
                    height: image.size.height
                )
            )
        }

        CVPixelBufferUnlockBaseAddress(buffer, [])

        var format: CMVideoFormatDescription?

        let formatResult =
            CMVideoFormatDescriptionCreateForImageBuffer(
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
            seconds: CACurrentMediaTime(),
            preferredTimescale: 600
        )

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 2),
            presentationTimeStamp: presentationTime,
            decodeTimeStamp: .invalid
        )

        var sampleBuffer: CMSampleBuffer?

        let sampleResult =
            CMSampleBufferCreateReadyWithImageBuffer(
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

        layer.enqueue(sample)

        checkPiPReadiness()
    }

    // MARK: PIP DISPLAY IMAGE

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

            context.fill(
                CGRect(origin: .zero, size: size)
            )

            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 32),
                .foregroundColor: UIColor.systemBlue
            ]

            "MGF MONOPOLY HELPER".draw(
                at: CGPoint(x: 25, y: 25),
                withAttributes: titleAttributes
            )

            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 23),
                .foregroundColor: UIColor.white
            ]

            "Target Distance: \(targetDistance)".draw(
                at: CGPoint(x: 25, y: 100),
                withAttributes: attributes
            )

            "Multiplier: \(selectedMultiplier)".draw(
                at: CGPoint(x: 25, y: 150),
                withAttributes: attributes
            )

            let history = rollsHistory
                .map(String.init)
                .joined(separator: ", ")

            "Dice History: \(history)".draw(
                at: CGPoint(x: 25, y: 205),
                withAttributes: attributes
            )

            let note = customNote.isEmpty
                ? "MGF Ready"
                : customNote

            note.draw(
                at: CGPoint(x: 25, y: 260),
                withAttributes: attributes
            )

            "SHUAIB IPA © 2026".draw(
                at: CGPoint(x: 25, y: 320),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 17),
                    .foregroundColor: UIColor.lightGray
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
            self.statusMessage =
                "فشل PiP: \(error.localizedDescription)"
        }
    }

    // MARK: CLEANUP

    deinit {
        timer?.invalidate()
        pipObservation?.invalidate()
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
            duration: CMTime(
                seconds: 3600,
                preferredTimescale: 600
            )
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
}

// MARK: - PIP VIEW

struct PiPLayerView: UIViewRepresentable {

    let manager: PiPManager

    func makeUIView(context: Context) -> UIView {

        let view = UIView()
        view.backgroundColor = .black

        if let layer = manager.playerLayer {
            layer.frame = view.bounds
            view.layer.addSublayer(layer)
        }

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {

        manager.playerLayer?.frame = uiView.bounds
    }
}

// MARK: - CUSTOM TOGGLE

struct MGFMenuToggleStyle: ToggleStyle {

    func makeBody(configuration: Configuration) -> some View {

        Button {
            configuration.isOn.toggle()
        } label: {

            HStack(spacing: 12) {

                ZStack {

                    Capsule()
                        .fill(
                            configuration.isOn
                            ? Color.green.opacity(0.6)
                            : Color.white.opacity(0.16)
                        )
                        .frame(width: 48, height: 25)

                    Circle()
                        .fill(
                            configuration.isOn
                            ? Color.green
                            : Color(red: 0.82, green: 0.78, blue: 0.84)
                        )
                        .frame(width: 24, height: 24)
                        .offset(
                            x: configuration.isOn ? 11 : -11
                        )
                }

                configuration.label
                    .foregroundColor(.white)

                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - MAIN INTERFACE

struct ContentView: View {

    @StateObject private var manager = PiPManager()

    private let purple = Color(
        red: 0.34,
        green: 0.32,
        blue: 0.62
    )

    private let panel = Color(
        red: 0.27,
        green: 0.38,
        blue: 0.39
    )

    private let multipliers = [
        "x5", "x3", "x2", "x1",
        "x100", "x50", "x20", "x10"
    ]

    var body: some View {

        ZStack {

            Color(
                red: 0.77,
                green: 0.94,
                blue: 0.86
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {

                // HEADER

                HStack {

                    Text("×")
                        .font(.system(size: 30, weight: .bold))

                    Spacer()

                    Text("Monopoly GO Fun")
                        .font(.system(size: 23, weight: .bold))

                    Spacer()

                    Image(systemName: "gearshape")
                        .font(.system(size: 25))
                }
                .foregroundColor(purple)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)

                Text("Modded by MGF | SHUAIB IPA")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.green)

                // MENU

                ScrollView {

                    VStack(alignment: .leading, spacing: 13) {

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

                                } label: {

                                    Text(item)
                                        .font(
                                            .system(
                                                size: 19,
                                                weight: .bold
                                            )
                                        )
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(
                                            manager.selectedMultiplier == item
                                            ? purple
                                            : Color.black.opacity(0.12)
                                        )
                                        .cornerRadius(5)
                                }
                            }
                        }

                        Divider()

                        Toggle(
                            "Show next rolls",
                            isOn: $manager.showNextRolls
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Toggle(
                            "Show roll number & Jump",
                            isOn: $manager.showRollNumber
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Toggle(
                            "God View",
                            isOn: $manager.godView
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Toggle(
                            "Advance Console",
                            isOn: $manager.advanceConsole
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        // STEALTH MODE

                        Button {

                            manager.stealthMode.toggle()

                            manager.statusMessage =
                                manager.stealthMode
                                ? "وضع العرض مفعل"
                                : "وضع العرض متوقف"

                        } label: {

                            Text(
                                manager.stealthMode
                                ? "Exit Stealth Mode (SM)"
                                : "Enter Stealth Mode (SM)"
                            )
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(purple)
                            .cornerRadius(6)
                        }

                        Text("Speed up with MGF")
                            .foregroundColor(.white)

                        Slider(
                            value: Binding(
                                get: {
                                    Double(manager.targetDistance)
                                },
                                set: {
                                    manager.targetDistance = Int($0)
                                }
                            ),
                            in: 0...100
                        )
                        .tint(.cyan)

                        Toggle(
                            "Disable auto-roll",
                            isOn: $manager.disableAutoRoll
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Text("Stealth Mode (SM) only")
                            .foregroundColor(.white.opacity(0.65))
                            .frame(maxWidth: .infinity)

                        Toggle(
                            "Skip Rail Road (SM only)",
                            isOn: $manager.skipRailRoad
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Toggle(
                            "Prison Break (SM only)",
                            isOn: $manager.prisonBreak
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Toggle(
                            "Fortune Teller (SM only)",
                            isOn: $manager.fortuneTeller
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Toggle(
                            "Blessed Tycoon + 🎲 (SM only)",
                            isOn: $manager.blessedTycoon
                        )
                        .toggleStyle(MGFMenuToggleStyle())

                        Divider()

                        // ROLL HISTORY

                        Text("المسافة: \(manager.targetDistance)")
                            .foregroundColor(.white)

                        HStack(spacing: 8) {

                            ForEach(1...6, id: \.self) { number in

                                Button("\(number)") {
                                    manager.addRoll(number)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(9)
                                .background(purple)
                                .foregroundColor(.white)
                                .cornerRadius(5)
                            }
                        }

                        Text(
                            "سجل النرد: \(manager.rollsHistory.map(String.init).joined(separator: ", "))"
                        )
                        .foregroundColor(.white)

                        Button("مسح سجل النرد") {
                            manager.resetRolls()
                        }
                        .foregroundColor(.white)

                        TextField(
                            "اكتب ملاحظة",
                            text: $manager.customNote
                        )
                        .textFieldStyle(.roundedBorder)

                        Divider()

                        // PIP PREVIEW

                        Text("النافذة العائمة")
                            .foregroundColor(.white)
                            .font(.headline)

                        PiPLayerView(manager: manager)
                            .frame(width: 160, height: 90)
                            .background(Color.black)
                            .cornerRadius(8)

                        Button {

                            manager.togglePiP()

                        } label: {

                            Text(
                                manager.isPiPActive
                                ? "إيقاف النافذة العائمة"
                                : "تشغيل النافذة العائمة"
                            )
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(8)
                        }

                        Text(manager.statusMessage)
                            .font(.footnote)
                            .foregroundColor(.yellow)

                    }
                    .padding(12)
                }
                .background(panel.opacity(0.88))

                // FOOTER

                HStack {

                    Text("Hide")

                    Spacer()

                    Text("SHUAIB IPA")

                }
                .foregroundColor(purple)
                .padding(18)
                .background(
                    Color(
                        red: 0.87,
                        green: 0.96,
                        blue: 0.93
                    )
                )
            }
            .padding(.horizontal, 8)
        }
        .preferredColorScheme(.light)
    }
}
