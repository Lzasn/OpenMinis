import SwiftUI
import WidgetKit

@main
struct AgentWidgetBundle: WidgetBundle {
    var body: some Widget {
        ChatsWidget()
        QuickWidget()
        if #available(iOSApplicationExtension 16.2, *) {
            AgentLiveActivityWidget()
        }
    }
}

// MARK: - Snapshot

struct WidgetChat: Decodable, Identifiable {
    let id: String
    let title: String
    let updatedAt: Date
    let pinned: Bool
}

struct WidgetSnapshot: Decodable {
    let generatedAt: Date
    let chats: [WidgetChat]
}

enum WidgetSnapshotStore {
    static let appGroupID = "group.dfbc88d056a46f1b.1"
    static let fileName = "widget-snapshot.json"

    static func load() -> WidgetSnapshot? {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupID
        ) else { return nil }
        guard let data = try? Data(contentsOf: container.appendingPathComponent(fileName)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }
}

struct WidgetContainerBackground: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(.fill.tertiary, for: .widget)
        } else {
            content
        }
    }
}

// MARK: - Chats

struct ChatsEntry: TimelineEntry {
    let date: Date
    let chats: [WidgetChat]
}

struct ChatsProvider: TimelineProvider {
    func placeholder(in context: Context) -> ChatsEntry {
        ChatsEntry(date: Date(), chats: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (ChatsEntry) -> Void) {
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ChatsEntry>) -> Void) {
        completion(Timeline(entries: [current()], policy: .after(Date().addingTimeInterval(600))))
    }

    private func current() -> ChatsEntry {
        ChatsEntry(date: Date(), chats: WidgetSnapshotStore.load()?.chats ?? [])
    }
}

struct ChatsWidgetView: View {
    let entry: ChatsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.caption2)
                Text("最近对话")
                    .font(.caption2.weight(.semibold))
            }
            if entry.chats.isEmpty {
                Text("暂无对话")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entry.chats.prefix(5)) { chat in
                    HStack(spacing: 4) {
                        if chat.pinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 8))
                                .foregroundStyle(.orange)
                        }
                        Text(chat.title)
                            .font(.caption2)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .modifier(WidgetContainerBackground())
    }
}

struct ChatsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MinisChats", provider: ChatsProvider()) { entry in
            ChatsWidgetView(entry: entry)
        }
        .configurationDisplayName("最近对话")
        .description("显示最近的对话列表")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Quick

struct QuickEntry: TimelineEntry {
    let date: Date
    let chats: [WidgetChat]
}

struct QuickProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickEntry {
        QuickEntry(date: Date(), chats: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickEntry) -> Void) {
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickEntry>) -> Void) {
        completion(Timeline(entries: [current()], policy: .after(Date().addingTimeInterval(600))))
    }

    private func current() -> QuickEntry {
        QuickEntry(date: Date(), chats: WidgetSnapshotStore.load()?.chats ?? [])
    }
}

struct QuickWidgetView: View {
    let entry: QuickEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(entry.chats.count)")
                .font(.system(size: 32, weight: .semibold, design: .rounded))
            Text("个对话")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let latest = entry.chats.first {
                Text(latest.title)
                    .font(.caption2)
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .modifier(WidgetContainerBackground())
    }
}

struct QuickWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MinisQuick", provider: QuickProvider()) { entry in
            QuickWidgetView(entry: entry)
        }
        .configurationDisplayName("对话概览")
        .description("显示对话数量与最新一条")
        .supportedFamilies([.systemSmall])
    }
}
