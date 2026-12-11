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
    @Published var targetDistance: Int = 7
    @Published var rollsHistory: [Int] = []
    @Published var customNote: String = "هدف: 6 - 7 - 8"
    
    private var pipController: AVPictureInPictureController?
    private var playerLayer = AVSampleBufferDisplayLayer()
    private var timer: Timer?
    
    override init() {
        super.init()
        setupAudioSession()
        setupPiP()
    }
    
    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? session.setActive(true)
    }
    
    func getPlayerLayer() -> AVSampleBufferDisplayLayer {
        return playerLayer
    }
    
    private func setupPiP() {
        guard AVPictureInPictureController.isPictureInPictureSupported() else { return }
        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: playerLayer,
            playbackDelegate: self
        )
        pipController = AVPictureInPictureController(contentSource: contentSource)
        pipController?.delegate = self
        pipController?.canStartPictureInPictureAutomaticallyFromInline = true
        startRenderingFrames()
    }
    
    func togglePiP() {
        guard let pip = pipController else { return }
        if pip.isPictureInPictureActive {
            pip.stopPictureInPicture()
        } else {
            renderCurrentFrame()
            pip.startPictureInPicture()
        }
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
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.renderCurrentFrame()
        }
    }
    
    func renderCurrentFrame() {
        let size = CGSize(width: 480, height: 220)
        UIGraphicsBeginImageContextWithOptions(size, true, 1.0)
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        UIColor(red: 0.08, green: 0.10, blue: 0.15, alpha: 1.0).setFill()
        context.fill(CGRect(origin: .zero, size: size))
        
        UIColor(red: 0.18, green: 0.75, blue: 0.45, alpha: 1.0).setFill()
        context.fill(CGRect(x: 0, y: 0, width: size.width, height: 8))
        
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 32),
            .foregroundColor: UIColor.systemGreen
        ]
        let title = "MGF  |  المسافة: \(targetDistance)" as NSString
        title.draw(at: CGPoint(x: 24, y: 24), withAttributes: titleAttrs)
        
        let noteAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 26, weight: .semibold),
            .foregroundColor: UIColor.white
        ]
        (customNote as NSString).draw(at: CGPoint(x: 24, y: 78), withAttributes: noteAttrs)
        
        let historyText = rollsHistory.isEmpty ? "الرميات: لا يوجد بعد" : "الرميات: " + rollsHistory.map { String($0) }.joined(separator: " - ")
        let histAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 24),
            .foregroundColor: UIColor.systemYellow
        ]
        (historyText as NSString).draw(at: CGPoint(x: 24, y: 138), withAttributes: histAttrs)
        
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
        
        CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32ARGB, attrs, &pixelBuffer)
        guard let buffer = pixelBuffer else { return nil }
        
        CVPixelBufferLockBaseAddress(buffer, [])
        let pxdata = CVPixelBufferGetBaseAddress(buffer)
        let rgbColorSpace = CGColorSpaceCreateDeviceRGB()
        if let context = CGContext(
            data: pxdata,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: rgbColorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) {
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        
        var formatDesc: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buffer, formatDescriptionOut: &formatDesc)
        guard let format = formatDesc else { return nil }
        
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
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
        return sampleBuffer
    }
    
    func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        DispatchQueue.main.async { self.isPiPActive = true }
    }
    
    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        DispatchQueue.main.async { self.isPiPActive = false }
    }
}

extension PiPManager: AVPictureInPictureSampleBufferPlaybackDelegate {
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, setPlaying playing: Bool) {}
    func pictureInPictureControllerTimeRangeForPlayback(_ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange {
        return CMTimeRange(start: .zero, duration: .positiveInfinity)
    }
    func pictureInPictureControllerIsPlaybackPaused(_ pictureInPictureController: AVPictureInPictureController) -> Bool {
        return false
    }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, skipByInterval skipInterval: CMTime, completion completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}

struct PiPLayerView: UIViewRepresentable {
    let layer: AVSampleBufferDisplayLayer
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        layer.frame = CGRect(x: 0, y: 0, width: 320, height: 146)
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
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.green.opacity(0.5), lineWidth: 1.5))
                    
                    Button(action: { pip.togglePiP() }) {
                        Label(
                            pip.isPiPActive ? "إيقاف النافذة العائمة" : "تشغيل فوق Monopoly GO!",
                            systemImage: pip.isPiPActive ? "pip.exit" : "pip.enter"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(pip.isPiPActive ? Color.red : Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("المسافة إلى الهدف (خطوات): \(pip.targetDistance)")
                            .font(.headline)
                        Stepper("تعديل المسافة", value: $pip.targetDistance, in: 1...40)
                            .onChange(of: pip.targetDistance) { _ in pip.renderCurrentFrame() }
                        
                        TextField("ملاحظة سريعة تظهر بالنافذة", text: $pip.customNote)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .onChange(of: pip.customNote) { _ in pip.renderCurrentFrame() }
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                    
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("تسجيل رمية النرد")
                                .font(.headline)
                            Spacer()
                            Button("مسح") { pip.resetRolls() }
                                .foregroundColor(.red)
                        }
                        
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
                            ForEach(2...12, id: \.self) { num in
                                Button("\(num)") {
                                    pip.addRoll(num)
                                }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(num == 6 || num == 7 || num == 8 ? Color.green.opacity(0.25) : Color.blue.opacity(0.15))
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
