import Foundation
import Synchronization

final class SiteProxy: Sendable {
    struct Pass: Equatable, Sendable {
        let port: UInt16
        let token: String

        var address: String {
            "http://\(token):site@127.0.0.1:\(port)"
        }

        var variables: [String: String] {
            Dictionary(uniqueKeysWithValues: ["http_proxy", "https_proxy", "HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "all_proxy"].map { ($0, address) })
        }
    }

    static let shared = SiteProxy()
    static let passLimit = 256
    private static let headLimit = 16 * 1024

    private struct State {
        var port: UInt16?
        var passes: [String: SiteReach] = [:]
        var order: [String] = []
    }

    private let state = Mutex(State())

    func pass(for sites: [String]) -> Pass? {
        guard let port = open() else { return nil }
        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        state.withLock { state in
            state.passes[token] = .sites(Set(sites))
            state.order.append(token)
            if state.order.count > Self.passLimit { state.passes[state.order.removeFirst()] = nil }
        }
        return Pass(port: port, token: token)
    }

    func end(_ pass: Pass) {
        state.withLock { state in
            state.passes[pass.token] = nil
            state.order.removeAll { $0 == pass.token }
        }
    }

    private func open() -> UInt16? {
        state.withLock { state in
            if let port = state.port { return port }
            let socket = Darwin.socket(AF_INET, SOCK_STREAM, 0)
            guard socket >= 0 else { return nil }
            var address = sockaddr_in()
            address.sin_family = sa_family_t(AF_INET)
            address.sin_addr.s_addr = inet_addr("127.0.0.1")
            address.sin_port = 0
            var size = socklen_t(MemoryLayout<sockaddr_in>.size)
            let bound = withUnsafeMutablePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(socket, $0, size) == 0 && Darwin.listen(socket, 64) == 0 && getsockname(socket, $0, &size) == 0 }
            }
            guard bound else {
                close(socket)
                return nil
            }
            let port = UInt16(bigEndian: address.sin_port)
            state.port = port
            Thread.detachNewThread { [self] in accept(on: socket) }
            return port
        }
    }

    private func accept(on socket: Int32) {
        while true {
            let client = Darwin.accept(socket, nil, nil)
            guard client >= 0 else {
                if errno == EINTR { continue }
                return
            }
            Thread.detachNewThread { [self] in serve(client) }
        }
    }

    private func serve(_ client: Int32) {
        defer { close(client) }
        var head = Data()
        while head.range(of: Data("\r\n\r\n".utf8)) == nil {
            guard head.count < Self.headLimit, let more = Self.read(client), !more.isEmpty else { return }
            head.append(more)
        }
        guard let end = head.range(of: Data("\r\n\r\n".utf8)) else { return }
        let lines = String(decoding: head[..<end.lowerBound], as: UTF8.self).components(separatedBy: "\r\n")
        let rest = head[end.upperBound...]
        let parts = (lines.first ?? "").split(separator: " ").map(String.init)
        guard parts.count == 3 else { return Self.answer(client, 400, "Openspot's proxy reads only a request.") }
        let token = Self.token(in: lines)
        guard let token, let sites = state.withLock({ $0.passes[token] }) else {
            return Self.answer(client, 407, "Openspot's proxy serves only a spot that lists its sites.")
        }
        let isTunnel = parts[0] == "CONNECT"
        guard let (host, port) = isTunnel ? Self.place(parts[1], port: 443) : URL(string: parts[1]).flatMap({ url in url.host.map { ($0, UInt16(url.port ?? 80)) } }) else {
            return Self.answer(client, 400, "Openspot's proxy needs the address of a site.")
        }
        guard sites.allows(host) else {
            return Self.answer(client, 403, "Openspot keeps this spot from reaching \(host). Add it to [uses.network] in its spot.toml.")
        }
        let server = Self.connect(host, port)
        guard server >= 0 else { return Self.answer(client, 502, "Openspot cannot reach \(host).") }
        defer { close(server) }
        if isTunnel {
            Self.write(client, Data("HTTP/1.1 200 Connection established\r\n\r\n".utf8))
        } else {
            let head = [parts[0] + " " + Self.target(of: parts[1]) + " " + parts[2]] + Self.forwarded(lines.dropFirst()) + ["Connection: close"]
            Self.write(server, Data((head.joined(separator: "\r\n") + "\r\n\r\n").utf8))
        }
        if !rest.isEmpty { Self.write(server, Data(rest)) }
        Self.pump(client, server)
    }

    private static func target(of address: String) -> String {
        guard let scheme = address.range(of: "://") else { return address }
        let target = address[scheme.upperBound...].drop { !"/?#".contains($0) }.prefix { $0 != "#" }
        return target.hasPrefix("/") ? String(target) : "/" + target
    }

    private static func forwarded(_ headers: ArraySlice<String>) -> [String] {
        let named = headers.map { line in
            (name: line.prefix { $0 != ":" }.trimmingCharacters(in: .whitespaces).lowercased(), line: line)
        }
        let listed = named.filter { $0.name == "connection" }.flatMap { header in
            header.line.drop { $0 != ":" }.dropFirst().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        }
        let own = Set(listed).union(["connection", "keep-alive", "upgrade"])
        return named.filter { !own.contains($0.name) && !$0.name.hasPrefix("proxy-") }.map(\.line)
    }

    private static func token(in lines: [String]) -> String? {
        for line in lines.dropFirst() {
            let pair = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pair.count == 2, pair[0].lowercased() == "proxy-authorization" else { continue }
            let words = pair[1].split(separator: " ")
            guard words.count == 2, words[0].lowercased() == "basic", let data = Data(base64Encoded: String(words[1])) else { return nil }
            return String(decoding: data, as: UTF8.self).split(separator: ":").first.map(String.init)
        }
        return nil
    }

    private static func place(_ text: String, port: UInt16) -> (String, UInt16)? {
        let pair = text.split(separator: ":")
        guard let host = pair.first, !host.isEmpty else { return nil }
        return (String(host), pair.count > 1 ? UInt16(pair[1]) ?? port : port)
    }

    private static func connect(_ host: String, _ port: UInt16) -> Int32 {
        var hints = addrinfo(ai_flags: 0, ai_family: AF_UNSPEC, ai_socktype: SOCK_STREAM, ai_protocol: 0, ai_addrlen: 0, ai_canonname: nil, ai_addr: nil, ai_next: nil)
        var found: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, String(port), &hints, &found) == 0, let first = found else { return -1 }
        defer { freeaddrinfo(first) }
        var next: UnsafeMutablePointer<addrinfo>? = first
        while let info = next {
            let socket = Darwin.socket(info.pointee.ai_family, info.pointee.ai_socktype, info.pointee.ai_protocol)
            if socket >= 0 {
                if Darwin.connect(socket, info.pointee.ai_addr, info.pointee.ai_addrlen) == 0 { return socket }
                close(socket)
            }
            next = info.pointee.ai_next
        }
        return -1
    }

    private static func answer(_ client: Int32, _ code: Int, _ line: String) {
        let reasons = [400: "Bad Request", 403: "Forbidden", 407: "Proxy Authentication Required", 502: "Bad Gateway"]
        let body = line + "\n"
        write(client, Data("HTTP/1.1 \(code) \(reasons[code] ?? "Error")\r\nContent-Type: text/plain\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)".utf8))
    }

    private static func read(_ socket: Int32) -> Data? {
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        let count = buffer.withUnsafeMutableBytes { Darwin.read(socket, $0.baseAddress, $0.count) }
        return count < 0 ? nil : Data(buffer.prefix(count))
    }

    private static func write(_ socket: Int32, _ data: Data) {
        data.withUnsafeBytes { bytes in
            var sent = 0
            while sent < bytes.count {
                let count = Darwin.write(socket, bytes.baseAddress! + sent, bytes.count - sent)
                if count <= 0 { return }
                sent += count
            }
        }
    }

    private static func pump(_ one: Int32, _ other: Int32) {
        var fds = [pollfd(fd: one, events: Int16(POLLIN), revents: 0), pollfd(fd: other, events: Int16(POLLIN), revents: 0)]
        while poll(&fds, 2, -1) > 0 {
            for (index, fd) in fds.enumerated() where fd.revents != 0 {
                guard let data = read(fd.fd), !data.isEmpty else { return }
                write(index == 0 ? other : one, data)
            }
        }
    }
}
