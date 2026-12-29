import SwiftUI
import WidgetKit

private func widgetText(_ zh: String, _ en: String, _ ja: String, _ ko: String) -> String {
    switch Locale.current.languageCode {
    case "zh": return zh
    case "ja": return ja
    case "ko": return ko
    default: return en
    }
}

private struct VoiceEntry: TimelineEntry {
    let date: Date

    var isNight: Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 22 || hour < 5
    }
}

private struct VoiceProvider: TimelineProvider {
    func placeholder(in context: Context) -> VoiceEntry {
        VoiceEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (VoiceEntry) -> Void) {
        completion(VoiceEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VoiceEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)

        // 自动在 05:00（日间问候）与 22:00（深夜守候）交界点刷新陪伴态
        var nextComponents = calendar.dateComponents([.year, .month, .day], from: now)
        if hour >= 22 {
            if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) {
                nextComponents = calendar.dateComponents([.year, .month, .day], from: tomorrow)
            }
            nextComponents.hour = 5
        } else if hour < 5 {
            nextComponents.hour = 5
        } else {
            nextComponents.hour = 22
        }
        nextComponents.minute = 0
        nextComponents.second = 5

        let nextRefresh = calendar.date(from: nextComponents) ?? now.addingTimeInterval(3600 * 4)
        let entry = VoiceEntry(date: now)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

/// 瞬记 × Sarah 品牌暖纸湖蓝色板
private enum WidgetPalette {
    static let paperTop = Color(red: 1.0, green: 0.988, blue: 0.973)          // #FFFCF8
    static let paperBottom = Color(red: 0.965, green: 0.937, blue: 0.902)     // #F6EFE6
    static let nightTop = Color(red: 0.980, green: 0.957, blue: 0.922)        // #FAF4EB
    static let nightBottom = Color(red: 0.949, green: 0.910, blue: 0.855)     // #F2E8DA
    static let lakeBlue = Color(red: 0.282, green: 0.412, blue: 0.478)        // #48697A
    static let lakeBlueLight = Color(red: 0.345, green: 0.494, blue: 0.569)   // #587E91
    static let lakeBlueDark = Color(red: 0.212, green: 0.318, blue: 0.376)    // #365160
    static let lakePill = Color(red: 0.902, green: 0.933, blue: 0.949)        // #E6EEF2
    static let warmInk = Color(red: 0.180, green: 0.165, blue: 0.133)         // #2E2A22
    static let warmMuted = Color(red: 0.447, green: 0.396, blue: 0.345)       // #726558
    static let warmRule = Color(red: 0.788, green: 0.749, blue: 0.690)        // #C9BFB0
    static let warmGold = Color(red: 0.710, green: 0.510, blue: 0.333)        // #B58255
    static let lampAmber = Color(red: 0.945, green: 0.765, blue: 0.525)       // #F1C386
}

private struct JournalPaperBackground: View {
    let isNight: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                colors: isNight
                    ? [WidgetPalette.nightTop, WidgetPalette.nightBottom]
                    : [WidgetPalette.paperTop, WidgetPalette.paperBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    (isNight ? WidgetPalette.lampAmber : WidgetPalette.lakeBlue)
                        .opacity(isNight ? 0.18 : 0.09),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 6,
                endRadius: 112
            )

            GeometryReader { geo in
                Path { path in
                    let step: CGFloat = 24
                    var y: CGFloat = 34
                    while y < geo.size.height - 10 {
                        path.move(to: CGPoint(x: 16, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width - 16, y: y))
                        y += step
                    }
                }
                .stroke(WidgetPalette.warmRule.opacity(0.22), lineWidth: 0.6)
            }
        }
    }
}

private struct VoiceView: View {
    let entry: VoiceEntry
    @Environment(\.widgetFamily) private var family

    private var sarahImageName: String {
        entry.isNight ? "SarahWidgetNight" : "SarahWidgetDay"
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .systemSmall:
            smallWidget
        case .systemMedium:
            mediumWidget
        case .accessoryCircular:
            circularLockWidget
        case .accessoryRectangular:
            rectangularLockWidget
        default:
            smallWidget
        }
    }

    private var smallWidget: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 5) {
                Circle()
                    .fill(entry.isNight ? WidgetPalette.lampAmber : WidgetPalette.warmGold.opacity(0.85))
                    .frame(width: 5, height: 5)
                Text("Sarah")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(WidgetPalette.warmMuted)
                    .tracking(0.4)
                Spacer()
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [WidgetPalette.lakeBlueLight, WidgetPalette.lakeBlueDark],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 28, height: 28)
                    Image(systemName: "mic.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                }
            }

            Spacer(minLength: 4)

            Image(sarahImageName)
                .resizable()
                .scaledToFit()
                .frame(width: 54, height: 56)

            Spacer(minLength: 6)

            VStack(alignment: .leading, spacing: 2) {
                Text(
                    entry.isNight
                        ? widgetText("还没睡吗？", "Still awake?", "まだ起きてる？", "아직 깨어 있나요?")
                        : widgetText("跟 Sarah 说一句", "Tell Sarah", "Sarahに話す", "Sarah에게 한마디")
                )
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(WidgetPalette.warmInk)
                .lineLimit(1)

                Text(
                    entry.isNight
                        ? widgetText("慢慢说，我在听", "I'm here listening", "ゆっくり話してね", "천천히 들려주세요")
                        : widgetText("轻触记下此刻心事", "Tap to share", "タップして気持ちを記録", "눌러서 마음 남기기")
                )
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(WidgetPalette.warmMuted)
                .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var mediumWidget: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        entry.isNight
                            ? WidgetPalette.lampAmber.opacity(0.20)
                            : WidgetPalette.lakePill.opacity(0.85)
                    )
                    .frame(width: 78, height: 78)
                Image(sarahImageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 68, height: 72)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(entry.isNight ? WidgetPalette.lampAmber : WidgetPalette.warmGold)
                        .frame(width: 5, height: 5)
                    Text(
                        entry.isNight
                            ? widgetText("Sarah · 深夜守候", "Sarah · Late Night", "Sarah · 深夜の灯り", "Sarah · 심야 동행")
                            : widgetText("Sarah · 随时倾听", "Sarah · Here for you", "Sarah · いつでもそばに", "Sarah · 언제나 곁에")
                    )
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(WidgetPalette.warmMuted)
                }

                Text(
                    entry.isNight
                        ? widgetText("这么晚还没睡呀，心里有事慢慢跟我说。", "Still up? Tell me what's sitting on your heart.", "眠れない夜は、心にあることをゆっくり話してね。", "잠 못 이루는 밤이라면 마음속 이야기를 들려주세요.")
                        : widgetText("今天心里装了什么事？花 30 秒说给我听吧。", "What's on your mind today? Take 30s to tell me.", "今どんな気持ちですか？30秒だけ話してみませんか。", "지금 어떤 마음인가요? 30초만 제게 들려주세요.")
                )
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(WidgetPalette.warmInk)
                .lineLimit(2)
            }

            Spacer(minLength: 4)

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [WidgetPalette.lakeBlueLight, WidgetPalette.lakeBlueDark],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                    .shadow(color: WidgetPalette.lakeBlueDark.opacity(0.20), radius: 5, x: 0, y: 2)
                Image(systemName: "mic.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var circularLockWidget: some View {
        ZStack {
            if #available(iOSApplicationExtension 16.0, *) {
                AccessoryWidgetBackground()
            } else {
                Circle().fill(Color.primary.opacity(0.15))
            }
            Circle()
                .stroke(Color.primary.opacity(0.28), lineWidth: 1)
                .padding(3)
            Image(systemName: "mic.fill")
                .font(.system(size: 20, weight: .semibold))
        }
    }

    private var rectangularLockWidget: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(0.16))
                    .frame(width: 34, height: 34)
                Image(systemName: "mic.fill")
                    .font(.system(size: 15, weight: .semibold))
            }

            VStack(alignment: .leading, spacing: 2) {
                if #available(iOSApplicationExtension 16.0, *) {
                    Text("Sarah · " + widgetText("瞬记", "MindFlow", "MindFlow", "MindFlow"))
                        .font(.system(size: 13, weight: .semibold))
                        .widgetAccentable()
                } else {
                    Text("Sarah · " + widgetText("瞬记", "MindFlow", "MindFlow", "MindFlow"))
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(
                    entry.isNight
                        ? widgetText("还没睡？跟 Sarah 说一句", "Still up? Tell Sarah", "眠れない夜はSarahへ", "잠이 안 오면 Sarah에게")
                        : widgetText("说一句，Sarah 在听", "Tap to tell Sarah", "タップしてSarahに話す", "눌러서 Sarah에게 말하기")
                )
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var isHomeCard: Bool {
        family == .systemSmall || family == .systemMedium
    }

    var body: some View {
        Group {
            if #available(iOSApplicationExtension 17.0, *) {
                content.containerBackground(for: .widget) {
                    if isHomeCard {
                        JournalPaperBackground(isNight: entry.isNight)
                    } else {
                        Color.clear
                    }
                }
            } else {
                content
                    .padding(isHomeCard ? 15 : 0)
                    .background(
                        isHomeCard
                            ? AnyView(JournalPaperBackground(isNight: entry.isNight))
                            : AnyView(Color.clear)
                    )
            }
        }
        .widgetURL(URL(string: "shunji://record/voice"))
    }
}

@main
struct VoiceWidget: Widget {
    private var families: [WidgetFamily] {
        if #available(iOSApplicationExtension 16.0, *) {
            return [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular]
        }
        return [.systemSmall, .systemMedium]
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VoiceWidget", provider: VoiceProvider()) { entry in
            VoiceView(entry: entry)
        }
        .configurationDisplayName(widgetText("瞬记 · Sarah", "MindFlow · Sarah", "MindFlow · Sarah", "MindFlow · Sarah"))
        .description(widgetText("轻触随时跟 Sarah 说一句此刻心事", "Tap anytime to share a 30-second note with Sarah", "タップしていつでもSarahに今の気持ちを話す", "언제든 눌러서 Sarah에게 지금 마음을 들려주세요"))
        .supportedFamilies(families)
    }
}
