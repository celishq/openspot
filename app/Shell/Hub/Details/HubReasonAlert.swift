import SwiftUI

struct HubReasonAlert: ViewModifier {
    let title: String
    let message: String
    let act: String
    var asksReason = true
    @Binding var isShown: Bool
    let run: (String) -> Void
    @State private var reason = ""

    func body(content: Content) -> some View {
        content
            .onChange(of: isShown) { if isShown { reason = "" } }
            .alert(title, isPresented: $isShown) {
                if asksReason { TextField("Reason", text: $reason) }
                Button(act, role: .destructive) { run(reason) }
                    .disabled(asksReason && reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(message)
            }
    }
}
