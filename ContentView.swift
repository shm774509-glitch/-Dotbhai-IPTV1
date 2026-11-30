import SwiftUI
import AVKit

struct ContentView: View {
    @StateObject private var player = DualStreamPlayer()
    @State private var videoServer = ""
    @State private var videoUser = ""
    @State private var videoPass = ""
    @State private var audioServer = ""
    @State private var audioUser = ""
    @State private var audioPass = ""
    @State private var videoChannels: [IPTVChannel] = []
    @State private var audioChannels: [IPTVChannel] = []
    @State private var selectedVideo: IPTVChannel?
    @State private var selectedAudio: IPTVChannel?
    @State private var loadingVideo = false
    @State private var loadingAudio = false
    @State private var errorMessage: String?
    @State private var volume: Double = 1

    private let service = XtreamService()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    playerView
                    connectionCard(
                        title: "مصدر الصورة",
                        subtitle: "القناة الأجنبية — الفيديو",
                        server: $videoServer, username: $videoUser, password: $videoPass,
                        channels: videoChannels, selection: $selectedVideo,
                        isLoading: loadingVideo,
                        loadAction: loadVideoChannels
                    )
                    connectionCard(
                        title: "مصدر التعليق الصوتي",
                        subtitle: "القناة الثانية — الصوت",
                        server: $audioServer, username: $audioUser, password: $audioPass,
                        channels: audioChannels, selection: $selectedAudio,
                        isLoading: loadingAudio,
                        loadAction: loadAudioChannels
                    )
                    audioControls
                    Button(action: startPlayback) {
                        Label("تشغيل الدمج", systemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.green, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(.black)
                    }
                    .disabled(selectedVideo == nil || selectedAudio == nil)

                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.footnote)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text("ملاحظة: يجب أن يسمح مزود الخدمة بتشغيل البثين، وقد تختلف صيغة رابط البث بين السيرفرات.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                .padding()
            }
            .background(Color.black)
            .navigationTitle("Dotbhai IPTV")
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .tint(.green)
    }

    private var playerView: some View {
        ZStack {
            Color.black
            VideoPlayer(player: player.videoPlayer)
                .disabled(true)
            if !player.isPlaying {
                VStack(spacing: 8) {
                    Image(systemName: "play.rectangle.fill").font(.system(size: 42))
                    Text("اختر قناتين ثم اضغط تشغيل الدمج")
                        .font(.subheadline)
                }
                .foregroundStyle(.white.opacity(0.85))
            }
        }
        .frame(height: 220)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(alignment: .bottomLeading) {
            Text(player.status)
                .font(.caption2)
                .padding(8)
                .background(.black.opacity(0.65), in: Capsule())
                .padding(8)
        }
    }

    private func connectionCard(
        title: String, subtitle: String,
        server: Binding<String>, username: Binding<String>, password: Binding<String>,
        channels: [IPTVChannel], selection: Binding<IPTVChannel?>,
        isLoading: Bool, loadAction: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            textField("Server URL (مثال https://example.com:8080)", text: server)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
            textField("Username", text: username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Password", text: password)
                .textFieldStyle(.roundedBorder)

            Button(action: loadAction) {
                HStack {
                    if isLoading { ProgressView().tint(.black) }
                    Text(isLoading ? "جارٍ تحميل القنوات..." : "تحميل القنوات")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            }
            .disabled(isLoading)

            if !channels.isEmpty {
                Picker("اختر القناة", selection: selection) {
                    Text("اختر قناة").tag(nil as IPTVChannel?)
                    ForEach(channels) { channel in
                        Text(channel.name).tag(channel as IPTVChannel?)
                    }
                }
                .pickerStyle(.menu)
                .tint(.green)
            }
        }
        .padding()
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
    }

    private var audioControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ضبط التعليق الصوتي").font(.headline)
            HStack {
                Text("مستوى الصوت")
                Slider(value: $volume, in: 0...1)
                    .onChange(of: volume) { value in
    player.setVolume(Float(value))
}
                Text("\(Int(volume * 100))%").monospacedDigit()
            }
            HStack {
                Text("تأخير / تقديم الصوت")
                Spacer()
                Text(String(format: "%.1f ثانية", player.audioDelay))
                    .monospacedDigit()
            }
            Slider(value: Binding(
                get: { player.audioDelay },
                set: { player.seekAudio(by: $0) }
            ), in: -15...15, step: 0.1)
            HStack {
                Text("−15 ث")
                Spacer()
                Text("متزامن")
                Spacer()
                Text("+15 ث")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
    }

    private func textField(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .textFieldStyle(.roundedBorder)
    }

    private func loadVideoChannels() {
        Task { await loadChannels(isVideo: true) }
    }

    private func loadAudioChannels() {
        Task { await loadChannels(isVideo: false) }
    }

    @MainActor
    private func loadChannels(isVideo: Bool) async {
        errorMessage = nil
        if isVideo { loadingVideo = true } else { loadingAudio = true }
        defer {
            if isVideo { loadingVideo = false } else { loadingAudio = false }
        }

        let credentials = isVideo
            ? XtreamCredentials(server: videoServer, username: videoUser, password: videoPass)
            : XtreamCredentials(server: audioServer, username: audioUser, password: audioPass)

        do {
            let channels = try await service.fetchLiveChannels(credentials: credentials)
            if isVideo {
                videoChannels = channels
                selectedVideo = channels.first
            } else {
                audioChannels = channels
                selectedAudio = channels.first
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func startPlayback() {
        guard let videoChannel = selectedVideo, let audioChannel = selectedAudio else { return }
        let videoCredentials = XtreamCredentials(server: videoServer, username: videoUser, password: videoPass)
        let audioCredentials = XtreamCredentials(server: audioServer, username: audioUser, password: audioPass)
        guard let videoURL = videoCredentials.liveURL(for: videoChannel),
              let audioURL = audioCredentials.liveURL(for: audioChannel) else {
            errorMessage = "تعذر إنشاء روابط البث. تحقق من بيانات السيرفر."
            return
        }
        errorMessage = nil
        player.play(videoURL: videoURL, audioURL: audioURL)
    }
}
