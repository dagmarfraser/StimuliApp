//  StimuliApp is licensed under the MIT License.
//  Copyright © 2025 Dagmar Scott Fraser. All rights reserved.
//  Added by Claude AI with Dagmar Scott Fraser in 2025

import UIKit

/// Enhanced touch data structure that captures detailed information about touch events
struct EnhancedTouchData {
    /// Position of the touch
    var position: CGPoint
    
    /// Original timestamp from the system (absolute time)
    var timestamp: TimeInterval
    
    /// Frame count when the touch occurred
    var frameCount: Int
    
    /// Force of the touch (pressure)
    var force: CGFloat
    
    /// Altitude angle of the touch (for Apple Pencil)
    var altitudeAngle: CGFloat
    
    /// Azimuth angle of the touch (for Apple Pencil)
    var azimuthAngle: CGFloat
    
    /// Azimuth unit vector of the touch (for Apple Pencil)
    var azimuthVector: CGVector
    
    /// Type of touch
    var touchType: UITouch.TouchType
    
    /// Computed property that returns time in seconds relative to test start time
    var timeInSeconds: Double {
        return Double(frameCount) / Double(Flow.shared.test.frameRateIntValue)
    }
}

// Extension to handle CSV export for enhanced touch data
extension EnhancedTouchData {
    /// Header for CSV export
    static var csvHeader: String {
        return "x,y,force,frame_count,time_seconds,altitude_angle,azimuth_angle,azimuth_x,azimuth_y,touch_type"
    }
    
    /// Convert touch data to CSV row
    var csvRow: String {
        return "\(position.x),\(position.y),\(force),\(frameCount),\(timeInSeconds),\(altitudeAngle),\(azimuthAngle),\(azimuthVector.dx),\(azimuthVector.dy),\(touchType.rawValue)"
    }
}

// Extension to add batch CSV export functionality
extension Array where Element == EnhancedTouchData {
    /// Generate CSV string from an array of enhanced touch data
    var csvString: String {
        guard !self.isEmpty else { return EnhancedTouchData.csvHeader }
        
        let headerRow = EnhancedTouchData.csvHeader
        let dataRows = self.map { $0.csvRow }.joined(separator: "\n")
        
        return headerRow + "\n" + dataRows
    }
}