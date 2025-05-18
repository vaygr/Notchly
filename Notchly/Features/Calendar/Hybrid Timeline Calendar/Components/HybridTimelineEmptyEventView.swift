//
//  HybridTimelineEmptyEventView.swift
//  Notchly
//
//  Created by Mason Blumling on 5/18/25.
//

import SwiftUI

/// Clean separated empty state component
struct HybridTimelineEmptyEventView: View {
    var body: some View {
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
                .modifier(BreathingAnimation())
            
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
    }
}

/// Optimized breathing animation modifier
struct BreathingAnimation: ViewModifier {
    @State private var isBreathing = false
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isBreathing ? 1.03 : 1.0)
            .onAppear {
                withAnimation(
                    Animation.easeInOut(duration: 1.8)
                        .repeatForever(autoreverses: true)
                ) {
                    isBreathing = true
                }
            }
    }
}
