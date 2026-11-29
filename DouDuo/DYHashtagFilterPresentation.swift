import SwiftUI

/// The presenter survives removal of the currently blocked video from the pager.
struct DYHashtagFilterPresentation: ViewModifier {
    private struct Selection: Identifiable {
        let id = UUID()
        let tags: [String]
    }
    @State private var selection: Selection?

    func body(content: Content) -> some View {
        content
            .environment(\.dyManageHashtags, { selection = Selection(tags: $0) })
            .environment(\.dyHashtagFilterPresented, selection != nil)
            .sheet(item: $selection) { value in
                DYHashtagFilterScreen(currentTags: value.tags)
            }
    }
}

extension EnvironmentValues {
    var dyManageHashtags: (([String]) -> Void)? {
        get { self[DYDyManageHashtagsKey.self] }
        set { self[DYDyManageHashtagsKey.self] = newValue }
    }
    var dyHashtagFilterPresented: Bool {
        get { self[DYDyHashtagFilterPresentedKey.self] }
        set { self[DYDyHashtagFilterPresentedKey.self] = newValue }
    }
    var dySearchHashtag: ((String) -> Void)? {
        get { self[DYDySearchHashtagKey.self] }
        set { self[DYDySearchHashtagKey.self] = newValue }
    }
}


struct DYDyManageHashtagsKey: EnvironmentKey {
    static let defaultValue: (([String]) -> Void)? = nil
}

struct DYDyHashtagFilterPresentedKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

struct DYDySearchHashtagKey: EnvironmentKey {
    static let defaultValue: ((String) -> Void)? = nil
}
