import Foundation

extension SpotsModel {
    var recordingRows: [KeyRow] {
        let cancel = KeyRow("escape", command: nil, shift: nil, words: "Cancel", does: { [self] _ in
            let field = recordsField ? recording : nil
            let wasAsked = recording != nil && askedRecording == recording
            let left = flow.current
            stopRecording()
            if wasAsked, flow.behind != nil, popPage() {
                if let left { runsByID[left.spot]?.forget(route: left.route) }
            } else if let field {
                focusAfterRecording(field)
            }
        })
        return [cancel]
    }
}
