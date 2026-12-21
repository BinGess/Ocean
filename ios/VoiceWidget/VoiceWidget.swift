import SwiftUI
import WidgetKit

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

private struct VoiceView: View {
    @Environment(\.widgetFamily) private var family
    private let paper = Color(red: 1, green: 0.96, blue: 0.91)

    @ViewBuilder private var content: some View {
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 10) {
                Text("瞬记").font(.caption.bold())
                Spacer(minLength: 2)
                Image(systemName: "mic.fill")
                    .font(.title2).foregroundColor(.white)
                    .padding(10).background(Color.orange).clipShape(Circle())
                Text(Locale.current.languageCode == "zh" ? "说一句" : "Voice note")
                    .font(.headline)
            }
            .foregroundColor(Color(red: 0.32, green: 0.21, blue: 0.16))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            Image(systemName: "mic.fill").font(.title2)
        }
    }

    var body: some View {
        Group {
            if #available(iOSApplicationExtension 17.0, *) {
                content.containerBackground(for: .widget) { paper }
            } else {
                content.padding(family == .systemSmall ? 16 : 0)
                    .background(family == .systemSmall ? paper : .clear)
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
            .configurationDisplayName("瞬记")
            .description(Locale.current.languageCode == "zh" ? "说一句" : "Voice note")
            .supportedFamilies(families)
    }
}
