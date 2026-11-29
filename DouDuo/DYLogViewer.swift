import SwiftUI
import UIKit

/// 运行日志。
///
/// 日志本身是 DouDuo 原生的 `DDLogWriter` 在写：时间戳在调用处取，落盘走自己的串行队列
/// （注释里写明「滑动起播那一帧不能做磁盘 IO」），所以开不开这个页面都不影响播放性能。
/// 这里只做三件事：按需读文件尾部、过滤、分享/清空。
struct DYLogViewerScreen: View {
    @State private var lines: [String] = []
    @State private var total = 0
    @State private var bytes = 0
    @State private var filter = ""
    @State private var onlyIssues = false
    @State private var loaded = false
    @State private var showShare = false

    private static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("ddlog.txt")
    }
    /// 一次最多读这么多（尾部）。日志可能已经几百 KB，全读进来列表会卡。
    private static let tailBytes = 512 * 1024
    private static let maxRows = 600

    private var shown: [String] {
        var out = Array(lines.reversed())
        if onlyIssues {
            out = out.filter { Self.isIssue($0) }
        }
        let q = filter.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            out = out.filter { $0.localizedCaseInsensitiveContains(q) }
        }
        return Array(out.prefix(Self.maxRows))
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass").foregroundStyle(.secondary)
                    Text(loaded ? "最近 \(lines.count) 行（共 \(total) 行 · \(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))）"
                                : "读取中…")
                        .font(.footnote).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                Toggle("只看疑似异常", isOn: $onlyIssues)
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("过滤关键字，如 DDNLOGIN", text: $filter)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.footnote)
                }
            }

            Section {
                if shown.isEmpty {
                    Text(loaded ? "没有匹配的日志" : "…").foregroundStyle(.secondary)
                } else {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Self.isIssue(line) ? Color.red : Color.primary)
                            .textSelection(.enabled)
                    }
                }
            } footer: {
                Text("日志只写本机 Documents/ddlog.txt，不上传。分享出去的是一整个文件。")
            }
        }
        .navigationTitle("运行日志")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showShare = true } label: { Image(systemName: "square.and.arrow.up") }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { _ = await DDLogWriter.clear(); reload() }
                } label: {
                    Image(systemName: "trash")
                }
            }
            ToolbarItem(placement: .navigationBarLeading) {
                Button { reload() } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .sheet(isPresented: $showShare) {
            DYLogShareSheet(items: [Self.fileURL])
        }
        .onAppear { reload() }
    }

    private func reload() {
        let (text, size) = Self.readTail()
        let all = text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        // 文件很大时只留最后 maxRows 行在内存里，滚动不受影响
        lines = Array(all.suffix(Self.maxRows * 2))
        total = all.count
        bytes = size
        loaded = true
    }

    private static func readTail() -> (String, Int) {
        guard let h = try? FileHandle(forReadingFrom: fileURL) else { return ("", 0) }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        let start = size > UInt64(tailBytes) ? size - UInt64(tailBytes) : 0
        try? h.seek(toOffset: start)
        let data = (try? h.readToEnd()) ?? Data()
        var text = String(decoding: data, as: UTF8.self)
        // 从中间切进去的第一行可能是半行，丢掉
        if start > 0, let nl = text.firstIndex(of: "\n") {
            text = String(text[text.index(after: nl)...])
        }
        return (text, Int(size))
    }

    private static func isIssue(_ s: String) -> Bool {
        let low = s.lowercased()
        return low.contains("error") || low.contains("fail") || low.contains("err ")
            || low.contains("timeout") || low.contains("超时") || low.contains("失败")
            || low.contains("异常") || low.contains("blocked") || low.contains("refused")
    }
}

private struct DYLogShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
