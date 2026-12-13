import Darwin

enum SocketRights {
    private static let room = 8
    private static let header = MemoryLayout<cmsghdr>.size
    private static let size = MemoryLayout<Int32>.size

    static func send(_ bytes: [UInt8], descriptors: [Int32], on socket: Int32) -> Int {
        var control = [UInt8](repeating: 0, count: header + descriptors.count * size)
        control.withUnsafeMutableBytes { raw in
            raw.storeBytes(of: cmsghdr(cmsg_len: socklen_t(raw.count), cmsg_level: SOL_SOCKET, cmsg_type: SCM_RIGHTS), as: cmsghdr.self)
            for (index, descriptor) in descriptors.enumerated() { raw.storeBytes(of: descriptor, toByteOffset: header + index * size, as: Int32.self) }
        }
        var data = bytes
        while true {
            let sent = exchange(socket, &data, &control) { sendmsg($0, $1, 0) }.count
            if sent >= 0 || errno != EINTR { return sent }
        }
    }

    static func receive(on socket: Int32, into buffer: inout [UInt8]) -> (count: Int, descriptors: [Int32]) {
        var control = [UInt8](repeating: 0, count: header + room * size)
        let (count, length) = exchange(socket, &buffer, &control) { recvmsg($0, $1, 0) }
        let kept = errno
        defer { errno = kept }
        var descriptors: [Int32] = []
        var offset = 0
        while offset + header <= length {
            let found = control.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: cmsghdr.self) }
            let end = Int(found.cmsg_len)
            guard end >= header, offset + end <= length else { break }
            if found.cmsg_level == SOL_SOCKET, found.cmsg_type == SCM_RIGHTS {
                for place in stride(from: offset + header, to: offset + end, by: size) {
                    descriptors.append(control.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: place, as: Int32.self) })
                }
            }
            offset += (end + size - 1) / size * size
        }
        for descriptor in descriptors { _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC) }
        return (count, descriptors)
    }

    private static func exchange(_ socket: Int32, _ data: inout [UInt8], _ control: inout [UInt8], _ call: (Int32, UnsafeMutablePointer<msghdr>) -> Int) -> (count: Int, length: Int) {
        data.withUnsafeMutableBytes { data in
            control.withUnsafeMutableBytes { control in
                var vector = iovec(iov_base: data.baseAddress, iov_len: data.count)
                return withUnsafeMutablePointer(to: &vector) { vector in
                    var message = msghdr(msg_name: nil, msg_namelen: 0, msg_iov: vector, msg_iovlen: 1, msg_control: control.baseAddress, msg_controllen: socklen_t(control.count), msg_flags: 0)
                    let count = call(socket, &message)
                    return (count, count < 0 ? 0 : Int(message.msg_controllen))
                }
            }
        }
    }
}
