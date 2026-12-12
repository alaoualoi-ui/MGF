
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
    @Published var statusMessage = "جاري تجهيز النافذة..."
    @Published var targetDistance: Int = 7
    @Published var rollsHistory: [Int] = []
    @Published var customNote: String = "هدف: 6 - 7 - 8"

    private var pipController: AVPictureInPictureController?
    private var playerLayer = AVSampleBufferDisplayLayer()
    private var timer: Timer?
    private var pipObservation: NSKeyValueObservation?

    override init() {
        super.init()
        setupAudioSession()
        setupPiP()
    }

    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()

        do {
            try session.setCategory(
                .playback,
                mode: .moviePlayback,
                options: [.mixWithOthers]
            )
            try session.setActive(true)
        } catch {
            statusMessage = "خطأ بالصوت: \(error.localizedDescription)"
        }
    }

    func getPlayerLayer() -> AVSampleBufferDisplayLayer {
        return playerLayer
    }

    private func setupPiP() {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            statusMessage = "الجهاز لا يدعم PiP"
            return
        }

        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: playerLayer,
            playbackDelegate: self
        )

        guard let controller = AVPictureInPictureController(
            contentSource: contentSource
        ) else {
            statusMessage = "تعذر إنشاء نافذة PiP"
            return
        }

        pipController = controller
        controller.delegate = self
        controller.canStartPictureInPictureAutomaticallyFromInline = true

        pipObservation = controller.observe(
            \.isPictureInPicturePossible,
            options: [.initial, .new]
        ) { [weak self] controller, _ in
            DispatchQueue.main.async {
                self?.canStartPiP = controller.isPictureInPicturePossible

                if controller.isPictureInPicturePossible {
                    self?.statusMessage = "النافذة جاهزة للتشغيل"
                } else {
                    self?.statusMessage = "جاري تجهيز PiP..."
                }
            }
        }

        startRenderingFrames()
    }

    func togglePiP() {
        guard let pip = pipController else {
            statusMessage = "تعذر إنشاء PiP"
            return
        }

        if pip.isPictureInPictureActive {
            pip.stopPictureInPicture()
            return
        }

        guard pip.isPictureInPicturePossible else {
            statusMessage = "النافذة غير جاهزة، انتظر قليلاً"
            return
        }

        renderCurrentFrame()
        pip.startPictureInPicture()
        statusMessage = "تم إرسال طلب تشغيل النافذة"
    }

    func addRoll(_ num: Int) {
        rollsHistory.append(num)

        if rollsHistory.count > 8 {
            rollsHistory.removeFirst()
        }

        renderCurrentFrame()
    }

    func resetRolls() {
        rollsHistory.removeAll()
        renderCurrentFrame()
    }

    private func startRenderingFrames() {
        timer?.invalidate()

        timer = Timer.scheduledTimer(
            withTimeInterval: 1.0,
            repeats: true
        ) { [weak self] _ in
            self?.renderCurrentFrame()
        }

        renderCurrentFrame()
    }

    func renderCurrentFrame() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.renderCurrentFrame()
            }
            return
        }

        let size = CGSize(width: 480, height: 220)

        UIGraphicsBeginImageContextWithOptions(size, true, 1.0)

        guard let context = UIGraphicsGetCurrentContext() else {
            UIGraphicsEndImageContext()
            return
        }

        UIColor(
            red: 0.08,
            green: 0.10,
            blue: 0.15,
            alpha: 1.0
        ).setFill()

        context.fill(CGRect(origin: .zero, size: size))

        UIColor(
            red: 0.18,
            green: 0.75,
            blue: 0.45,
            alpha: 1.0
        ).setFill()

        context.fill(
            CGRect(x: 0, y: 0, width: size.width, height: 8)
        )

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 32),
            .foregroundColor: UIColor.systemGreen
        ]

        let title = "MGF  |  المسافة: \(targetDistance)" as NSString
        title.draw(
            at: CGPoint(x: 24, y: 24),
            withAttributes: titleAttrs
        )

        let noteAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 26, weight: .semibold),
            .foregroundColor: UIColor.white
        ]

        (customNote as NSString).draw(
            at: CGPoint(x: 24, y: 78),
            withAttributes: noteAttrs
        )

        let historyText = rollsHistory.isEmpty
            ? "الرميات: لا يوجد بعد"
            : "الرميات: " + rollsHistory.map { String($0) }
                .joined(separator: " - ")

        let histAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 24),
            .foregroundColor: UIColor.systemYellow
        ]

        (historyText as NSString).draw(
            at: CGPoint(x: 24, y: 138),
            withAttributes: histAttrs
        )

        guard let image = UIGraphicsGetImageFromCurrentImageContext(),
              let cgImage = image.cgImage else {
            UIGraphicsEndImageContext()
            return
        }

        UIGraphicsEndImageContext()

        if let sampleBuffer = createSampleBuffer(from: cgImage) {
            if playerLayer.status == .failed {
                playerLayer.flush()
            }

            playerLayer.enqueue(sampleBuffer)
        }
    }

    private func createSampleBuffer(from cgImage: CGImage) -> CMSampleBuffer? {
        let width = cgImage.width
        let height = cgImage.height

        var pixelBuffer: CVPixelBuffer?

        let attrs = [
            kCVPixelBufferCGImageCompatibilityKey: kCFBooleanTrue,
            kCVPixelBufferCGBitmapContextCompatibilityKey: kCFBooleanTrue
        ] as CFDictionary

        let result = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32ARGB,
            attrs,
            &pixelBuffer
        )

        guard result == kCVReturnSuccess,
              let buffer = pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(buffer, [])

        defer {
            CVPixelBufferUnlockBaseAddress(buffer, [])
        }

        guard let pxdata = CVPixelBufferGetBaseAddress(buffer) else {
            return nil
        }

        let rgbColorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: pxdata,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: rgbColorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) else {
            return nil
        }

        context.draw(
            cgImage,
            in: CGRect(x: 0, y: 0, width: width, height: height)
        )

        var formatDesc: CMVideoFormatDescription?

        let formatResult = CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: buffer,
            formatDescriptionOut: &formatDesc
        )

        guard formatResult == noErr,
              let format = formatDesc else {
            return nil
        }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: CMClockGetTime(
                CMClockGetHostTimeClock()
            ),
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

        guard sampleResult == noErr else {
            return nil
        }

        return sampleBuffer
    }

    func pictureInPictureControllerDidStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        DispatchQueue.main.async {
            self.isPiPActive = true
            self.statusMessage = "النافذة العائمة تعمل"
        }
    }

    func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        DispatchQueue.main.async {
            self.isPiPActive = false
            self.statusMessage = "تم إيقاف النافذة العائمة"
        }
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        DispatchQueue.main.async {
            self.isPiPActive = false
            self.statusMessage = "فشل التشغيل: \(error.localizedDescription)"
        }
    }
}

extension PiPManager: AVPictureInPictureSampleBufferPlaybackDelegate {

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        setPlaying playing: Bool
    ) {}

    func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        return CMTimeRange(start: .zero, duration: .positiveInfinity)
    }

    func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        return false
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {}

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}

struct PiPLayerView: UIViewRepresentable {
    let layer: AVSampleBufferDisplayLayer

    func makeUIView(context: Context) -> UIView {
        let view = UIView()

        layer.frame = view.bounds
        layer.videoGravity = .resizeAspect

        view.layer.addSublayer(layer)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        layer.frame = uiView.bounds
    }
}

struct ContentView: View {
    @StateObject private var pip = PiPManager()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 18) {

                    PiPLayerView(layer: pip.getPlayerLayer())
                        .frame(height: 150)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(
                                    Color.green.opacity(0.5),
                                    lineWidth: 1.5
                                )
                        )

                    Button(action: {
                        pip.togglePiP()
                    }) {
                        Label(
                            pip.isPiPActive
                                ? "إيقاف النافذة العائمة"
                                : "تشغيل فوق Monopoly GO!",
                            systemImage: pip.isPiPActive
                                ? "pip.exit"
                                : "pip.enter"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            pip.isPiPActive ? Color.red : Color.green
                        )
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }

                    Text(pip.statusMessage)
                        .font(.footnote)
                        .foregroundColor(
                            pip.canStartPiP ? .green : .orange
                        )
                        .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("المسافة إلى الهدف (خطوات): \(pip.targetDistance)")
                            .font(.headline)

                        Stepper(
                            "تعديل المسافة",
                            value: $pip.targetDistance,
                            in: 1...40
                        )
                        .onChange(of: pip.targetDistance) { _ in
                            pip.renderCurrentFrame()
                        }

                        TextField(
                            "ملاحظة سريعة تظهر بالنافذة",
                            text: $pip.customNote
                        )
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .onChange(of: pip.customNote) { _ in
                            pip.renderCurrentFrame()
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("تسجيل رمية النرد")
                                .font(.headline)

                            Spacer()

                            Button("مسح") {
                                pip.resetRolls()
                            }
                            .foregroundColor(.red)
                        }

                        LazyVGrid(
                            columns: Array(
                                repeating: GridItem(.flexible()),
                                count: 6
                            ),
                            spacing: 8
                        ) {
                            ForEach(2...12, id: \.self) { num in
                                Button("\(num)") {
                                    pip.addRoll(num)
                                }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    num == 6 || num == 7 || num == 8
                                        ? Color.green.opacity(0.25)
                                        : Color.blue.opacity(0.15)
                                )
                                .cornerRadius(8)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                }
                .padding()
            }
            .navigationTitle("MGF Helper")
        }
    }
}
