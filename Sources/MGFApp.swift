
import SwiftUI
import AVKit
import AVFoundation
import Combine

@main
struct MGFApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

class PiPManager: NSObject, ObservableObject, AVPictureInPictureControllerDelegate {
    @Published var isPiPActive = false
    @Published var canStartPiP = false
    @Published var statusMessage = "MGF جاهز"
    @Published var targetDistance = 7
    @Published var rollsHistory: [Int] = []
    @Published var customNote = ""

    private var pipController: AVPictureInPictureController?
    var playerLayer: AVSampleBufferDisplayLayer?
    private var timer: Timer?
    private var pipObservation: NSKeyValueObservation?

    override init() {
        super.init()
        setupAudioSession()
        setupPiP()
    }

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

    private func setupPiP() {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            statusMessage = "الجهاز لا يدعم PiP"
            return
        }

        let layer = AVSampleBufferDisplayLayer()
        layer.videoGravity = .resizeAspect
        playerLayer = layer

        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: layer,
            playbackDelegate: self
        )

        let controller = AVPictureInPictureController(
            contentSource: contentSource
        )

        pipController = controller
        controller.delegate = self
        controller.canStartPictureInPictureAutomaticallyFromInline = true

        pipObservation = controller.observe(
            \.isPictureInPicturePossible,
            options: [.new]
        ) { [weak self] controller, _ in
            DispatchQueue.main.async {
                self?.canStartPiP = controller.isPictureInPicturePossible
            }
        }

        startRenderingFrames()
    }


func togglePiP() {
    guard let controller = pipController else {
        statusMessage = "PiP غير جاهز"
        return
    }

    if controller.isPictureInPictureActive {
        controller.stopPictureInPicture()
        statusMessage = "تم إيقاف النافذة العائمة"
        return
    }

    statusMessage = "جاري تجهيز النافذة العائمة..."

    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
        guard let controller = self.pipController else {
            self.statusMessage = "PiP غير جاهز"
            return
        }

        if controller.isPictureInPicturePossible {
            controller.startPictureInPicture()
        } else {
            self.statusMessage = "مصدر العرض غير جاهز، حاول مرة أخرى"
        }
    }
}

    func addRoll(_ value: Int) {
        rollsHistory.insert(value, at: 0)
        if rollsHistory.count > 20 {
            rollsHistory.removeLast()
        }
    }

    func resetRolls() {
        rollsHistory.removeAll()
    }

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
        guard let layer = playerLayer else { return }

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
            kCVPixelFormatType_32ARGB,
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
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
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

        var formatDescription: CMVideoFormatDescription?

        CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: buffer,
            formatDescriptionOut: &formatDescription
        )

        guard let format = formatDescription else { return }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 2),
            presentationTimeStamp: CMTime(
                seconds: CACurrentMediaTime(),
                preferredTimescale: 600
            ),
            decodeTimeStamp: .invalid
        )

        var sampleBuffer: CMSampleBuffer?

        CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: buffer,
            formatDescription: format,
            sampleTiming: &timing,
            sampleBufferOut: &sampleBuffer
        )

        if let sample = sampleBuffer {
            layer.enqueue(sample)
        }
    }

    private func renderBoardImage() -> UIImage {
        let size = CGSize(width: 600, height: 400)
        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { context in
            UIColor(red: 0.03, green: 0.05, blue: 0.09, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 30),
                .foregroundColor: UIColor.systemBlue
            ]

            "MGF MONOPOLY HELPER".draw(
                at: CGPoint(x: 25, y: 20),
                withAttributes: titleAttributes
            )

            let distanceAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 26),
                .foregroundColor: UIColor.white
            ]

            "Target Distance: \(targetDistance)".draw(
                at: CGPoint(x: 25, y: 90),
                withAttributes: distanceAttributes
            )

            let rollAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22),
                .foregroundColor: UIColor.systemYellow
            ]

            "Dice History: \(rollsHistory.map(String.init).joined(separator: ", "))".draw(
                at: CGPoint(x: 25, y: 150),
                withAttributes: rollAttributes
            )

            let note = customNote.isEmpty ? "MGF Ready" : customNote

            note.draw(
                at: CGPoint(x: 25, y: 230),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 20),
                    .foregroundColor: UIColor.white
                ]
            )

            "SHUAIB IPA © 2026".draw(
                at: CGPoint(x: 25, y: 340),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 16),
                    .foregroundColor: UIColor.lightGray
                ]
            )
        }
    }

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
            self.statusMessage = "فشل تشغيل PiP: \(error.localizedDescription)"
        }
    }

    deinit {
        timer?.invalidate()
        pipObservation?.invalidate()
    }
}

extension PiPManager: AVPictureInPictureSampleBufferPlaybackDelegate {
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
}

struct PiPLayerView: UIViewRepresentable {
    let manager: PiPManager

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear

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

struct ContentView: View {
    @StateObject private var manager = PiPManager()

    var body: some View {
        ZStack {
            Color(red: 0.03, green: 0.05, blue: 0.09)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Text("MGF")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundColor(.blue)

                Text("Monopoly GO Helper")
                    .foregroundColor(.white)

                PiPLayerView(manager: manager)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)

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
                    .cornerRadius(12)
                }

                Text(manager.statusMessage)
                    .foregroundColor(.yellow)

                Stepper(
                    "المسافة: \(manager.targetDistance)",
                    value: $manager.targetDistance,
                    in: 0...100
                )
                .foregroundColor(.white)

                TextField("اكتب ملاحظة", text: $manager.customNote)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 12) {
                    ForEach(1...6, id: \.self) { number in
                        Button("\(number)") {
                            manager.addRoll(number)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.blue.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                }

                Button("مسح سجل النرد") {
                    manager.resetRolls()
                }
                .foregroundColor(.red)

                Spacer()
            }
            .padding()
        }
    }
}
