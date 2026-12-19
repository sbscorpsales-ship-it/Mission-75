import SwiftUI

enum GuruGatiVisualState: Equatable {
    case idle
    case listening
    case thinking
    case speaking
    case coaching
    case celebrating
    case encouraging
}

/// Lightweight, native SwiftUI identity for Guru Gati. It uses shapes rather
/// than a remote image so the coach remains available offline and in both themes.
struct GuruGatiAvatar: View {
    var state: GuruGatiVisualState = .idle
    @State private var haloIsRaised = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var accent: Color {
        state == .celebrating ? Color(red: 1.0, green: 0.72, blue: 0.20) : Color(red: 1.0, green: 0.48, blue: 0.12)
    }

    private var expression: String {
        switch state {
        case .idle: "Welcome."
        case .listening: "Listening."
        case .thinking: "Thinking."
        case .speaking: "Speaking."
        case .coaching: "Coaching."
        case .celebrating: "Celebrating."
        case .encouraging: "Encouraging."
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(
                    colors: [Color(red: 0.08, green: 0.24, blue: 0.19), Color(red: 0.025, green: 0.09, blue: 0.075)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            Circle()
                .stroke(accent.opacity(haloIsRaised ? 0.62 : 0.24), lineWidth: haloIsRaised ? 2.0 : 1.0)
                .padding(5)
                .scaleEffect(haloIsRaised ? 1.0 : 0.94)

            Circle()
                .trim(from: 0.08, to: 0.73)
                .stroke(accent.opacity(0.72), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(haloIsRaised ? 205 : 165))
                .padding(1)

            VStack(spacing: 0) {
                Capsule().fill(accent).frame(width: 4, height: 13)
                Circle().fill(accent).frame(width: 10, height: 10)
                    .shadow(color: accent.opacity(0.7), radius: haloIsRaised ? 8 : 3)
            }
            .offset(y: -61)

            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.72, green: 0.80, blue: 0.77))
                    .frame(width: 11, height: 31)
                Spacer(minLength: 0)
                RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.72, green: 0.80, blue: 0.77))
                    .frame(width: 11, height: 31)
            }
            .frame(width: 137)
            .offset(y: 3)

            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.94, green: 0.97, blue: 0.94), Color(red: 0.66, green: 0.75, blue: 0.71)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .overlay {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(Color.white.opacity(0.75), lineWidth: 1)
                }
                .frame(width: 116, height: 102)
                .overlay {
                    VStack(spacing: 17) {
                        HStack(spacing: 24) {
                            eye
                            eye
                        }
                        RoundedRectangle(cornerRadius: 5)
                            .fill(accent)
                            .frame(width: state == .speaking ? 21 : 28, height: state == .speaking ? 8 : 4)
                            .animation(.easeInOut(duration: 0.2), value: state == .speaking)
                    }
                    .padding(.top, 6)
                }
                .shadow(color: .black.opacity(0.24), radius: 14, x: 0, y: 8)
                .offset(y: 7)

            VStack(spacing: 3) {
                Capsule().fill(Color(red: 0.77, green: 0.84, blue: 0.81)).frame(width: 46, height: 7)
                RoundedRectangle(cornerRadius: 7).fill(accent.opacity(0.95)).frame(width: 58, height: 10)
            }
            .offset(y: 67)
        }
        .frame(width: 164, height: 164)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Guru Gati. \(expression)")
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                haloIsRaised = true
            }
        }
    }

    private var eye: some View {
        ZStack {
            Capsule().fill(Color(red: 0.055, green: 0.17, blue: 0.15)).frame(width: 16, height: 21)
            Circle().fill(.white.opacity(0.92)).frame(width: 5, height: 5).offset(x: 3, y: -4)
            Circle().fill(accent.opacity(0.9)).frame(width: 3, height: 3).offset(x: -1, y: 3)
        }
        .shadow(color: accent.opacity(0.25), radius: 4)
    }
}

#Preview {
    GuruGatiAvatar(state: .idle)
        .padding(24)
        .background(Color(uiColor: .systemGroupedBackground))
}
