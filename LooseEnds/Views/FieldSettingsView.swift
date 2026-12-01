import SwiftUI

/// Settings, "Fields" (#538, rule 7): one page, the detail's order, one switch per field. Off means not
/// offered; what a task already carries it shows anyway. Tags and Projects steer the start page's
/// groups too. The choice goes to every device through the iCloud key-value store.
struct FieldSettingsView: View {
    @Environment(FieldSettingsStore.self) private var store: FieldSettingsStore?
    @State private var reward = ""

    private var settings: DetailFieldSettings { store?.settings ?? .standard }

    var body: some View {
        Form {
            ForEach(DetailField.Group.allCases, id: \.self) { group in
                Section {
                    if group == .what {
                        LabeledContent("Title, Said") { Text("always").foregroundStyle(.secondary) }
                    }
                    ForEach(DetailField.allCases.filter { $0.group == group }, id: \.self) { field in
                        row(field)
                    }
                    if group == .drive {
                        stringLengthRow
                        rewardRow
                    }
                } header: {
                    Text(Self.groupTitle(group))
                } footer: {
                    if group == .drive {
                        Text("Fields that are off are not offered when filling in a task. What a task already holds stays visible.")
                    }
                }
            }
            contentsSection
        }
        .formStyle(.grouped)
        .navigationTitle("Fields")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .accessibilityIdentifier("fieldSettings")
    }

    @ViewBuilder
    private func row(_ field: DetailField) -> some View {
        if field.isFixed {
            LabeledContent(Self.title(field)) { Text("always").foregroundStyle(.secondary) }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Toggle(Self.title(field), isOn: Binding(
                    get: { settings.isOn(field) },
                    set: { store?.set(field, on: $0) }
                ))
                .accessibilityIdentifier("fieldSwitch_\(field.rawValue)")
                if let note = Self.note(field) {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// "Contents" (#1015, draft A): one switch per entry in the contents' order, on = shown; off puts it
    /// under "N more". Tags and Projects are locked while their field is off: then they are not there at all.
    private var contentsSection: some View {
        Section {
            ForEach(IndexEntry.allCases, id: \.self) { entry in
                indexRow(entry)
            }
        } header: {
            Text("Contents")
        } footer: {
            Text("Switched-off entries stand under “more” at the end of the contents, a tap brings them out. Tags and projects exist only while their field is on. Applies on all your devices.")
        }
    }

    private func indexRow(_ entry: IndexEntry) -> some View {
        let field: DetailField? = switch entry {
        case .tags: .contexts
        case .projects: .project
        default: nil
        }
        let locked = field.map { !settings.isOn($0) } ?? false
        return VStack(alignment: .leading, spacing: 2) {
            Toggle(String(localized: entry.titleKey), isOn: Binding(
                get: { !(store?.index ?? .standard).isHidden(entry) },
                set: { store?.setIndex(entry, visible: $0) }
            ))
            .disabled(locked)
            .accessibilityIdentifier("indexSwitch_\(entry.rawValue)")
            if locked {
                Text("Field “\(field == .contexts ? String(localized: "Tag") : String(localized: "Project"))” is off")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// "Perlen je Schnur" (#824): a stepper from 3 to 20, five until chosen. Beads already collected are
    /// not touched; the string is read from them again with the new number.
    private var stringLengthRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            Stepper(value: Binding(
                get: { store?.stringLength ?? ViewRules.stringLength },
                set: { store?.setStringLength($0) }
            ), in: ViewRules.stringLengths) {
                LabeledContent("Beads per string") {
                    Text(verbatim: "\(store?.stringLength ?? ViewRules.stringLength)")
                        .monospacedDigit()
                        .accessibilityIdentifier("stringLengthValue")
                }
            }
            .accessibilityIdentifier("stringLengthStepper")
            Text("This many beads fill a string.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// "Dafür" (#647): the week's sentence, saved on Return and when the page goes; shown on the start
    /// page under the string while set.
    private var rewardRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            TextField("For the beads", text: $reward, prompt: Text("For the beads: Saturday, the movies"))
                .onSubmit { store?.setReward(reward) }
                .onDisappear { store?.setReward(reward) }
                .onAppear { reward = store?.reward ?? "" }
                .accessibilityIdentifier("rewardField")
            Text("What you get once the string is full. On the start page under the string; nothing is checked.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    static func groupTitle(_ group: DetailField.Group) -> String {
        switch group {
        case .what: String(localized: "What")
        case .when: String(localized: "When")
        case .weight: String(localized: "Weight")
        case .filing: String(localized: "Filing")
        case .connection: String(localized: "Connection")
        case .drive: String(localized: "Drive")
        }
    }

    /// The word in the detail's line (#538, draft): one of a kind, so "+ Attachment", "+ Subtask",
    /// "+ Project"; the settings name the field as a whole.
    static func word(_ field: DetailField) -> String {
        switch field {
        case .attachments: String(localized: "Attachment")
        case .subtasks: String(localized: "Subtask")
        case .project: String(localized: "Project")
        default: title(field)
        }
    }

    /// The field's name in the settings.
    static func title(_ field: DetailField) -> String {
        switch field {
        case .notes: String(localized: "Note")
        case .attachments: String(localized: "Attachments")
        case .dueDate: String(localized: "Due")
        case .repeatRule: String(localized: "Repeat")
        case .calendar: String(localized: "Calendar")
        case .place: String(localized: "Place")
        case .importance: String(localized: "Importance")
        case .urgency: String(localized: "Urgency")
        case .duration: String(localized: "Duration")
        case .energy: String(localized: "Energy")
        case .contexts: String(localized: "Tags")
        case .project: String(localized: "Projects")
        case .subtasks: String(localized: "Subtasks")
        case .waitingOn: String(localized: "Waiting on")
        case .knaeuel: String(localized: "The Tangle")
        case .counts: String(localized: "Collect beads")
        }
    }

    private static func note(_ field: DetailField) -> String? {
        switch field {
        case .calendar: String(localized: "Once the task has a due date.")
        case .place: String(localized: "Reminds you when you arrive or leave.")
        case .importance, .urgency: String(localized: "The rules read it from your words even when off.")
        case .contexts, .project: String(localized: "Also the group on the start page.")
        case .waitingOn: String(localized: "A task that has to be done first.")
        case .knaeuel: String(localized: "The one task you keep putting off, under the date on the start page.")
        case .counts: String(localized: "Once done, the task lands as a bead on the string. Once the string is full, the sentence below is due.")
        default: nil
        }
    }
}
