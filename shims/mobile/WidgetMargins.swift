// The widget configuration initializers, wrapped to note which widget is being drawn (WidgetMargins.c).
// rewrite_app.py renames a widget's imports of the two WidgetKit initializers to these (same signature).
import SwiftUI
import WidgetKit

#if ENCORE_IOS15
@_silgen_name("encore_widget_configured") private func encoreWidgetConfigured(_ kind: UnsafePointer<CChar>)
@_silgen_name("encore_widget_rendering") private func encoreWidgetRendering(_ kind: UnsafePointer<CChar>)

func encoreTrackedWidget<Entry, Content>(_ kind: String, _ content: @escaping (Entry) -> Content) -> (Entry) -> Content {
    kind.withCString { encoreWidgetConfigured($0) }
    return { entry in
        kind.withCString { encoreWidgetRendering($0) }
        return content(entry)
    }
}
#endif

extension StaticConfiguration {
    @_silgen_name("$encoreStaticConfiguration")
    public init<Provider: TimelineProvider>(encoreKind kind: String, provider: Provider,
            @ViewBuilder content: @escaping (Provider.Entry) -> Content) {
        self.init(kind: kind, provider: provider, content: encoreTrackedWidget(kind, content))
    }
}

extension IntentConfiguration {
    @_silgen_name("$encoreIntentConfiguration")
    public init<Provider: IntentTimelineProvider>(encoreKind kind: String, intent: Intent.Type, provider: Provider,
            @ViewBuilder content: @escaping (Provider.Entry) -> Content) where Provider.Intent == Intent {
        self.init(kind: kind, intent: intent, provider: provider, content: encoreTrackedWidget(kind, content))
    }
}
