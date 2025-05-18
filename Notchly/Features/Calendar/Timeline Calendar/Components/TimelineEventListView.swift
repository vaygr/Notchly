///
///  TimelineEventListView.swift
///  Notchly
///
///  Created by Mason Blumling on 5/18/25.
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
    
    /// Scroll tracking
    private var trackingArea: NSTrackingArea?
    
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
        scrollView?.verticalScrollElasticity = .automatic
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
        
        /// Setup better tracking area for scroll responsiveness
        setupTrackingArea()
    }
    
    /// Improved tracking area for better scroll responsiveness
    private func setupTrackingArea() {
        if trackingArea != nil {
            removeTrackingArea(trackingArea!)
        }
        
        trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeInActiveApp, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        
        addTrackingArea(trackingArea!)
    }
    
    /// Override mouse movements to ensure scroll view gets focus
    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        if let scrollView = scrollView {
            scrollView.scrollerStyle = .overlay  // Force visible scroller
            
            // Update first responder status for better scroll responsiveness
            if let window = window, window.firstResponder != scrollView {
                window.makeFirstResponder(scrollView)
            }
        }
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
        
        /// Ensure timeline is completely removed to prevent duplicates
        if let existingLayer = timelineLayer {
            existingLayer.removeFromSuperlayer()
            timelineLayer = nil
        }
        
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
        
        /// Ensure any lingering timeline is removed
        if let existingLayer = timelineLayer {
            existingLayer.removeFromSuperlayer()
            timelineLayer = nil
        }
        
        /// Calculate exact horizontal position for timeline
        let timelinePosX = CGFloat(Int(bounds.width * timelinePosition)) // Force integer position
        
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
        
        /// ------- CRITICAL FIX FOR 1-2 EVENT POSITIONING -------
        /// Only show scroller when needed - AFTER content size is calculated
        let needsScrolling = events.count > maxEventsForNoScroll
        scrollView.hasVerticalScroller = needsScrolling
        
        var contentHeight: CGFloat
        
        if events.count <= maxEventsForNoScroll {
            /// For 1-2 events: exactly fit the view height, don't add extra space
            contentHeight = availableHeight
        } else {
            /// For more events: ensure we have enough space for scrolling
            contentHeight = max(availableHeight, totalContentHeight)
        }
        
        /// Set content view size
        contentView.frame.size = NSSize(width: bounds.width, height: contentHeight)
        
        /// For vertical positioning with perfect centering for 1-2
        let eventsHeight = events.count == 1 ? eventHeights[0] :
                          (events.count == 2 ? eventHeights[0] + eventSpacing + eventHeights[1] : totalContentHeight)
        
        let centeringOffset: CGFloat
        
        if events.count <= maxEventsForNoScroll {
            /// Center in available space for 1-2 events
            centeringOffset = (contentHeight - eventsHeight) / 2
        } else {
            /// Start from top with padding for scrolling events
            centeringOffset = 0
        }
        
        /// -------- Static background timeline --------
        /// Create a persistent, static timeline that spans the entire content
        addStaticBackgroundTimeline(at: timelinePosX, in: contentView, contentHeight: contentHeight)
        
        /// -------- Position calculations for perfect centering --------
        var yPosition: CGFloat
        
        if events.count <= maxEventsForNoScroll {
            /// For 1-2 events, start from middle and work outward
            if events.count == 1 {
                /// Single event centered exactly
                yPosition = (contentHeight - eventHeights[0]) / 2 + eventHeights[0]
            } else {
                /// Two events centered as a group
                let totalGroupHeight = eventHeights[0] + eventSpacing + eventHeights[1]
                yPosition = (contentHeight - totalGroupHeight) / 2 + totalGroupHeight
            }
        } else {
            /// For scrolling content, start from top with padding
            yPosition = contentHeight - topPadding
        }
        
        /// Position events
        for (index, event) in events.enumerated() {
            let height = eventHeights[index]
            
            /// Position from top down
            yPosition -= height
            
            let eventView = createEventView(
                event,
                frame: NSRect(x: 0, y: yPosition, width: bounds.width, height: height),
                timelineX: timelinePosX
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
        
        /// For multi-event scrolling views, ensure we start at the top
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
        /// Create container view - use black background with alpha for consistent appearance
        let eventView = NSView(frame: frame)
        eventView.wantsLayer = true
        eventView.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.15).cgColor
        eventView.layer?.cornerRadius = 8
        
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
    
    /// Creates a static background timeline that spans the full content height
    private func addStaticBackgroundTimeline(at x: CGFloat, in contentView: NSView, contentHeight: CGFloat) {
        /// Ensure any existing timeline is removed
        if let existingLayer = timelineLayer {
            existingLayer.removeFromSuperlayer()
            timelineLayer = nil
        }
        
        /// Create timeline with consistent rendering settings
        let line = CAShapeLayer()
        line.strokeColor = timelineColor.cgColor
        line.lineWidth = lineWidth
        line.fillColor = nil
        line.lineCap = .round
        line.lineJoin = .round
        
        /// Critical rendering settings for consistent appearance
        line.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0
        line.shouldRasterize = false
        line.rasterizationScale = NSScreen.main?.backingScaleFactor ?? 2.0
        
        /// Use precise integer coordinates to prevent anti-aliasing artifacts
        let fixedX = round(x)
        
        /// Add extra padding at top and bottom to ensure timeline always extends beyond events
        /// This ensures the timeline is visible for single events
        let extendedHeight = contentHeight + 60.0 // Add 30px padding to top and bottom
        let yOffset = 30.0 // Offset to center the extended timeline
        
        let path = CGMutablePath()
        path.move(to: CGPoint(x: fixedX, y: -yOffset)) // Start above the top edge
        path.addLine(to: CGPoint(x: fixedX, y: contentHeight + yOffset)) // End below the bottom edge
        
        /// Apply the path
        line.path = path
        
        /// Add to view hierarchy with defined z-index
        line.zPosition = -1 // Behind all other content
        contentView.layer?.addSublayer(line)
        timelineLayer = line
        
        /// Force immediate update
        line.setNeedsDisplay()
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
        
        /// Update tracking area on layout
        setupTrackingArea()
        
        /// Refresh layout if needed
        if !events.isEmpty && !eventViews.isEmpty {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            updateEventsInScrollView()
            CATransaction.commit()
        }
    }
    
    /// Improved hit testing for better scroll response
    override func hitTest(_ point: NSPoint) -> NSView? {
        /// Optimize hit testing - bypass when showing empty state
        if events.isEmpty {
            return nil
        }
        
        let hitView = super.hitTest(point)
        
        /// Pass through if hitting this view directly
        if hitView === self {
            return scrollView
        }
        
        /// Always pass scroll view's scroller through
        if let scrollView = hitView as? NSScrollView,
           let scroller = scrollView.verticalScroller,
           scroller.frame.contains(scrollView.convert(point, from: self)) {
            return scroller
        }
        
        /// Allow scroll view's scroll view or content view interactions
        if hitView === scrollView || hitView === scrollView?.contentView || hitView === scrollView?.documentView {
            return hitView
        }
        
        /// Allow clicking events
        for view in eventViews where hitView === view || hitView?.isDescendant(of: view) == true {
            return hitView
        }
        
        /// For 1-2 events, be more selective about scroll interception
        if events.count <= maxEventsForNoScroll {
            if bounds.contains(point) {
                /// For points in empty areas, ignore interactions
                return nil
            }
        } else {
            /// For multi-event lists, ensure scroll responsiveness throughout
            if bounds.contains(point) {
                return scrollView
            }
        }
        
        return nil
    }
    
    /// Process scroll wheel events to improve responsiveness
    override func scrollWheel(with event: NSEvent) {
        if events.isEmpty || events.count <= maxEventsForNoScroll {
            super.scrollWheel(with: event)
            return
        }
        
        /// For multi-event lists, forward scroll events to scroll view
        scrollView?.scrollWheel(with: event)
    }
}
