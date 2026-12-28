// iOS 16 SwiftUI APIs needed by apps built for iOS 16 on iOS 15.6.
// Compiled only into EncoreSwiftUIMissing for iOS 15 (module ABI SwiftUI).
import SwiftUI
import UIKit

// MARK: - Navigation

@available(iOS 16.0, *)
public struct NavigationPath: Equatable {
    struct Element {
        let value: Any
        let hashable: AnyHashable
    }
    var elements: [Element] = []

    public init() {}
    public init<S: Sequence>(_ elements: S) where S.Element: Hashable {
        for element in elements { append(element) }
    }
    public var count: Int { elements.count }
    public var isEmpty: Bool { elements.isEmpty }
    public mutating func append<V: Hashable>(_ value: V) {
        elements.append(Element(value: value, hashable: AnyHashable(value)))
    }
    public mutating func removeLast(_ k: Int = 1) {
        guard k > 0 else { return }
        elements.removeLast(min(k, elements.count))
    }
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.elements.map(\.hashable) == rhs.elements.map(\.hashable)
    }
}

final class EncoreNavigationRegistry {
    private var builders: [ObjectIdentifier: (Any) -> AnyView] = [:]

    func register<D: Hashable, C: View>(_ type: D.Type, destination: @escaping (D) -> C) {
        builders[ObjectIdentifier(type)] = { value in AnyView(destination(value as! D)) }
    }

    func destination(for value: Any) -> AnyView? {
        builders[ObjectIdentifier(type(of: value))]?(value)
    }
}

private struct EncoreNavigationRegistryKey: EnvironmentKey {
    static var defaultValue: EncoreNavigationRegistry? { nil }
}

extension EnvironmentValues {
    var encoreNavigationRegistry: EncoreNavigationRegistry? {
        get { self[EncoreNavigationRegistryKey.self] }
        set { self[EncoreNavigationRegistryKey.self] = newValue }
    }
}

private struct EncoreNavigationDestinationModifier<D: Hashable, C: View>: ViewModifier {
    let dataType: D.Type
    let destination: (D) -> C
    @Environment(\.encoreNavigationRegistry) private var registry

    func body(content: Content) -> some View {
        registry?.register(dataType, destination: destination)
        return content
    }
}

private struct EncoreNavigationStackHost<Root: View>: View {
    let root: Root
    let registry: EncoreNavigationRegistry
    let pathCount: () -> Int
    let pathElement: (Int) -> Any?
    let pathPop: (Int) -> Void
    let depth: Int

    private var activeBinding: Binding<Bool> {
        Binding(get: { pathCount() > depth }, set: { active in
            if !active { pathPop(depth) }
        })
    }

    private var linkView: some View {
        NavigationLink(destination: AnyView(EncoreNavigationStackHost(root: root, registry: registry, pathCount: pathCount,
                                                                      pathElement: pathElement, pathPop: pathPop, depth: depth + 1)),
                       isActive: activeBinding) {
            EmptyView()
        }
    }

    var body: some View {
        Group {
            if depth == 0 {
                root.background(linkView)
            } else if let element = pathElement(depth - 1), let destination = registry.destination(for: element) {
                destination.background(linkView)
            } else {
                EmptyView().background(linkView)
            }
        }
    }
}

@available(iOS 16.0, *)
@MainActor @preconcurrency public struct NavigationStack<Data, Root>: View where Root: View {
    let root: Root
    let pathCount: () -> Int
    let pathElement: (Int) -> Any?
    let pathPop: (Int) -> Void
    @State private var registry = EncoreNavigationRegistry()

    private init(root: Root, pathCount: @escaping () -> Int, pathElement: @escaping (Int) -> Any?, pathPop: @escaping (Int) -> Void) {
        self.root = root
        self.pathCount = pathCount
        self.pathElement = pathElement
        self.pathPop = pathPop
    }

    @MainActor public init(@ViewBuilder root: () -> Root) where Data == NavigationPath {
        self.init(root: root(), pathCount: { 0 }, pathElement: { _ in nil }, pathPop: { _ in })
    }

    @MainActor public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) where Data == NavigationPath {
        self.init(root: root(),
                  pathCount: { path.wrappedValue.count },
                  pathElement: { index in
                      let values = path.wrappedValue.elements
                      guard index >= 0 && index < values.count else { return nil }
                      return values[index].value
                  },
                  pathPop: { remaining in
                      var copy = path.wrappedValue
                      while copy.count > remaining { copy.removeLast() }
                      path.wrappedValue = copy
                  })
    }

    @MainActor public init(path: Binding<Data>, @ViewBuilder root: () -> Root) where Data: MutableCollection, Data: RandomAccessCollection, Data: RangeReplaceableCollection, Data.Element: Hashable {
        self.init(root: root(),
                  pathCount: { path.wrappedValue.count },
                  pathElement: { index in
                      let values = path.wrappedValue
                      guard index >= 0 && index < values.count else { return nil }
                      let position = values.index(values.startIndex, offsetBy: index)
                      return values[position]
                  },
                  pathPop: { remaining in
                      var values = path.wrappedValue
                      guard values.count > remaining else { return }
                      for _ in remaining..<values.count { values.removeLast() }
                      path.wrappedValue = values
                  })
    }

    public var body: some View {
        NavigationView {
            EncoreNavigationStackHost(root: root, registry: registry, pathCount: pathCount, pathElement: pathElement,
                                      pathPop: pathPop, depth: 0)
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .environment(\.encoreNavigationRegistry, registry)
    }
}

@available(iOS 16.0, *)
@MainActor @preconcurrency public struct NavigationSplitView<Sidebar, Content, Detail>: View where Sidebar: View, Content: View, Detail: View {
    let sidebar: Sidebar
    let detail: Detail

    public init(@ViewBuilder sidebar: () -> Sidebar, @ViewBuilder detail: () -> Detail) where Content == EmptyView {
        self.sidebar = sidebar()
        self.detail = detail()
    }

    public var body: some View {
        NavigationView { sidebar }
    }
}

// MARK: - LabeledContent

@available(iOS 16.0, *)
public struct LabeledContent<Label, Content> {
    let label: Label
    let content: Content

    init(label: Label, content: Content) {
        self.label = label
        self.content = content
    }
}

@available(iOS 16.0, *)
extension LabeledContent: View where Label: View, Content: View {
    @MainActor @preconcurrency public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            label
            Spacer(minLength: 8)
            content
        }
    }

    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(label: label(), content: content())
    }
}

@available(iOS 16.0, *)
extension LabeledContent where Label == Text, Content: View {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(label: Text(titleKey), content: content())
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(label: Text(title), content: content())
    }
}

@available(iOS 16.0, *)
extension LabeledContent where Label == Text, Content == Text {
    public init<S: StringProtocol>(_ titleKey: LocalizedStringKey, value: S) {
        self.init(label: Text(titleKey), content: Text(value))
    }
    @_disfavoredOverload public init<S1: StringProtocol, S2: StringProtocol>(_ title: S1, value: S2) {
        self.init(label: Text(title), content: Text(value))
    }
}

// MARK: - Toolbar

@available(iOS 16.0, *)
public struct ToolbarPlacement {
    let kind: UInt8
    public static var automatic: Self { Self(kind: 0) }
    public static var navigationBar: Self { Self(kind: 1) }
    public static var tabBar: Self { Self(kind: 2) }
    public static var bottomBar: Self { Self(kind: 3) }
}

@available(iOS 16.0, *)
public struct EncoreSharedBackgroundToolbarContent<Base: ToolbarContent>: ToolbarContent {
    let base: Base
    public var body: Base { return base }
}

@available(iOS 16.0, *)
extension ToolbarContent {
    nonisolated public func sharedBackgroundVisibility(_ visibility: Visibility) -> some ToolbarContent {
        EncoreSharedBackgroundToolbarContent(base: self)
    }
}

@available(iOS 16.0, *)
extension ToolbarContentBuilder {
    public static func buildEither<TrueContent: ToolbarContent, FalseContent: ToolbarContent>(first: TrueContent) -> _ConditionalContent<TrueContent, FalseContent> {
        _ConditionalContent(_storage: .trueContent(first))
    }
    public static func buildEither<TrueContent: ToolbarContent, FalseContent: ToolbarContent>(second: FalseContent) -> _ConditionalContent<TrueContent, FalseContent> {
        _ConditionalContent(_storage: .falseContent(second))
    }
}

// MARK: - View modifiers and environment

@available(iOS 16.0, *)
extension View {
    nonisolated public func toolbarBackground<S: ShapeStyle>(_ style: S, for bars: ToolbarPlacement...) -> some View { self }
    nonisolated public func toolbarBackground(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { self }
    nonisolated public func toolbarColorScheme(_ colorScheme: ColorScheme?, for bars: ToolbarPlacement...) -> some View { self }
    nonisolated public func scrollContentBackground(_ visibility: Visibility) -> some View { self }
    nonisolated public func persistentSystemOverlays(_ visibility: Visibility) -> some View { self }

    nonisolated public func navigationDestination<D: Hashable, C: View>(for data: D.Type,
                                                                         @ViewBuilder destination: @escaping (D) -> C) -> some View {
        modifier(EncoreNavigationDestinationModifier(dataType: data, destination: destination))
    }
}

private struct EncoreTintKey: EnvironmentKey {
    static var defaultValue: AnyShapeStyle? { nil }
}

@available(iOS 16.0, *)
extension EnvironmentValues {
    public var tint: AnyShapeStyle? {
        get { self[EncoreTintKey.self] }
        set { self[EncoreTintKey.self] = newValue }
    }
}

@available(iOS 16.0, *)
extension UIViewRepresentable {
    @MainActor @preconcurrency public func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIViewType, context: Context) -> CGSize? { nil }
}

@available(iOS 16.0, *)
extension UIViewControllerRepresentable {
    @MainActor @preconcurrency public func sizeThatFits(_ proposal: ProposedViewSize, uiViewController: UIViewControllerType, context: Context) -> CGSize? { nil }
}
