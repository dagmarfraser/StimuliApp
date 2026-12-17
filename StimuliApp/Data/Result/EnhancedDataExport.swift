//  StimuliApp is licensed under the MIT License.
//  Copyright © 2025 Dagmar Scott Fraser. All rights reserved.
//  Added by Claude AI with Dagmar Scott Fraser in 2025

import Foundation
import UIKit

/// Handles export of enhanced touch data to CSV files
class EnhancedDataExport {
    
    /// Generates a CSV file for enhanced touch data
    /// - Parameters:
    ///   - data: Array of EnhancedTouchData to export
    ///   - baseFilename: Base filename without extension
    /// - Returns: URL of the created CSV file
    static func saveEnhancedCSV(data: [EnhancedTouchData], baseFilename: String) -> URL {
        let csvString = data.csvString
        
        let fileManager = FileManager.default
        let documentsDirectory = fileManager.urls(for: .documentDirectory, type: .userDomainMask).first!
        let exportDirectory = documentsDirectory.appendingPathComponent("ExportedResults", isDirectory: true)
        
        // Create directory if it doesn't exist
        if !fileManager.fileExists(atPath: exportDirectory.path) {
            try? fileManager.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        }
        
        let fileName = "\(baseFilename)_enhanced.stimuli.csv"
        let fileURL = exportDirectory.appendingPathComponent(fileName)
        
        do {
            try csvString.write(to: fileURL, atomically: true, encoding: .utf8)
            return fileURL
        } catch {
            print("Error saving enhanced CSV: \(error.localizedDescription)")
            return fileURL
        }
    }
    
    /// Exports all enhanced touch data for a result
    /// - Parameters:
    ///   - result: The Result object containing the data
    ///   - enhancedData: Array of enhanced touch data to export
    /// - Returns: URL of the created CSV file
    static func exportEnhancedDataForResult(result: Result, enhancedData: [EnhancedTouchData]) -> URL? {
        guard !enhancedData.isEmpty else { return nil }
        
        let baseFilename = "\(result.name.string)_\(result.dateStringForFile)"
        return saveEnhancedCSV(data: enhancedData, baseFilename: baseFilename)
    }
}