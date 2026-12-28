// Foundation seam: iOS 16's URL.DirectoryHint and the path-component appending APIs.
// The existing iOS 15.6 appendingPathComponent API does the encoding and trailing slash handling.
import Foundation

extension URL {
    public enum DirectoryHint: Sendable {
        case isDirectory
        case notDirectory
        case checkFileSystem
        case inferFromPath
    }

    private func _encoreIsDirectory(_ hint: URL.EncoreFoundationSeam::DirectoryHint, component: String) -> Bool {
        switch hint {
        case .isDirectory:
            return true
        case .notDirectory:
            return false
        case .checkFileSystem:
            var isDirectory: ObjCBool = false
            let candidate = appendingPathComponent(component, isDirectory: false).path
            if FileManager.default.fileExists(atPath: candidate, isDirectory: &isDirectory) {
                return isDirectory.boolValue
            }
            return component.hasSuffix("/")
        case .inferFromPath:
            return component.hasSuffix("/")
        }
    }

    private func _encoreAppending<S: StringProtocol>(_ component: S, directoryHint: URL.EncoreFoundationSeam::DirectoryHint) -> URL {
        let value = String(component)
        return appendingPathComponent(value, isDirectory: _encoreIsDirectory(directoryHint, component: value))
    }

    public func appending<S: StringProtocol>(path: S, directoryHint: URL.EncoreFoundationSeam::DirectoryHint = .inferFromPath) -> URL {
        _encoreAppending(path, directoryHint: directoryHint)
    }

    public mutating func append<S: StringProtocol>(path: S, directoryHint: URL.EncoreFoundationSeam::DirectoryHint = .inferFromPath) {
        self = appending(path: path, directoryHint: directoryHint)
    }

    public func appending<S: StringProtocol>(component: S, directoryHint: URL.EncoreFoundationSeam::DirectoryHint = .inferFromPath) -> URL {
        _encoreAppending(component, directoryHint: directoryHint)
    }

    public mutating func append<S: StringProtocol>(component: S, directoryHint: URL.EncoreFoundationSeam::DirectoryHint = .inferFromPath) {
        self = appending(component: component, directoryHint: directoryHint)
    }

    private func _encoreAppendingComponents<S: StringProtocol>(_ components: [S],
                                                               directoryHint: URL.EncoreFoundationSeam::DirectoryHint) -> URL {
        guard !components.isEmpty else { return self }
        var result = self
        for component in components.dropLast() {
            result = result.appending(component: String(component), directoryHint: URL.EncoreFoundationSeam::DirectoryHint.isDirectory)
        }
        if let last = components.last {
            result = result.appending(component: String(last), directoryHint: directoryHint)
        }
        return result
    }

    public func appending<S: StringProtocol>(components: S..., directoryHint: URL.EncoreFoundationSeam::DirectoryHint = .inferFromPath) -> URL {
        _encoreAppendingComponents(components, directoryHint: directoryHint)
    }

    public mutating func append<S: StringProtocol>(components: S..., directoryHint: URL.EncoreFoundationSeam::DirectoryHint = .inferFromPath) {
        self = _encoreAppendingComponents(components, directoryHint: directoryHint)
    }
}
