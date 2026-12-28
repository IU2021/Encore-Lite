// Typed forwarding for ToolbarContent wrappers whose concrete content type is only known at runtime (iOS 15).
// SwiftUI hands over the attribute holding the wrapper; the boxed content's native _makeContent builds the toolbar items.
import SwiftUI

public class EncoreToolbarContentBase {
    nonisolated func make(_ content: _GraphValue<EncoreToolbarItemsContent>,
                          _ inputs: _GraphInputs,
                          _ resolved: inout _ToolbarItemList) { fatalError() }
}

final class EncoreToolbarBox<Base: ToolbarContent>: EncoreToolbarContentBase {
    let base: Base
    init(_ base: Base) { self.base = base }

    override func make(_ content: _GraphValue<EncoreToolbarItemsContent>,
                       _ inputs: _GraphInputs,
                       _ resolved: inout _ToolbarItemList) {
        Base._makeContent(content: content[\.[EncoreToolbarKey<Base>()]], inputs: inputs, resolved: &resolved)
    }
}

private struct EncoreToolbarKey<Base: ToolbarContent>: Hashable {}

@frozen public struct EncoreToolbarItemsContent: CustomizableToolbarContent {
    @usableFromInline nonisolated(unsafe) var storage: AnyObject

    init<Base: ToolbarContent>(_ base: Base) {
        storage = EncoreToolbarBox(base)
    }

    init(storage: AnyObject) {
        self.storage = storage
    }

    fileprivate subscript<Base: ToolbarContent>(content: EncoreToolbarKey<Base>) -> Base {
        (storage as! EncoreToolbarBox<Base>).base
    }

    // The type is only in the value. SwiftUI hands over the attribute that holds it, and AttributeGraph has it computed.
    nonisolated public static func _makeContent(content: _GraphValue<EncoreToolbarItemsContent>,
                                                inputs: _GraphInputs,
                                                resolved: inout _ToolbarItemList) {
        (graphValue(content).storage as! EncoreToolbarContentBase).make(content, inputs, &resolved)
    }

    public typealias Body = Never
    public var body: Never { return fatalError() }
}

@_silgen_name("encore_graph_value") private func encoreGetGraphValue(_ attribute: UInt32, _ type: Any.Type) -> UnsafeRawPointer

private func graphValue<Value>(_ value: _GraphValue<Value>) -> Value {
    precondition(MemoryLayout<_GraphValue<Value>>.size == 4)
    return encoreGetGraphValue(unsafeBitCast(value, to: UInt32.self), Value.self)
        .assumingMemoryBound(to: Value.self).pointee
}
