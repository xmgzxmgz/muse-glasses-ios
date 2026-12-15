import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var audio = AudioManager()
    @StateObject private var scanner = BLEScanner()
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            List {
                Section("眼鏡音訊") {
                    HStack {
                        Image(systemName: audio.glassesOnRoute ? "checkmark.circle.fill" : "exclamationmark.circle")
                            .foregroundStyle(audio.glassesOnRoute ? .green : .orange)
                        Text(audio.glassesOnRoute ? "眼鏡已在音訊路徑上" : "還沒偵測到眼鏡")
                    }
                    Text(audio.routeDescription)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("重新檢查音訊路徑") {
                        audio.configureSession()
                    }
                }

                Section("跟 Muse 說話（語音筆記）") {
                    if audio.isRecording {
                        Button(role: .destructive) {
                            audio.stopRecording()
                        } label: {
                            Label("停止錄音", systemImage: "stop.circle.fill")
                        }
                    } else {
                        Button {
                            audio.startRecording()
                        } label: {
                            Label("開始錄音", systemImage: "mic.circle.fill")
                        }
                    }

                    if audio.lastRecordingURL != nil && !audio.isRecording {
                        Button {
                            audio.isPlaying ? audio.stopPlayback() : audio.playLastRecording()
                        } label: {
                            Label(audio.isPlaying ? "停止播放" : "播放確認（走眼鏡喇叭）",
                                  systemImage: audio.isPlaying ? "stop.fill" : "play.fill")
                        }
                        Button {
                            showShareSheet = true
                        } label: {
                            Label("分享到 Muse", systemImage: "square.and.arrow.up")
                        }
                    }

                    if !audio.statusMessage.isEmpty {
                        Text(audio.statusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("BLE 協議探測") {
                    Text(scanner.bluetoothState)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if scanner.isScanning {
                        Button(role: .destructive) { scanner.stopScan() } label: {
                            Label("停止掃描", systemImage: "stop.fill")
                        }
                    } else {
                        Button { scanner.startScan() } label: {
                            Label("掃描附近 BLE 裝置", systemImage: "antenna.radiowaves.left.and.right")
                        }
                    }

                    ForEach(scanner.devices) { device in
                        Button {
                            scanner.inspect(device)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(device.name)
                                Text("RSSI \(device.rssi) dBm"
                                     + (device.advertisedServices.isEmpty
                                        ? ""
                                        : "｜服務：\(device.advertisedServices.joined(separator: ", "))"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if !scanner.log.isEmpty {
                        Button {
                            UIPasteboard.general.string = scanner.log
                        } label: {
                            Label("複製 log 給 Muse", systemImage: "doc.on.doc")
                        }
                        Text(scanner.log)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("Muse 眼鏡")
            .onAppear { audio.configureSession() }
            .sheet(isPresented: $showShareSheet) {
                if let url = audio.lastRecordingURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
