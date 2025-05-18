//
//  NotchlyHybridTimelineCalendarView.swift
//  Notchly
//
//  Created by Mason Blumling on 5/10/25.
//

import SwiftUI
import EventKit

/// Handles integrating the timeline-style calendar view into Notchly
/// Maintains identical animation behavior and state handling to the block calendar
struct NotchlyHybridTimelineCalendarView: View {

    // MARK: - Properties
    
    @ObservedObject var calendarManager: CalendarManager
    @ObservedObject private var coord = NotchlyViewModel.shared
    @State private var selectedDate: Date = Date()
    
    // MARK: - Body
    
    var body: some View {
        /// Direct VStack layout matches block calendar exactly
        VStack(alignment: .leading, spacing: 6) {
            /// Date selector - always rendered regardless of state
            NotchlyTimelineDateSelector(
                selectedDate: $selectedDate,
                calendarManager: calendarManager,
                hasEvents: shouldShowEventDot
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            
            /// Event list - separate opacity control for smoother transitions
            EventListContainer(
                calendarManager: calendarManager,
                selectedDate: selectedDate,
                isVisible: coord.state == .expanded
            )
            .frame(maxHeight: .infinity)
        }
        /// Important: These match padding exactly with block calendar
        .padding(.top, coord.configuration.topCornerRadius)
        .padding(.horizontal, 8)
        /// Control overall opacity based on state
        .opacity(coord.state == .expanded ? 1 : 0)
        /// Match animation timing exactly with block calendar
        .animation(NotchlyAnimations.smoothTransition, value: coord.state)
        
        /// Listen for calendar setting changes with debounce
        .onReceive(NotificationCenter.default.publisher(for: SettingsChangeType.calendar.notificationName)
            .debounce(for: .milliseconds(100), scheduler: RunLoop.main)) { _ in
            /// No need for forced updates here - components will handle this automatically
            NotchlyLogger.calendar("Calendar settings changed - refreshing view")
        }
    }
    
    // MARK: - Helper Methods
    
    /// Determines if a date should show an event dot - same as in the example
    private func shouldShowEventDot(for date: Date) -> Bool {
        let settings = NotchlySettings.shared
        
        let dateEvents = calendarManager.events
            .filter { Calendar.current.isDate($0.startDate, inSameDayAs: date) }
            .filter { settings.showCanceledEvents || $0.status != .canceled }
        
        return !dateEvents.isEmpty
    }
}

/// Separates event list into its own container for better optimization
struct EventListContainer: View {
    @ObservedObject var calendarManager: CalendarManager
    var selectedDate: Date
    var isVisible: Bool
    
    /// Cache events to prevent recalculation during animations
    @State private var cachedEvents: [EKEvent] = []
    @State private var lastSelectedDate: Date?
    
    var body: some View {
        HybridTimelineEventList(
            events: cachedEvents,
            emptyStateView: {
                AnyView(
                    HybridTimelineEmptyEventView()
                )
            },
            onEventTap: { event in
                openEventInCalendar(event: event, date: event.startDate)
            }
        )
        /// Use explicit id for better identity during animations
        .id("timeline-event-list")
        /// Handle visibility changes without affecting parent animations
        .opacity(isVisible ? 1 : 0)
        /// Control event updates based on selected date changes
        .onChange(of: selectedDate) { newDate in
            /// Only update events when the date actually changes
            guard lastSelectedDate != newDate else { return }
            lastSelectedDate = newDate
            
            /// Defer event calculations to not interfere with animations
            DispatchQueue.main.async {
                cachedEvents = eventsForDate(newDate)
            }
        }
        .onAppear {
            /// Initialize events on first appearance
            cachedEvents = eventsForDate(selectedDate)
            lastSelectedDate = selectedDate
        }
    }
    
    /// Returns filtered and sorted events for the specified date - identical to MinimalistCalendarView
    private func eventsForDate(_ date: Date) -> [EKEvent] {
        let settings = NotchlySettings.shared
        let maxEvents = settings.maxEventsToDisplay
        
        var events = calendarManager.events
            .filter { Calendar.current.isDate($0.startDate, inSameDayAs: date) }
        
        /// Filter out canceled events if the setting is disabled
        if !settings.showCanceledEvents {
            events = events.filter { $0.status != .canceled }
        }
        
        /// Sort the filtered events
        events = events.sorted { $0.startDate < $1.startDate }
        
        /// Apply limit from settings
        if events.count > maxEvents {
            return Array(events.prefix(maxEvents))
        }
        
        return events
    }
    
    /// Opens the selected event in the native macOS Calendar app - identical to original
    private func openEventInCalendar(event: EKEvent, date: Date) {
        guard let eventIdentifier = event.calendarItemIdentifier.addingPercentEncoding(withAllowedCharacters:.urlQueryAllowed) else {
            NotchlyLogger.error("Could not encode event identifier", category: .calendar)
            return
        }

        let formattedDate = date.toCalendarDateString()

        if let url = URL(string: "ical://ekevent/\(formattedDate)/\(eventIdentifier)?method=show&options=more") {
            NSWorkspace.shared.open(url)
        }
    }
}

extension Date {
    fileprivate func toCalendarDateString() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        dateFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        return dateFormatter.string(from: self)
    }
}
