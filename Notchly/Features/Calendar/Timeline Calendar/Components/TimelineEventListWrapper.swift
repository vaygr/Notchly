//
//  HybridTimelineEventList.swift
//  Notchly
//
//  Created by Mason Blumling on 5/13/25.
//

import SwiftUI
import EventKit

/// A hybrid wrapper that conditionally uses SwiftUI for empty state and AppKit for events
struct HybridTimelineEventList: View {
    var events: [EKEvent]
    var emptyStateView: () -> AnyView
    var onEventTap: (EKEvent) -> Void
    
    var body: some View {
        Group {
            if events.isEmpty {
                // Use SwiftUI implementation for empty state
                emptyStateView()
            } else {
                // Use AppKit event list when there are events to display
                TimelineEventListWrapper(
                    events: events,
                    onEventTap: onEventTap
                )
                .equatable() // Optimize updates
            }
        }
        .animation(nil, value: events.isEmpty) // Disable animation for this conditional switch
    }
}

/// Wraps the AppKit TimelineEventListView in a SwiftUI view
struct TimelineEventListWrapper: NSViewRepresentable, Equatable {
    var events: [EKEvent]
    var onEventTap: (EKEvent) -> Void
    
    /// Equatable implementation to prevent unnecessary updates
    static func == (lhs: TimelineEventListWrapper, rhs: TimelineEventListWrapper) -> Bool {
        // Compare event count and identifiers for efficient diffing
        guard lhs.events.count == rhs.events.count else { return false }
        
        // Only do full comparison when counts match
        for i in 0..<lhs.events.count {
            if lhs.events[i].eventIdentifier != rhs.events[i].eventIdentifier {
                return false
            }
        }
        
        return true
    }
    
    func makeNSView(context: Context) -> TimelineEventListView {
        let view = TimelineEventListView(frame: .zero, events: events)
        view.eventTapCallback = onEventTap
        return view
    }
    
    func updateNSView(_ nsView: TimelineEventListView, context: Context) {
        // Only update if events actually changed
        if nsView.needsEventUpdate(with: events) {
            nsView.updateEvents(events)
        }
    }
}

/// Extends View to make it conditionally equatable
extension View {
    func equatable() -> some View {
        self.equatable(true)
    }
    
    func equatable(_ isEquatable: Bool) -> some View {
        EquatableView(content: self, isEquatable: isEquatable)
    }
}

/// A wrapper view that prevents updates when content hasn't changed
struct EquatableView<Content: View>: View {
    let content: Content
    let isEquatable: Bool
    
    var body: some View {
        content
    }
}

extension EquatableView: Equatable {
    static func == (lhs: EquatableView<Content>, rhs: EquatableView<Content>) -> Bool {
        lhs.isEquatable && rhs.isEquatable
    }
}
