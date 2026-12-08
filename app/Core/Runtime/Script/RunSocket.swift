import Foundation
import Synchronization

final class RunSocket: @unchecked Sendable {
    private static let count = Mutex(0)

    let path: String
    private let source: any DispatchSourceRead

    init?(serve: @escaping @Sendable (Int32) -> Void) {
        let number = Self.count.withLock { count in
            count += 1
            return count
        }
        mkdir(SocketPath.folder, 0o700)
        var info = stat()
        guard lstat(SocketPath.folder, &info) == 0, info.st_mode & S_IFMT == S_IFDIR, info.st_uid == getuid() else { return nil }
        path = SocketPath.folder + "/run-\(getpid())-\(number).socket"
        guard let address = SocketPath.address(of: path) else { return nil }
        unlink(path)
        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        guard listener >= 0 else { return nil }
        let bound = withUnsafePointer(to: address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(listener, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard bound == 0, chmod(path, 0o600) == 0, listen(listener, 64) == 0 else {
            Darwin.close(listener)
            return nil
        }
        _ = fcntl(listener, F_SETFD, FD_CLOEXEC)
        _ = fcntl(listener, F_SETFL, O_NONBLOCK)
        source = DispatchSource.makeReadSource(fileDescriptor: listener, queue: DispatchQueue(label: "dev.openspot.run"))
        source.setEventHandler {
            while case let connection = accept(listener, nil, nil), connection >= 0 {
                _ = fcntl(connection, F_SETFD, FD_CLOEXEC)
                SocketOption.quiet(connection)
                serve(connection)
            }
        }
        source.setCancelHandler { Darwin.close(listener) }
        source.resume()
    }

    func close() {
        source.cancel()
        unlink(path)
    }
}
