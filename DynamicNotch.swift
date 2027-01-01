import SwiftUI
import Combine
#if os(iOS)
import UIKit
#endif

// MARK: - iPhone 13 Physical Notch Calibration (points)
// iPhone 13 / 13 Pro logical screen: 390 x 844 pt
// Physical notch sits flush at top center (~162 pt wide x ~32 pt tall).
// Tweak these two constants if you run on 13 mini or 13 Pro Max.
enum iPhone13Geometry {
    static let notchWidth: CGFloat = 162
    static let notchHeight: CGFloat = 32
    static let cornerRadiusIdle: CGFloat = 20
    static let cornerRadiusCompact: CGFloat = 24
    static let cornerRadiusExpanded: CGFloat = 38
    static let horizontalWingPadding: CGFloat = 18
}

// MARK: - Modes & Sample Data
enum NotchMode: String, CaseIterable, Identifiable {
    case idle = "Idle"
    case music = "Music"
    case timer = "Timer"
    case call = "Call"
    case charging = "Charging"
    case airpods = "AirPods"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .idle: return "circle.dashed"
        case .music: return "music.note"
        case .timer: return "timer"
        case .call: return "phone.fill"
        case .charging: return "bolt.fill"
        case .airpods: return "airpodspro"
        }
    }

    var accent: Color {
        switch self {
        case .idle: return .gray
        case .music: return Color(red: 1.0, green: 0.29, blue: 0.44)
        case .timer: return .orange
        case .call: return .green
        case .charging: return Color(red: 0.20, green: 0.84, blue: 0.48)
        case .airpods: return Color(red: 0.35, green: 0.78, blue: 1.0)
        }
    }
}

struct Track: Identifiable {
    let id = UUID()
    let title: String
    let artist: String
    let duration: Double
    let colors: [Color]
}

private let sampleTracks: [Track] = [
    Track(
        title: "Midnight Jakarta",
        artist: "Nadia & Lo-Fi",
        duration: 214,
        colors: [Color(red: 0.99, green: 0.36, blue: 0.50), Color(red: 0.42, green: 0.22, blue: 0.92)]
    ),
    Track(
        title: "Hujan di Kemang",
        artist: "Sore Santai",
        duration: 196,
        colors: [Color(red: 0.14, green: 0.65, blue: 0.98), Color(red: 0.10, green: 0.28, blue: 0.62)]
    ),
    Track(
        title: "Kopi Susu 02:00",
        artist: "Tape Deck Club",
        duration: 182,
        colors: [Color(red: 1.0, green: 0.60, blue: 0.18), Color(red: 0.85, green: 0.24, blue: 0.22)]
    )
]

// MARK: - Concave-Ear Notch Shape (Works on iOS 15+)
// Blends seamlessly into the top bezel around the iPhone 13 physical notch.
struct DynamicNotchShape: Shape {
    var topEarRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topEarRadius, bottomCornerRadius) }
        set {
            topEarRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let ear = min(topEarRadius, rect.height / 2, rect.width / 6)
        let br = min(bottomCornerRadius, rect.height / 2, (rect.width - ear * 2) / 2)

        var path = Path()
        // Start top-left outer ear edge
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        // Concave left ear sweeping down into left wall
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + ear, y: rect.minY + ear),
            control: CGPoint(x: rect.minX + ear, y: rect.minY)
        )
        // Left wall down to bottom-left corner
        path.addLine(to: CGPoint(x: rect.minX + ear, y: rect.maxY - br))
        path.addArc(
            center: CGPoint(x: rect.minX + ear + br, y: rect.maxY - br),
            radius: br,
            startAngle: .degrees(180),
            endAngle: .degrees(90),
            clockwise: true
        )
        // Bottom edge
        path.addLine(to: CGPoint(x: rect.maxX - ear - br, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.maxX - ear - br, y: rect.maxY - br),
            radius: br,
            startAngle: .degrees(90),
            endAngle: .degrees(0),
            clockwise: true
        )
        // Right wall back up to concave right ear
        path.addLine(to: CGPoint(x: rect.maxX - ear, y: rect.minY + ear))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - ear, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Equalizer Bars
struct EqualizerView: View {
    let isPlaying: Bool
    let color: Color
    let barCount: Int
    @State private var phase: Double = 0

    var body: some View {
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(0..<barCount, id: \.self) { idx in
                let scale = isPlaying
                    ? 0.28 + 0.72 * abs(sin(phase + Double(idx) * 1.15))
                    : 0.22
                Capsule()
                    .fill(color)
                    .frame(width: 2.5, height: 14 * scale)
            }
        }
        .frame(height: 16)
        .onReceive(Timer.publish(every: 0.14, on: .main, in: .common).autoconnect()) { _ in
            guard isPlaying else { return }
            withAnimation(.easeInOut(duration: 0.14)) {
                phase += 0.75
            }
        }
    }
}

// MARK: - App Entry
@main
struct DynamicNotchApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Main Screen
struct ContentView: View {
    @State private var mode: NotchMode = .music
    @State private var isExpanded: Bool = false
    @State private var showNotchGuide: Bool = false

    // Music state
    @State private var trackIndex: Int = 0
    @State private var isPlaying: Bool = true
    @State private var elapsed: Double = 42

    // Timer state
    @State private var timerRemaining: Int = 155
    @State private var timerRunning: Bool = true

    // Call state
    @State private var callAccepted: Bool = false
    @State private var callSeconds: Int = 0

    // Battery / AirPods mock state
    @State private var batteryPercent: Int = 82

    private var currentTrack: Track { sampleTracks[trackIndex] }

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var notchWidth: CGFloat {
        if isExpanded && mode != .idle {
            return 358
        }
        switch mode {
        case .idle: return iPhone13Geometry.notchWidth
        case .music: return 296
        case .timer: return 310
        case .call: return 318
        case .charging: return 298
        case .airpods: return 298
        }
    }

    private var notchHeight: CGFloat {
        if isExpanded && mode != .idle {
            switch mode {
            case .music: return 196
            case .timer: return 148
            case .call: return 148
            case .charging: return 140
            case .airpods: return 154
            case .idle: return iPhone13Geometry.notchHeight
            }
        }
        return mode == .idle
            ? iPhone13Geometry.notchHeight
            : iPhone13Geometry.notchHeight + 6
    }

    private var bottomRadius: CGFloat {
        if isExpanded && mode != .idle { return iPhone13Geometry.cornerRadiusExpanded }
        return mode == .idle ? iPhone13Geometry.cornerRadiusIdle : iPhone13Geometry.cornerRadiusCompact
    }

    private var earRadius: CGFloat {
        isExpanded && mode != .idle ? 14 : 10
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Subtle wallpaper gradient
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.09, blue: 0.14),
                    Color(red: 0.05, green: 0.06, blue: 0.10),
                    Color(red: 0.03, green: 0.03, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Ambient glow behind island
            Circle()
                .fill(mode.accent.opacity(isExpanded ? 0.24 : 0.10))
                .frame(width: 280, height: 280)
                .blur(radius: 80)
                .offset(y: -80)
                .animation(.easeInOut(duration: 0.5), value: mode)
                .animation(.easeInOut(duration: 0.5), value: isExpanded)

            // Main demo controls
            VStack(spacing: 20) {
                Spacer(minLength: 230)

                VStack(spacing: 6) {
                    Text("DynamicNotch 13")
                        .font(.title2.weight(.bold))
                        .foregroundColor(.white)
                    Text("Ketuk area notch di atas buat expand / collapse")
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.65))
                }

                // Mode selector grid
                LazyVGrid(columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ], spacing: 10) {
                    ForEach(NotchMode.allCases) { item in
                        Button {
                            triggerHaptic()
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                                if mode == item && item != .idle {
                                    isExpanded.toggle()
                                } else {
                                    mode = item
                                    isExpanded = false
                                }
                            }
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 16, weight: .semibold))
                                Text(item.rawValue)
                                    .font(.caption.weight(.medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundColor(mode == item ? .black : .white)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(mode == item ? item.accent : Color.white.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.white.opacity(mode == item ? 0 : 0.12), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)

                // Utility toggles
                HStack(spacing: 12) {
                    Button {
                        triggerHaptic()
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                            if mode != .idle { isExpanded.toggle() }
                        }
                    } label: {
                        Label(isExpanded ? "Collapse" : "Expand", systemImage: isExpanded ? "arrow.up.right.and.arrow.down.left" : "arrow.down.left.and.arrow.up.right")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundColor(.white)
                            .background(Color.white.opacity(0.10))
                            .clipShape(Capsule())
                    }
                    .disabled(mode == .idle)
                    .opacity(mode == .idle ? 0.45 : 1)

                    Button {
                        triggerHaptic()
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showNotchGuide.toggle()
                        }
                    } label: {
                        Label("Notch Guide", systemImage: showNotchGuide ? "eye.fill" : "eye.slash")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundColor(showNotchGuide ? .black : .white)
                            .background(showNotchGuide ? Color.white : Color.white.opacity(0.10))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 20)

                // Live geometry readout
                HStack(spacing: 16) {
                    metricPill(label: "Width", value: "\(Int(notchWidth)) pt")
                    metricPill(label: "Height", value: "\(Int(notchHeight)) pt")
                    metricPill(label: "Radius", value: "\(Int(bottomRadius)) pt")
                }
                .padding(.top, 4)

                Spacer()
            }

            // Dynamic Notch Overlay (flush to top bezel)
            dynamicNotchView
                .ignoresSafeArea(edges: .top)
        }
        .onReceive(ticker) { _ in
            if isPlaying {
                if elapsed < currentTrack.duration {
                    elapsed += 1
                } else {
                    trackIndex = (trackIndex + 1) % sampleTracks.count
                    elapsed = 0
                }
            }
            if timerRunning && timerRemaining > 0 {
                timerRemaining -= 1
            }
            if callAccepted {
                callSeconds += 1
            }
        }
    }

    // MARK: - Dynamic Notch View
    private var dynamicNotchView: some View {
        ZStack(alignment: .top) {
            DynamicNotchShape(topEarRadius: earRadius, bottomCornerRadius: bottomRadius)
                .fill(Color.black)
                .frame(width: notchWidth, height: notchHeight)
                .shadow(color: Color.black.opacity(isExpanded ? 0.55 : 0.25), radius: isExpanded ? 24 : 8, y: isExpanded ? 14 : 4)
                .overlay(
                    notchContent
                        .frame(width: notchWidth - earRadius * 2, height: notchHeight)
                        .clipped()
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    guard mode != .idle else { return }
                    triggerHaptic()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                        isExpanded.toggle()
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 12)
                        .onEnded { value in
                            guard mode != .idle else { return }
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                                if value.translation.height < -20 {
                                    isExpanded = false
                                } else if value.translation.height > 20 {
                                    isExpanded = true
                                }
                            }
                        }
                )

            // Optional physical iPhone 13 notch safe-zone guide
            if showNotchGuide {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .foregroundColor(.yellow.opacity(0.9))
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.yellow.opacity(0.10))
                    )
                    .frame(width: iPhone13Geometry.notchWidth, height: iPhone13Geometry.notchHeight)
                    .allowsHitTesting(false)
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.76), value: mode)
        .animation(.spring(response: 0.42, dampingFraction: 0.76), value: isExpanded)
    }

    @ViewBuilder
    private var notchContent: some View {
        if mode == .idle {
            EmptyView()
        } else if isExpanded {
            expandedContent
                .padding(.top, iPhone13Geometry.notchHeight + 6)
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
                .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .top)))
        } else {
            compactWingsContent
                .padding(.horizontal, 12)
                .transition(.opacity)
        }
    }

    // MARK: - Compact Content (Sits in the LEFT & RIGHT wings beside the physical notch!)
    @ViewBuilder
    private var compactWingsContent: some View {
        HStack {
            // Left wing
            switch mode {
            case .music:
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(LinearGradient(colors: currentTrack.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 22, height: 22)
            case .timer:
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.orange)
            case .call:
                Circle()
                    .fill(Color.green)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Image(systemName: "phone.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.black)
                    )
            case .charging:
                Image(systemName: "bolt.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(mode.accent)
            case .airpods:
                Image(systemName: "airpodspro")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(mode.accent)
            case .idle:
                EmptyView()
            }

            Spacer(minLength: iPhone13Geometry.notchWidth)

            // Right wing
            switch mode {
            case .music:
                EqualizerView(isPlaying: isPlaying, color: currentTrack.colors[0], barCount: 4)
            case .timer:
                Text(formatClock(timerRemaining))
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundColor(.orange)
            case .call:
                Text(callAccepted ? formatClock(callSeconds) : "Ring")
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundColor(.green)
            case .charging:
                Text("\(batteryPercent)%")
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundColor(mode.accent)
            case .airpods:
                Text("95%")
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundColor(mode.accent)
            case .idle:
                EmptyView()
            }
        }
        .frame(maxHeight: .infinity, alignment: .center)
    }

    // MARK: - Expanded Content (Drops cleanly BELOW the physical notch!)
    @ViewBuilder
    private var expandedContent: some View {
        switch mode {
        case .music:
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: currentTrack.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 48, height: 48)
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.white.opacity(0.9))
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(currentTrack.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(currentTrack.artist)
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.62))
                            .lineLimit(1)
                    }
                    Spacer()
                    EqualizerView(isPlaying: isPlaying, color: currentTrack.colors[0], barCount: 5)
                }

                // Progress bar
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.18))
                            Capsule()
                                .fill(Color.white)
                                .frame(width: geo.size.width * CGFloat(min(elapsed / currentTrack.duration, 1)))
                        }
                    }
                    .frame(height: 5)

                    HStack {
                        Text(formatClock(Int(elapsed)))
                        Spacer()
                        Text("-\(formatClock(max(0, Int(currentTrack.duration - elapsed))))")
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.white.opacity(0.55))
                }

                // Controls
                HStack(spacing: 34) {
                    Button {
                        trackIndex = (trackIndex - 1 + sampleTracks.count) % sampleTracks.count
                        elapsed = 0
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.title3)
                    }

                    Button {
                        isPlaying.toggle()
                    } label: {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2)
                    }

                    Button {
                        trackIndex = (trackIndex + 1) % sampleTracks.count
                        elapsed = 0
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.title3)
                    }
                }
                .foregroundColor(.white)
            }

        case .timer:
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Timer")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.orange.opacity(0.85))
                    Text(formatClock(timerRemaining))
                        .font(.system(size: 34, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundColor(.orange)
                }
                Spacer()
                HStack(spacing: 10) {
                    Button {
                        timerRunning.toggle()
                    } label: {
                        Image(systemName: timerRunning ? "pause.fill" : "play.fill")
                            .font(.headline)
                            .foregroundColor(.orange)
                            .frame(width: 44, height: 44)
                            .background(Color.orange.opacity(0.22))
                            .clipShape(Circle())
                    }
                    Button {
                        timerRemaining = 155
                        timerRunning = true
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.16))
                            .clipShape(Circle())
                    }
                }
            }

        case .call:
            HStack(spacing: 12) {
                Circle()
                    .fill(LinearGradient(colors: [.green, .teal], startPoint: .top, endPoint: .bottom))
                    .frame(width: 46, height: 46)
                    .overlay(Text("R").font(.title3.weight(.bold)).foregroundColor(.black))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Raka")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text(callAccepted ? formatClock(callSeconds) : "Panggilan masuk...")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.green)
                }

                Spacer()

                HStack(spacing: 10) {
                    Button {
                        callAccepted = false
                        callSeconds = 0
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                            isExpanded = false
                            mode = .idle
                        }
                    } label: {
                        Image(systemName: "phone.down.fill")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.red)
                            .clipShape(Circle())
                    }

                    if !callAccepted {
                        Button {
                            callAccepted = true
                            callSeconds = 0
                        } label: {
                            Image(systemName: "phone.fill")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.green)
                                .clipShape(Circle())
                        }
                    }
                }
            }

        case .charging:
            VStack(spacing: 10) {
                HStack {
                    Label("Charging", systemImage: "bolt.fill")
                        .font(.headline)
                        .foregroundColor(mode.accent)
                    Spacer()
                    Text("\(batteryPercent)%")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundColor(.white)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.16))
                        Capsule()
                            .fill(mode.accent)
                            .frame(width: geo.size.width * CGFloat(batteryPercent) / 100.0)
                    }
                }
                .frame(height: 10)
            }

        case .airpods:
            HStack(spacing: 14) {
                Image(systemName: "airpodspro")
                    .font(.system(size: 32))
                    .foregroundColor(mode.accent)

                VStack(alignment: .leading, spacing: 2) {
                    Text("AirPods Pro")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("Terhubung • Active Noise Cancel")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.62))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("L 95%  R 92%")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundColor(mode.accent)
                    Text("Case 74%")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.white.opacity(0.6))
                }
            }

        case .idle:
            EmptyView()
        }
    }

    private func metricPill(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.white.opacity(0.5))
            Text(value)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundColor(.white)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func formatClock(_ totalSeconds: Int) -> String {
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }

    private func triggerHaptic() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }
}
