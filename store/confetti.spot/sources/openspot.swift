import Foundation

/// Runs `openspot` with these words in this program's process group, hands it the bytes on its stdin, and gives back its
/// status, what it printed and its errors.
func openspot(_ words: [String], input: Data = Data()) -> (status: Int32, output: Data, errors: Data) {
    var ends: [[Int32]] = [[0, 0], [0, 0], [0, 0]]
    guard ends.indices.allSatisfy({ pipe(&ends[$0]) == 0 }) else { return (1, Data(), Data()) }
    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    for (fd, end) in [ends[0][0], ends[1][1], ends[2][1]].enumerated() { posix_spawn_file_actions_adddup2(&actions, end, Int32(fd)) }
    for end in ends.joined() { posix_spawn_file_actions_addclose(&actions, end) }
    let arguments = (["openspot"] + words).map { strdup($0) } + [nil]
    var process: pid_t = 0
    let spawned = posix_spawnp(&process, "openspot", &actions, nil, arguments, environ)
    posix_spawn_file_actions_destroy(&actions)
    arguments.forEach { free($0) }
    [ends[0][0], ends[1][1], ends[2][1]].forEach { close($0) }
    let given = FileHandle(fileDescriptor: ends[0][1], closeOnDealloc: true)
    let printed = FileHandle(fileDescriptor: ends[1][0], closeOnDealloc: true)
    let failed = FileHandle(fileDescriptor: ends[2][0], closeOnDealloc: true)
    guard spawned == 0 else { return (127, Data(), Data("Openspot cannot run `openspot`.\n".utf8)) }
    var errors = Data()
    let reading = DispatchGroup()
    DispatchQueue.global().async(group: reading) { errors = failed.readDataToEndOfFile() }
    try? given.write(contentsOf: input)
    try? given.close()
    let output = printed.readDataToEndOfFile()
    reading.wait()
    var status: Int32 = 0
    waitpid(process, &status, 0)
    return (status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + status & 0x7f, output, errors)
}
