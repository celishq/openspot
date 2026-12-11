import Foundation
import JavaScriptCore

extension JSValue {
    var bytes: Data? {
        let context = self.context.jsGlobalContextRef
        guard JSValueGetTypedArrayType(context, jsValueRef, nil) == kJSTypedArrayTypeUint8Array, let object = JSValueToObject(context, jsValueRef, nil) else { return nil }
        let count = JSObjectGetTypedArrayByteLength(context, object, nil)
        guard count > 0, let start = JSObjectGetTypedArrayBytesPtr(context, object, nil) else { return Data() }
        return Data(bytes: start + JSObjectGetTypedArrayByteOffset(context, object, nil), count: count)
    }

    convenience init?(bytes: Data, in context: JSContext) {
        guard let array = JSObjectMakeTypedArray(context.jsGlobalContextRef, kJSTypedArrayTypeUint8Array, bytes.count, nil) else { return nil }
        if !bytes.isEmpty, let start = JSObjectGetTypedArrayBytesPtr(context.jsGlobalContextRef, array, nil) {
            bytes.copyBytes(to: start.assumingMemoryBound(to: UInt8.self), count: bytes.count)
        }
        self.init(jsValueRef: array, in: context)
    }
}
