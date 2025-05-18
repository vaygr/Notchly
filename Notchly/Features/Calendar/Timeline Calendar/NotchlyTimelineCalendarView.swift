//
//  NotchlyMinimalistCalendarView.swift
//  Notchly
//
//  Created by Mason Blumling on 5/10/25.
//

import SwiftUI
import EventKit

/// A clean, minimalist timeline calendar view that closely matches the iOS-style design
/// Enhanced with feature parity from the block calendar version
struct NotchlyMinimalistCalendarView: View {
    /// MARK: - Properties
    
    @ObservedObject var calendarManager: CalendarManager
    @State private var selectedDate: Date = Date()
    @State private var pressedEventID: String? = nil
    
    /// Layout configuration
    private let topRadius: CGFloat
    private let calendarWidth: CGFloat
    
    /// MARK: - Initialization
    
    /// Initializes the calendar view with the specified manager and layout parameters
    init(calendarManager: CalendarManager, topRadius: CGFloat = 12, width: CGFloat = 350) {
        self.calendarManager = calendarManager
        self.topRadius = topRadius
        self.calendarWidth = width
    }
    
    /// MARK: - Body
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            /// Using our revised date selector that positions at the same height as block calendar
            NotchlyTimelineDateSelector(
                selectedDate: $selectedDate,
                calendarManager: calendarManager,
                hasEvents: shouldShowEventDot
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            
            /// Hybrid timeline events view leveraging AppKit for improved performance
            HybridTimelineEventList(
                events: eventsForDate(selectedDate),
                emptyStateView: {
                    AnyView(
                        VStack(spacing: 8) {
                            /// Icon with breathing animation
                            Image(systemName: "calendar.badge.checkmark")
                                .font(.system(size: 18))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(LinearGradient(
                                    colors: [.blue.opacity(0.7), .purple.opacity(0.6)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .padding(8)
                                .background(
                                    Circle()
                                        .fill(Color.gray.opacity(0.1))
                                )
                                .overlay(
                                    Circle()
                                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                                )
                                .modifier(BreathingAnimation(scale: 1.03))
                            
                            VStack(spacing: 2) {
                                Text("No events today")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.gray.opacity(0.9))
                                
                                Text("Enjoy your free time")
                                    .font(.system(size: 9))
                                    .foregroundColor(.gray.opacity(0.7))
                            }
                        }
                        .frame(height: 60)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .drawingGroup()
                    )
                },
                onEventTap: { event in
                    openEventInCalendar(event: event, date: event.startDate)
                }
            )
            .frame(maxHeight: .infinity)
        }
        /// Match padding exactly with block calendar
        .padding(.top, topRadius)
        .padding(.horizontal, 8)
    }
    
    /// Breathing animation for empty state icon
    struct BreathingAnimation: ViewModifier {
        @State private var isBreathing = false
        var scale: CGFloat
        
        init(scale: CGFloat = 1.05) {
            self.scale = scale
        }
        
        func body(content: Content) -> some View {
            content
                .scaleEffect(isBreathing ? scale : 1.0)
                .animation(
                    Animation.easeInOut(duration: 1.8)
                        .repeatForever(autoreverses: true),
                    value: isBreathing
                )
                .onAppear {
                    isBreathing = true
                }
        }
    }
    
    /// MARK: - Helper Methods
    
    /// Returns filtered and sorted events for the specified date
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
    
    /// Determines if a date should show an event dot
    private func shouldShowEventDot(for date: Date) -> Bool {
        let settings = NotchlySettings.shared
        
        let dateEvents = calendarManager.events
            .filter { Calendar.current.isDate($0.startDate, inSameDayAs: date) }
            .filter { settings.showCanceledEvents || $0.status != .canceled }
        
        return !dateEvents.isEmpty
    }
    
    /// Opens the selected event in the native macOS Calendar app
    func openEventInCalendar(event: EKEvent, date: Date) {
        guard let eventIdentifier = event.calendarItemIdentifier.addingPercentEncoding(withAllowedCharacters:.urlQueryAllowed) else {
            print("Error: Could not encode event identifier.")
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
