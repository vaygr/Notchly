///
///  TimelineEventListView.swift
///  Notchly
///
///  Created by Mason Blumling on 5/16/25.
///

import AppKit
import EventKit

/// Event list view implementation - matches SwiftUI appearance exactly
class TimelineEventListView: NSView {
    /// MARK: - Properties
    
    private var events: [EKEvent] = []
    private var eventViews: [NSView] = []
    private var eventViewMapping: [String: NSView] = [:]
    private var timelineLayer: CAShapeLayer?
    private var scrollView: NSScrollView?
    private var contentView: NSView?
    private var emptyStateView: NSView?
    var eventTapCallback: ((EKEvent) -> Void)?
    
    /// Timeline styling constants - exact match to SwiftUI
    private let dotSize: CGFloat = 8
    private let lineWidth: CGFloat = 1.0
    private let timelineColor = NSColor.gray.withAlphaComponent(0.3)
    
    /// SwiftUI-matching layout constants
    private let singleEventHeight: CGFloat = 38
    private let eventSpacing: CGFloat = 10
    private let timelinePosition: CGFloat = 0.5  // Percentage from left where dot/line is positioned
    
    /// Constants for SwiftUI-matching behavior
    private let emptyStateHeight: CGFloat = 60
    private let maxEventsForNoScroll: Int = 2
    
    /// Performance optimization
    private var lastEventCount: Int = 0
    private var lastEventIds: Set<String> = []
    
    /// MARK: - Initialization
    
    init(frame: NSRect, events: [EKEvent]) {
        super.init(frame: frame)
        self.events = events
        setupView()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    /// MARK: - Setup
    
    private func setupView() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        
        /// Create and configure scroll view with optimized settings for responsiveness
        scrollView = NSScrollView(frame: bounds)
        scrollView?.hasVerticalScroller = true
        scrollView?.hasHorizontalScroller = false
        scrollView?.autohidesScrollers = true
        scrollView?.scrollerStyle = .overlay
        scrollView?.backgroundColor = .clear
        scrollView?.drawsBackground = false
        scrollView?.borderType = .noBorder
        
        /// Critical fix for scroll responsiveness
        scrollView?.verticalScrollElasticity = .allowed
        scrollView?.usesPredominantAxisScrolling = true
        scrollView?.scrollerInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
        
        /// Create content view (container for events)
        contentView = NSView(frame: bounds)
        contentView?.wantsLayer = true
        contentView?.layer?.backgroundColor = NSColor.clear.cgColor
        scrollView?.documentView = contentView
        
        /// Create empty state view (initially hidden)
        emptyStateView = createEmptyStateView()
        emptyStateView?.isHidden = !events.isEmpty
        
        /// Add views to hierarchy
        if let scrollView = scrollView {
            addSubview(scrollView)
        }
        
        if let emptyStateView = emptyStateView {
            addSubview(emptyStateView)
        }
        
        /// Initialize content
        updateEventsInScrollView()
        
        /// Disable all tracking areas to prevent interfering with hover detection
        self.trackingAreas.forEach { self.removeTrackingArea($0) }
    }
    
    /// MARK: - Empty State View
    
    private func createEmptyStateView() -> NSView {
        /// Match the exact SwiftUI empty state appearance
        let emptyView = NSView(frame: NSRect(x: 0, y: 0, width: bounds.width, height: emptyStateHeight))
        emptyView.wantsLayer = true
        emptyView.layer?.backgroundColor = NSColor.clear.cgColor
        
        /// Center container for icon + text
        let container = NSView(frame: NSRect(x: 0, y: 0, width: bounds.width, height: emptyStateHeight))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.clear.cgColor
        
        /// Calendar icon container (circle)
        let iconContainer = NSView(frame: NSRect(x: bounds.width/2 - 18, y: emptyStateHeight - 44, width: 36, height: 36))
        iconContainer.wantsLayer = true
        iconContainer.layer?.backgroundColor = NSColor.gray.withAlphaComponent(0.1).cgColor
        iconContainer.layer?.cornerRadius = 18
        iconContainer.layer?.borderColor = NSColor.gray.withAlphaComponent(0.2).cgColor
        iconContainer.layer?.borderWidth = 1
        
        /// Calendar icon
        let iconView = NSImageView(frame: NSRect(x: 9, y: 9, width: 18, height: 18))
        iconView.image = NSImage(systemSymbolName: "calendar.badge.checkmark", accessibilityDescription: "Calendar")
        iconView.contentTintColor = NSColor.systemBlue
        iconContainer.addSubview(iconView)
        
        /// "No events today" text
        let noEventsLabel = NSTextField(labelWithString: "No events today")
        noEventsLabel.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        noEventsLabel.textColor = NSColor.gray.withAlphaComponent(0.9)
        noEventsLabel.alignment = .center
        noEventsLabel.backgroundColor = .clear
        noEventsLabel.isBezeled = false
        noEventsLabel.isEditable = false
        noEventsLabel.drawsBackground = false
        noEventsLabel.frame = NSRect(x: 0, y: emptyStateHeight - 62, width: bounds.width, height: 16)
        
        /// "Enjoy your free time" subtitle
        let subtitleLabel = NSTextField(labelWithString: "Enjoy your free time")
        subtitleLabel.font = NSFont.systemFont(ofSize: 9)
        subtitleLabel.textColor = NSColor.gray.withAlphaComponent(0.7)
        subtitleLabel.alignment = .center
        subtitleLabel.backgroundColor = .clear
        subtitleLabel.isBezeled = false
        subtitleLabel.isEditable = false
        subtitleLabel.drawsBackground = false
        subtitleLabel.frame = NSRect(x: 0, y: emptyStateHeight - 78, width: bounds.width, height: 14)
        
        /// Setup animation for icon container (breathing effect)
        setupBreathingAnimation(for: iconContainer)
        
        /// Add components to container
        container.addSubview(iconContainer)
        container.addSubview(noEventsLabel)
        container.addSubview(subtitleLabel)
        
        /// Center container in empty view (adjust for visual balance)
        container.frame.origin.y = (emptyStateHeight - container.frame.height) / 2 - 10
        
        emptyView.addSubview(container)
        return emptyView
    }
    
    private func setupBreathingAnimation(for view: NSView) {
        /// Create animation matching SwiftUI's breathing animation
        let animation = CABasicAnimation(keyPath: "transform.scale")
        animation.fromValue = 1.0
        animation.toValue = 1.03  // Same as SwiftUI's scale
        animation.duration = 1.8  // Match SwiftUI duration
        animation.autoreverses = true
        animation.repeatCount = Float.infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        
        view.layer?.add(animation, forKey: "breathing")
    }
    
    /// MARK: - Public Methods
    
    /// Efficient check if events have actually changed
    func needsEventUpdate(with newEvents: [EKEvent]) -> Bool {
        if newEvents.count != lastEventCount {
            return true
        }
        
        let newIds = Set(newEvents.compactMap { $0.eventIdentifier })
        return newIds != lastEventIds
    }
    
    func updateEvents(_ newEvents: [EKEvent]) {
        /// Update tracking for efficient diffing
        lastEventCount = newEvents.count
        lastEventIds = Set(newEvents.compactMap { $0.eventIdentifier })
        
        events = newEvents
        
        /// Remove existing event views
        for view in eventViews {
            view.removeFromSuperview()
        }
        eventViews.removeAll()
        eventViewMapping.removeAll()
        
        /// Clean up timeline
        timelineLayer?.removeFromSuperlayer()
        timelineLayer = nil
        
        /// Toggle empty state vs. scrollview
        emptyStateView?.isHidden = !events.isEmpty
        scrollView?.isHidden = events.isEmpty
        
        /// Update timeline and events
        CATransaction.begin()
        CATransaction.setDisableActions(true) // Disable animations for performance
        updateEventsInScrollView()
        CATransaction.commit()
    }
    
    /// MARK: - Event Views Creation
    
    private func updateEventsInScrollView() {
        guard let scrollView = scrollView,
              let contentView = scrollView.documentView as? NSView,
              !events.isEmpty else {
            return
        }
        
        /// Clear existing content
        for subview in contentView.subviews {
            subview.removeFromSuperview()
        }
        
        /// Calculate exact horizontal position for timeline
        let dotX = bounds.width * timelinePosition
        
        /// Determine container size and scrolling based on event count
        let needsScrolling = events.count > maxEventsForNoScroll
        
        /// Only show scroller when needed
        scrollView.hasVerticalScroller = needsScrolling
        
        /// Calculate heights for each event
        var eventHeights: [CGFloat] = []
        var totalContentHeight: CGFloat = 0
        
        /// First pass: calculate individual heights
        for event in events {
            let title = event.title ?? "Untitled Event"
            let height: CGFloat = title.count > 25 ? 50 : singleEventHeight
            eventHeights.append(height)
            totalContentHeight += height
        }
        
        /// Add spacing between events
        if events.count > 1 {
            totalContentHeight += eventSpacing * CGFloat(events.count - 1)
        }
        
        /// Add padding at top and bottom
        let topPadding: CGFloat = 12
        let bottomPadding: CGFloat = 16
        totalContentHeight += topPadding + bottomPadding
        
        /// Set content size based on available space and needed height
        let availableHeight = scrollView.frame.height
        let contentHeight: CGFloat
        
        if events.count <= maxEventsForNoScroll {
            /// For 1-2 events, make content exactly fit the available height
            contentHeight = availableHeight
        } else {
            /// For more events, ensure we have enough space
            contentHeight = max(availableHeight, totalContentHeight)
        }
        
        /// Set content view size
        contentView.frame.size = NSSize(width: bounds.width, height: contentHeight)
        
        /// For vertical positioning, determine centering offset
        let eventsHeight = totalContentHeight - topPadding - bottomPadding
        let centeringOffset: CGFloat
        
        if events.count <= maxEventsForNoScroll {
            /// Center in available space
            centeringOffset = (contentHeight - eventsHeight) / 2 - topPadding
        } else {
            /// Start from top with padding
            centeringOffset = 0
        }
        
        /// Calculate starting Y position (from top)
        var yPosition = contentHeight - topPadding - centeringOffset
        
        /// Add timeline shape layer
        addTimelineLine(at: dotX, in: contentView, contentHeight: contentHeight)
        
        /// Second pass: create and position event views
        for (index, event) in events.enumerated() {
            let height = eventHeights[index]
            
            /// Position from top down
            yPosition -= height
            
            let eventView = createEventView(
                event,
                frame: NSRect(x: 0, y: yPosition, width: bounds.width, height: height),
                timelineX: dotX
            )
            
            contentView.addSubview(eventView)
            eventViews.append(eventView)
            
            if let eventId = event.eventIdentifier {
                eventViewMapping[eventId] = eventView
            }
            
            /// Add spacing before next event
            if index < events.count - 1 {
                yPosition -= eventSpacing
            }
        }
        
        /// If only one event, adjust the timeline
        if events.count == 1 && eventViews.count == 1 {
            extendTimelineForSingleEvent()
        }
        
        /// CRITICAL: Ensure scrolling starts at the top for multiple events
        if events.count > maxEventsForNoScroll {
            /// Force scroll to top (show the first events)
            let topPoint = NSPoint(x: 0, y: contentHeight - scrollView.frame.height)
            scrollView.contentView.scroll(topPoint)
            
            /// Ensure the scroll position is correct
            DispatchQueue.main.async {
                scrollView.contentView.scroll(topPoint)
            }
        }
    }
    
    private func createEventView(_ event: EKEvent, frame: NSRect, timelineX: CGFloat) -> NSView {
        /// Create container view
        let eventView = NSView(frame: frame)
        eventView.wantsLayer = true
        eventView.layer?.backgroundColor = NSColor.clear.cgColor
        
        let title = event.title ?? "Untitled Event"
        let hasVideoCall = checkEventHasVideoCall(event)
        
        /// LEFT SIDE: Title
        let leftWidth = timelineX - 10
        
        /// Create title with proper wrapping configuration
        let titleField = NSTextField(wrappingLabelWithString: title)
        
        /// Critical fix: Ensure proper text wrapping for long titles
        titleField.cell?.wraps = true
        titleField.usesSingleLineMode = false
        titleField.maximumNumberOfLines = 2
        titleField.lineBreakMode = .byWordWrapping
        
        /// Configure appearance
        titleField.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        titleField.textColor = .white
        titleField.alignment = .right
        titleField.backgroundColor = .clear
        titleField.isBezeled = false
        titleField.isEditable = false
        titleField.drawsBackground = false
        
        /// Calculate proper title height and position for vertical alignment
        let titleHeight: CGFloat = title.count > 25 ? 36 : 18
        
        /// Perfectly center the text vertically
        let titleY: CGFloat = (frame.height - titleHeight) / 2
        
        /// Explicitly use CGFloat values for NSRect initialization
        titleField.frame = NSRect(
            x: CGFloat(0),
            y: titleY,
            width: leftWidth - (hasVideoCall ? CGFloat(20) : CGFloat(0)),
            height: titleHeight
        )
        
        /// Video call icon
        if hasVideoCall {
            let videoIcon = NSImageView(frame: NSRect(
                x: leftWidth - 20,
                y: (frame.height - 11) / 2,
                width: 11,
                height: 11
            ))
            videoIcon.image = NSImage(systemSymbolName: "video.fill", accessibilityDescription: nil)
            videoIcon.contentTintColor = .systemBlue
            eventView.addSubview(videoIcon)
        }
        
        /// CENTER DOT: Perfectly aligned on timeline
        let dotView = NSView(frame: NSRect(
            x: timelineX - (dotSize / 2),
            y: (frame.height - dotSize) / 2,
            width: dotSize,
            height: dotSize
        ))
        dotView.wantsLayer = true
        let calendarColor = event.calendar.cgColor ?? CGColor(red: 0.4, green: 0.6, blue: 1.0, alpha: 1.0)
        dotView.layer?.backgroundColor = calendarColor
        dotView.layer?.cornerRadius = dotSize / 2
        
        /// RIGHT SIDE: Event time
        let timeString = formatEventTime(event)
        let timeField = NSTextField(labelWithString: timeString)
        timeField.textColor = NSColor.lightGray
        timeField.font = NSFont.systemFont(ofSize: 12)
        timeField.backgroundColor = .clear
        timeField.isBezeled = false
        timeField.isEditable = false
        timeField.drawsBackground = false
        
        /// Position time with exact vertical centering
        let timeY = (frame.height - 16) / 2
        timeField.frame = NSRect(
            x: timelineX + 10,
            y: timeY,
            width: frame.width - timelineX - 20,
            height: 16
        )
        
        /// Ensure views are added in correct z-order
        eventView.addSubview(titleField)
        eventView.addSubview(dotView)
        eventView.addSubview(timeField)
        
        /// Add click handling
        let tapGesture = NSClickGestureRecognizer(target: self, action: #selector(handleEventTap(_:)))
        eventView.addGestureRecognizer(tapGesture)
        
        return eventView
    }
    
    /// MARK: - Timeline Rendering
    
    private func addTimelineLine(at x: CGFloat, in contentView: NSView, contentHeight: CGFloat) {
        /// Create timeline
        let line = CAShapeLayer()
        line.strokeColor = timelineColor.cgColor
        line.lineWidth = lineWidth
        line.fillColor = nil
        line.lineCap = .round
        
        /// Create path based on event count
        let path = CGMutablePath()
        path.move(to: CGPoint(x: x, y: 0))
        path.addLine(to: CGPoint(x: x, y: contentHeight))
        
        line.path = path
        line.zPosition = -1  /// Behind events
        
        contentView.layer?.addSublayer(line)
        timelineLayer = line
    }
    
    private func extendTimelineForSingleEvent() {
        guard events.count == 1,
              let eventView = eventViews.first,
              let line = timelineLayer else { return }
        
        /// Get position of the event center
        let timelineX = bounds.width * timelinePosition
        let eventMidY = eventView.frame.midY
        
        /// Create extended line (matches SwiftUI implementation)
        /// Keep line length fixed at 80pts regardless of container size
        let lineLength: CGFloat = 80
        let topY = eventMidY + (lineLength/2)
        let bottomY = eventMidY - (lineLength/2)
        
        /// Create path from bottom to top
        let path = CGMutablePath()
        path.move(to: CGPoint(x: timelineX, y: bottomY))
        path.addLine(to: CGPoint(x: timelineX, y: topY))
        
        /// Update the timeline path without animations
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.path = path
        CATransaction.commit()
    }
    
    private func updateTimelinePosition(offsetY: CGFloat) {
        guard let line = timelineLayer, let path = line.path else { return }
        
        /// Create a transformed path
        var transform = CGAffineTransform(translationX: 0, y: offsetY)
        if let newPath = path.copy(using: &transform) {
            /// Disable animations for timeline updates
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            line.path = newPath
            CATransaction.commit()
        }
    }
    
    @objc private func handleEventTap(_ gesture: NSClickGestureRecognizer) {
        guard let eventView = gesture.view else { return }
        
        /// Find event for view
        for (eventId, view) in eventViewMapping {
            if view === eventView,
               let event = events.first(where: { $0.eventIdentifier == eventId }) {
                
                /// Apply tap animation
                NSAnimationContext.runAnimationGroup({ context in
                    context.duration = 0.15
                    context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    eventView.animator().layer?.transform = CATransform3DMakeScale(0.95, 0.95, 1.0)
                }, completionHandler: {
                    /// Animate back with completion
                    NSAnimationContext.runAnimationGroup({ context in
                        context.duration = 0.15
                        context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                        eventView.animator().layer?.transform = CATransform3DIdentity
                    }, completionHandler: {
                        /// Call the callback
                        self.eventTapCallback?(event)
                    })
                })
                break
            }
        }
    }
    
    /// MARK: - Helper Methods
    
    private func formatEventTime(_ event: EKEvent) -> String {
        if event.isAllDay {
            return "All day"
        } else {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            formatter.dateStyle = .none
            
            let startTime = formatter.string(from: event.startDate)
            let endTime = formatter.string(from: event.endDate)
            return "\(startTime) - \(endTime)"
        }
    }
    
    private func checkEventHasVideoCall(_ event: EKEvent) -> Bool {
        let keywords = ["zoom", "meet", "teams", "webex", "call", "conference",
                      "video", "sync", "online", "virtual"]
        
        /// Optimize checking - most common first
        if let title = event.title?.lowercased(),
           keywords.contains(where: title.contains) {
            return true
        }
        
        if let location = event.location?.lowercased() {
            if location.contains("http") || location.contains("://") {
                return true
            }
            
            if keywords.contains(where: location.contains) {
                return true
            }
            
            let videoDomains = ["zoom.us", "meet.google", "teams.microsoft", "webex.com"]
            if videoDomains.contains(where: location.contains) {
                return true
            }
        }
        
        /// Check notes (least likely, check last)
        if let notes = event.notes?.lowercased() {
            if notes.contains("http://") || notes.contains("https://") {
                return true
            }
            
            if keywords.contains(where: notes.contains) {
                return true
            }
        }
        
        return false
    }
    
    /// MARK: - Layout
    
    override func layout() {
        super.layout()
        
        /// Update frames
        scrollView?.frame = bounds
        emptyStateView?.frame = bounds
        
        /// Refresh layout if needed
        if !events.isEmpty && !eventViews.isEmpty {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            updateEventsInScrollView()
            CATransaction.commit()
        }
    }
    
    override func hitTest(_ point: NSPoint) -> NSView? {
        /// Optimize hit testing - bypass when showing empty state
        if events.isEmpty {
            return nil
        }
        
        let hitView = super.hitTest(point)
        
        if hitView === self {
            return nil
        }
        
        /// Allow scrolling interaction
        if let scrollView = hitView as? NSScrollView,
           let scroller = scrollView.verticalScroller,
           scroller.frame.contains(scrollView.convert(point, from: self)) {
            return hitView
        }
        
        /// Allow clicking events
        for view in eventViews where hitView === view || hitView?.isDescendant(of: view) == true {
            return hitView
        }
        
        /// Ignore all other interactions
        return nil
    }
}
