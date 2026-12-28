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
    let date = Date()
}

private struct VoiceProvider: TimelineProvider {
    func placeholder(in context: Context) -> VoiceEntry { VoiceEntry() }

    func getSnapshot(in context: Context, completion: @escaping (VoiceEntry) -> Void) {
        completion(VoiceEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VoiceEntry>) -> Void) {
        completion(Timeline(entries: [VoiceEntry()], policy: .never))
    }
}

/// 瞬记品牌色板（与 App `AppColors` 暖纸湖蓝系统严格统一）
private enum WidgetPalette {
    static let paperTop = Color(red: 1.0, green: 0.988, blue: 0.973)          // #FFFCF8
    static let paperBottom = Color(red: 0.965, green: 0.937, blue: 0.902)     // #F6EFE6
    static let lakeBlue = Color(red: 0.282, green: 0.412, blue: 0.478)        // #48697A
    static let lakeBlueLight = Color(red: 0.345, green: 0.494, blue: 0.569)   // #587E91
    static let lakeBlueDark = Color(red: 0.212, green: 0.318, blue: 0.376)    // #365160
    static let lakePill = Color(red: 0.902, green: 0.933, blue: 0.949)        // #E6EEF2
    static let warmInk = Color(red: 0.180, green: 0.165, blue: 0.133)         // #2E2A22
    static let warmMuted = Color(red: 0.447, green: 0.396, blue: 0.345)       // #726558
    static let warmRule = Color(red: 0.788, green: 0.749, blue: 0.690)        // #C9BFB0
    static let warmGold = Color(red: 0.710, green: 0.510, blue: 0.333)        // #B58255
}

private struct JournalPaperBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [WidgetPalette.paperTop, WidgetPalette.paperBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // 右下角极轻湖蓝氛围晕染
            RadialGradient(
                colors: [WidgetPalette.lakeBlue.opacity(0.09), Color.clear],
                center: .bottomTrailing,
                startRadius: 8,
                endRadius: 118
            )

            // 极克制的信纸横线肌理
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
    @Environment(\.widgetFamily) private var family


    @ViewBuilder private var content: some View {
        switch family {
        case .systemSmall:
            smallWidget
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
            // 顶部品牌角标 + 声波微图标
            HStack(alignment: .center, spacing: 5) {
                Circle()
                    .fill(WidgetPalette.warmGold.opacity(0.85))
                    .frame(width: 5, height: 5)
                Text(widgetText("瞬记", "MindFlow", "MindFlow", "MindFlow"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(WidgetPalette.warmMuted)
                    .tracking(0.6)
                Spacer()
                Image(systemName: "waveform")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(WidgetPalette.lakeBlue.opacity(0.65))
            }

            Spacer(minLength: 8)

            // 主体湖蓝语音按钮 + 双层柔和光环
            ZStack {
                Circle()
                    .fill(WidgetPalette.lakePill)
                    .frame(width: 54, height: 54)
                    .overlay(
                        Circle()
                            .stroke(WidgetPalette.lakeBlue.opacity(0.14), lineWidth: 0.8)
                    )

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [WidgetPalette.lakeBlueLight, WidgetPalette.lakeBlueDark],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                    .shadow(color: WidgetPalette.lakeBlueDark.opacity(0.22), radius: 6, x: 0, y: 3)

                Image(systemName: "mic.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(.white)
            }

            Spacer(minLength: 10)

            // 底部清晰文案层级
            VStack(alignment: .leading, spacing: 2) {
                Text(widgetText("说一句", "Voice note", "音声メモ", "음성 메모"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(WidgetPalette.warmInk)
                Text(widgetText("轻触记下此刻", "Tap to capture", "タップして記録", "눌러서 기록하기"))
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(WidgetPalette.warmMuted)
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
                    Text(widgetText("瞬记", "MindFlow", "MindFlow", "MindFlow"))
                        .font(.system(size: 14, weight: .semibold))
                        .widgetAccentable()
                } else {
                    Text(widgetText("瞬记", "MindFlow", "MindFlow", "MindFlow"))
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(widgetText("说一句，记下此刻", "Tap for voice note", "タップして音声メモ", "눌러서 음성 기록"))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        Group {
            if #available(iOSApplicationExtension 17.0, *) {
                content.containerBackground(for: .widget) {
                    if family == .systemSmall {
                        JournalPaperBackground()
                    } else {
                        Color.clear
                    }
                }
            } else {
                content
                    .padding(family == .systemSmall ? 16 : 0)
                    .background(family == .systemSmall ? AnyView(JournalPaperBackground()) : AnyView(Color.clear))
            }
        }
        .widgetURL(URL(string: "shunji://record/voice"))
    }
}

@main
struct VoiceWidget: Widget {
    private var families: [WidgetFamily] {
        if #available(iOSApplicationExtension 16.0, *) {
            return [.systemSmall, .accessoryCircular, .accessoryRectangular]
        }
        return [.systemSmall]
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VoiceWidget", provider: VoiceProvider()) { _ in VoiceView() }
            .configurationDisplayName(widgetText("瞬记", "MindFlow", "MindFlow", "MindFlow"))
            .description(widgetText("轻触快速开始语音记录", "Tap to start a quick voice note", "タップしてすぐに音声メモを記録", "눌러서 빠르게 음성 기록을 시작해요"))
            .supportedFamilies(families)
    }
}
