
import SwiftUI
import AVKit
import AVFoundation
import Combine
import UIKit

@main
struct MGFApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

final class PiPManager: NSObject, ObservableObject {
    @Published var isPlaying = false
    @Published var player: AVPlayer?

    func start() {
        guard let url = URL(string:
            "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4"
        ) else { return }

        let newPlayer = AVPlayer(url: url)
        player = newPlayer
        newPlayer.play()
        isPlaying = true
    }

    func stop() {
        player?.pause()
        player = nil
        isPlaying = false
    }
}

struct ContentView: View {
    @StateObject private var pip = PiPManager()

    @State private var distance = ""
    @State private var result = ""
    @State private var showPlayer = false

    private let blue = Color(red: 0.08, green: 0.52, blue: 1)

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.07)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        header

                        statusCard

                        playerCard

                        distanceCard

                        toolsCard

                        Text("MGF © 2026")
                            .font(.caption)
                            .foregroundColor(.gray)
                            .padding(.top, 15)
                    }
                    .padding()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 38))
                .foregroundColor(blue)

            Text("MGF")
                .font(.system(size: 34, weight: .black))
                .foregroundColor(.white)

            Text("SMART GAME ASSISTANT")
                .font(.caption)
                .tracking(3)
                .foregroundColor(blue)
        }
        .padding(.vertical, 20)
    }

    private var statusCard: some View {
        HStack {
            Circle()
                .fill(.green)
                .frame(width: 10, height: 10)

            Text("MGF SYSTEM READY")
                .font(.headline)
                .foregroundColor(.white)

            Spacer()

            Text("ACTIVE")
                .font(.caption.bold())
                .foregroundColor(.green)
        }
        .padding()
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    private var playerCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("PICTURE IN PICTURE")

            if let player = pip.player {
                VideoPlayer(player: player)
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black)
                    .frame(height: 150)
                    .overlay {
                        Image(systemName: "play.rectangle.fill")
                            .font(.system(size: 45))
                            .foregroundColor(blue)
                    }
            }

            HStack {
                Button {
                    pip.start()
                } label: {
                    Label("تشغيل", systemImage: "play.fill")
                }
                .buttonStyle(MGFButtonStyle(color: blue))

                Button {
                    pip.stop()
                } label: {
                    Label("إيقاف", systemImage: "stop.fill")
                }
                .buttonStyle(MGFButtonStyle(color: .red))
            }
        }
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var distanceCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("DISTANCE CALCULATOR")

            TextField("أدخل المسافة بالأمتار", text: $distance)
                .keyboardType(.decimalPad)
                .padding()
                .background(Color.black.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            Button("احسب المسافة") {
                if let value = Double(distance), value >= 0 {
                    result = String(format: "%.2f متر", value)
                } else {
                    result = "أدخل رقماً صحيحاً"
                }
            }
            .buttonStyle(MGFButtonStyle(color: blue))

            if !result.isEmpty {
                Text(result)
                    .foregroundColor(.green)
                    .font(.headline)
            }
        }
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var toolsCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("GAME TOOLS")

            toolRow("مساعد اللعبة", "gamecontroller.fill")
            toolRow("حاسبة النرد", "dice.fill")
            toolRow("معلومات النظام", "cpu.fill")
            toolRow("النافذة العائمة", "pip.fill")
        }
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func toolRow(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(blue)
                .frame(width: 25)

            Text(title)
                .foregroundColor(.white)

            Spacer()

            Image(systemName: "chevron.right")
                .foregroundColor(.gray)
        }
        .padding(.vertical, 8)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.headline.bold())
            .foregroundColor(blue)
    }
}

struct MGFButtonStyle: ButtonStyle {
    var color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(color.opacity(
                configuration.isPressed ? 0.5 : 1
            ))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
