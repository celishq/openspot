import Foundation

struct BoundRun: Sendable {
    let binding: Manifest.Binding
    let action: String
    let inputs: [TextBlock.Field]
    let out: String?
    let stdin: String?
    var hasStdin = false
    var stream: any ByteStream = DataStream()
    var output: CommandOutput?

    var name: String {
        "\(binding.name).\(action)"
    }

    func given(for action: Manifest.Action) async -> [TextBlock.Field] {
        guard let stdin, stdin != action.pipeInput?.name else { return inputs }
        let text = await stream.text()
        return inputs + [.init(key: stdin, value: text.hasSuffix("\n") ? String(text.dropLast()) : text)]
    }

    func pipe(for action: Manifest.Action) throws -> CallPipe? {
        let input = action.pipeInput
        let output = action.pipeOutput
        guard input != nil || output != nil else { return nil }
        if let input, let stdin, stdin != input.name {
            throw SpotError.fault("\(action.id) takes stdin as its pipe input \(input.name), so --stdin cannot give it to \(stdin).")
        }
        if let input, input.isRequired, !hasStdin {
            throw SpotError.fault("\(action.id) needs \(input.name), which is a pipe. Pipe bytes into it, such as cat picture.png | openspot run \(name).")
        }
        return CallPipe(input: input == nil ? nil : hasStdin ? stream : DataStream(), output: output == nil ? nil : self.output)
    }
}
