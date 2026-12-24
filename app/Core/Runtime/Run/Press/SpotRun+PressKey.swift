import Foundation

extension SpotRun {
    func pressKey(_ call: String, values: [String] = [], as press: Press = .stays) {
        let held = scriptMode.keepsState ? calls.count { $0.key == Self.globalKey } : 0
        if waitingKeys.count + held < Self.waitingLimit {
            waitingKeys.append((Message(call, inputs: values.map { .init(key: Self.valueInput, value: $0) }), press))
        } else if held > 0 {
            onReport(.toast("\(spot.name) is still busy with \(Self.waitingLimit) presses, so Openspot dropped this one. Wait for one to end, then press again."))
        }
        startWaitingKey()
    }

    func trigger(_ message: Message, key: String, install: InstallGrant? = nil, isPressed: Bool = false, chain: [String] = [], ended: ((ScriptCall.End) -> Void)? = nil) {
        if !send(Call(message: message, key: key, purpose: .act(Act(showsAfter: false, ended: ended)), chain: chain, isPressed: isPressed, install: install)) { ended?(.stopped) }
    }

    func startWaitingKey() {
        while !waitingKeys.isEmpty, scriptMode.keepsState || running(Self.globalKey) == nil {
            let (message, press) = waitingKeys.removeFirst()
            act(message, key: Self.globalKey, as: Act(press: press))
        }
    }
}
