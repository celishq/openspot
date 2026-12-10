import Foundation

struct BoundRun: Sendable {
    let binding: Manifest.Binding
    let action: String
    let inputs: [TextBlock.Field]
    let out: String?
    let stdin: (name: String, read: @Sendable () async -> String)?
    var isPiped = false
    var inputChunk: (@Sendable () async -> Data?)?
    var output: CommandOutput?

    var name: String {
        "\(binding.name).\(action)"
    }

    func given(for action: Manifest.Action) async -> [TextBlock.Field] {
        guard let stdin, stdin.name != action.pipeInput?.name else { return inputs }
        let text = await stdin.read()
        return inputs + [.init(key: stdin.name, value: text.hasSuffix("\n") ? String(text.dropLast()) : text)]
    }

    func pipe(for action: Manifest.Action) throws -> CallPipe? {
        let input = action.pipeInput
        let output = action.pipeOutput
        guard input != nil || output != nil else { return nil }
        if let input, let stdin, stdin.name != input.name {
            throw SpotError.fault("\(action.id) takes stdin as its pipe input \(input.name), so --stdin cannot give it to \(stdin.name).")
        }
        if let input, input.isRequired, !isPiped {
            throw SpotError.fault("\(action.id) needs \(input.name), which is a pipe. Pipe bytes into it, such as cat picture.png | openspot run \(name).")
        }
        let next: (@Sendable () async -> Data?)? = isPiped ? inputChunk : nil
        let empty: @Sendable () async -> Data? = { nil }
        return CallPipe(input: input == nil ? nil : next ?? empty, output: output == nil ? nil : self.output)
    }
}
