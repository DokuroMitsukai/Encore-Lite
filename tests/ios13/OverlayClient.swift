// Compile independently against the SDK so this exercises Apple's import names.
import Foundation
import SwiftUI

public func dateText(_ date: Date) -> String {
    date.formatted(date: .abbreviated, time: .omitted)
}

public func plainText(_ value: AttributedString) -> String {
    String(value.characters)
}

@MainActor
public func badgeView<V: View>(_ view: V, _ label: Text, _ count: Int) -> some View {
    view.accessibilityLabel(label).accessibilityHidden(false).badge(count)
}

@MainActor
public func presentation(_ values: EnvironmentValues) -> Bool {
    values.isPresented
}

@MainActor
public func stack(_ label: Text) -> some View {
    LazyVStack(alignment: .leading, spacing: 8, pinnedViews: []) { label }
}

@MainActor
public func booleanFocus<V: View>(_ view: V, _ flag: FocusState<Bool>.Binding) -> some View {
    view.focused(flag)
}

@MainActor
public func selectedFocus<V: View>(_ view: V, _ field: FocusState<Int?>.Binding) -> some View {
    view.focused(field, equals: 1)
}
