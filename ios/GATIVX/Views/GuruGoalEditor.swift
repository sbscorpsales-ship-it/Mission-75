import SwiftUI
import UIKit

/// Keeps keystrokes in a lightweight draft until the member explicitly saves.
/// Cancel always restores the last saved goal and therefore cannot overwrite it.
struct GuruGoalEditor: View {
    @Binding private var savedGoal: String
    @FocusState.Binding private var isFocused: Bool
    @State private var draft: String
    private let ownerID: String

    init(savedGoal: Binding<String>, isFocused: FocusState<Bool>.Binding, ownerID: String) {
        _savedGoal = savedGoal
        _isFocused = isFocused
        _draft = State(initialValue: savedGoal.wrappedValue)
        self.ownerID = ownerID
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("YOUR GOAL").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", action: cancel)
                    .font(.caption.weight(.semibold))
                    .accessibilityIdentifier("gativx-guru-goal-cancel")
                Button("Save", action: save)
                    .font(.caption.weight(.semibold))
                    .accessibilityIdentifier("gativx-guru-inline-done")
            }

            TextField("What do you want to achieve?", text: $draft)
                .focused($isFocused)
                .accessibilityIdentifier("gativx-guru-goal-field")
                .submitLabel(.done)
                .onSubmit(save)
                .textFieldStyle(.roundedBorder)

            Text("Your goal is saved to this account's private Guru profile on this iPhone.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .onChange(of: savedGoal) { _, updatedGoal in
            guard !isFocused else { return }
            draft = updatedGoal
        }
        .onChange(of: ownerID) { _, _ in
            draft = savedGoal
            isFocused = false
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button("Cancel", action: cancel)
                    .accessibilityIdentifier("gativx-guru-keyboard-cancel")
                Spacer()
                Button("Done", action: save)
                    .accessibilityIdentifier("gativx-guru-keyboard-done")
            }
        }
    }

    private func save() {
        savedGoal = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = savedGoal
        dismissKeyboard()
    }

    private func cancel() {
        draft = savedGoal
        dismissKeyboard()
    }

    private func dismissKeyboard() {
        isFocused = false
        // FocusState is the primary SwiftUI path. Explicitly resign the active
        // UIKit responder as well so keyboard-toolbar actions dismiss reliably
        // inside the Guru full-screen cover on simulator and device.
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}
