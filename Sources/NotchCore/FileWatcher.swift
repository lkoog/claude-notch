import CoreServices
import Foundation

/// Watches folders recursively with FSEvents and calls `onChange` on the main queue with the changed file paths.
/// FSEvents coalesces bursts (latency), so a busy session writing many lines costs one callback.
public final class FileWatcher {
    private var stream: FSEventStreamRef?
    private let onChange: ([String]) -> Void

    public init(paths: [URL], latency: TimeInterval = 0.3, onChange: @escaping ([String]) -> Void) {
        self.onChange = onChange
        var ctx = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                       retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, count, paths, _, _ in
            guard let info else { return }
            // Without kFSEventStreamCreateFlagUseCFTypes, paths is a C array of C strings.
            let cPaths = paths.assumingMemoryBound(to: UnsafePointer<CChar>.self)
            let changed = (0..<count).map { String(cString: cPaths[$0]) }
            Unmanaged<FileWatcher>.fromOpaque(info).takeUnretainedValue().onChange(changed)
        }
        stream = FSEventStreamCreate(nil, callback, &ctx, paths.map(\.path) as CFArray,
                                     FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency,
                                     FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer))
        if let stream {
            FSEventStreamSetDispatchQueue(stream, .main)
            FSEventStreamStart(stream)
        }
    }

    deinit {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }
}
