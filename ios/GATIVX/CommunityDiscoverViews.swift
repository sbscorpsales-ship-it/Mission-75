import SwiftUI

private let gativxMediaOrange = Color(red: 0.953, green: 0.420, blue: 0.086)

struct GATIVXCommunityView: View {
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("GATIVX COMMUNITY", systemImage: "person.3.fill")
                        .font(.caption.weight(.black))
                        .tracking(0.8)
                        .foregroundStyle(gativxMediaOrange)
                    Text("Move together. Grow together.")
                        .font(.largeTitle.weight(.bold))
                    Text("A welcoming place for shared goals, walking challenges, learning and encouragement.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack(alignment: .leading, spacing: 12) {
                    Label("COMMUNITY EXPERIENCES", systemImage: "sparkles")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(gativxMediaOrange)
                    communityRow("Member feed and achievements", symbol: "text.bubble")
                    communityRow("Walking groups and team challenges", symbol: "figure.walk")
                    communityRow("Encouragement, comments and reactions", symbol: "hands.clap")
                    communityRow("Community leaderboards", symbol: "trophy")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("INVITE YOUR PEOPLE")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(gativxMediaOrange)
                    Text("Progress feels better when it is shared. Invite a friend to start a meaningful goal with you.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    ShareLink(item: "Join me on GATIVX™ — Goal | Action | Track | Improve | Vitality | eXCEL. Let's move with purpose.") {
                        Label("Invite a friend", systemImage: "person.2.badge.plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(gativxMediaOrange)
                    .accessibilityIdentifier("gativx-community-invite")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                Text("Live posts, groups, comments and leaderboards are not connected in this build. No sample members or fabricated activity are shown. These experiences require secure account-scoped community services and moderation.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 5) {
                    Text("GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL")
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .tracking(0.25)
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)
                    Text("Param IT Solutions™, Belgaum")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Community")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("gativx-community-screen")
    }

    private func communityRow(_ title: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(gativxMediaOrange)
                .frame(width: 28)
            Text(title)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
    }
}

struct GATIVXDiscoverView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var language = "English"
    private let languages = ["English", "Hindi", "Kannada", "Marathi", "Telugu", "Tamil"]
    private let topics = [
        "Walking motivation and self-control",
        "NLP and communication skills",
        "Mindfulness and meditation",
        "Yoga and mobility",
        "Strength training and workouts",
        "Vegetarian nutrition and healthy cooking"
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Button { dismiss() } label: {
                    Label("Back to Home", systemImage: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(gativxMediaOrange)
                }
                .accessibilityIdentifier("gativx-discover-back")
                VStack(alignment: .leading, spacing: 8) {
                    Label("GATIVX DISCOVER", systemImage: "play.rectangle.fill")
                        .font(.caption.weight(.black))
                        .tracking(0.8)
                        .foregroundStyle(gativxMediaOrange)
                    Text("Learn. Listen. Recharge.")
                        .font(.largeTitle.weight(.bold))
                    Text("A dedicated media space for learning, movement, focus and recovery.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text("CHOOSE YOUR LANGUAGE")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(gativxMediaOrange)
                    Picker("Language", selection: $language) {
                        ForEach(languages, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(gativxMediaOrange)
                    .accessibilityIdentifier("gativx-discover-language")
                }
                .padding(16)
                .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 11) {
                    Label("YOUTUBE CHANNEL DISCOVERY", systemImage: "play.rectangle")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(gativxMediaOrange)
                    ForEach(topics, id: \.self) { topic in
                        Link(destination: youtubeSearchURL("\(topic) \(language)")) {
                            HStack(spacing: 12) {
                                Image(systemName: "play.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(gativxMediaOrange)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(topic).font(.subheadline.weight(.semibold))
                                    Text("Find relevant channels on YouTube · \(language)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "arrow.up.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 11) {
                    Label("MUSIC & AUDIO", systemImage: "music.note")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(gativxMediaOrange)
                    mediaLink("Workout music", symbol: "figure.run", url: "https://music.youtube.com/search?q=workout%20music")
                    mediaLink("Focus music", symbol: "brain.head.profile", url: "https://music.youtube.com/search?q=focus%20music")
                    mediaLink("Relaxation and sleep", symbol: "moon.stars", url: "https://music.youtube.com/search?q=relaxation%20sleep%20music")
                    mediaLink("Guided meditation", symbol: "leaf", url: "https://www.youtube.com/results?search_query=guided%20meditation%20\(language.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "English")")
                }
                .padding(16)
                .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                Text("These are external YouTube discovery and YouTube Music shortcuts, not an editorially verified channel catalogue. Playback stays in the provider's app or website. Media activity never contributes to fitness measurements.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 5) {
                    Text("GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL")
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .tracking(0.25)
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)
                    Text("Param IT Solutions™, Belgaum")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Discover")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("gativx-discover-screen")
    }

    private func youtubeSearchURL(_ query: String) -> URL {
        var components = URLComponents(string: "https://www.youtube.com/results")!
        components.queryItems = [URLQueryItem(name: "search_query", value: query)]
        return components.url!
    }

    private func mediaLink(_ title: String, symbol: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(gativxMediaOrange)
                    .frame(width: 28)
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "arrow.up.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            .padding(13)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct GATIVXProgressView: View {
    @Environment(\.dismiss) private var dismiss
    let steps: Int?
    let stepGoal: Int
    let activeCalories: Int?
    let distanceKm: Double?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 15) {
                Button { dismiss() } label: {
                    Label("Back to Home", systemImage: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(gativxMediaOrange)
                }
                .accessibilityIdentifier("gativx-progress-back")
                VStack(alignment: .leading, spacing: 8) {
                    Label("GATIVX PROGRESS", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.caption.weight(.black))
                        .tracking(0.8)
                        .foregroundStyle(gativxMediaOrange)
                    Text("See what is changing.")
                        .font(.largeTitle.weight(.bold))
                    Text("Only saved measurements are shown. Trends appear when enough dated records exist.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack(alignment: .leading, spacing: 12) {
                    Text("TODAY'S MEASURED ACTIVITY")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(gativxMediaOrange)
                    metricRow("Steps", value: steps?.formatted() ?? "—", symbol: "figure.walk")
                    metricRow("Step goal", value: max(stepGoal, 1).formatted(), symbol: "target")
                    metricRow("Active energy", value: activeCalories.map { "\($0) kcal" } ?? "—", symbol: "flame")
                    metricRow("Distance", value: distanceKm.map { String(format: "%.2f km", $0) } ?? "—", symbol: "point.topleft.down.curvedto.point.bottomright.up")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    Text("TREND HISTORY")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(gativxMediaOrange)
                    Text("Your progress charts will appear as dated measurements and completed activities accumulate. GATIVX will not invent missing readings or extrapolate a trend from one value.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                VStack(spacing: 5) {
                    Text("GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL")
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)
                    Text("Param IT Solutions™, Belgaum")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("gativx-progress-screen")
    }

    private func metricRow(_ title: String, value: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(gativxMediaOrange)
                .frame(width: 28)
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
            Text(value).font(.subheadline.weight(.bold).monospacedDigit())
        }
        .padding(.vertical, 5)
    }
}
