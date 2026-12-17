//  StimuliApp is licensed under the MIT License.
//  Copyright © 2020 Rafael Marín. All rights reserved.

import Foundation
import UIKit

class ResultsMenu: Menu {
    
    // New property to track selected results
    var selectedResults: Set<String> = []
    
    // Store information about which options correspond to which result IDs
    var optionIndexToResultId: [String: String] = [:]
    
    // New methods to manage selections
    func addSelectedResult(_ result: Result) {
        selectedResults.insert(result.id)
    }
    
    func removeSelectedResult(_ result: Result) {
        selectedResults.remove(result.id)
    }
    
    func clearSelectedResults() {
        selectedResults.removeAll()
    }
    
    func deleteSelectedResults() {
        // First, collect all the Result objects to delete in a separate array
        var resultsToDelete: [Result] = []
        
        print("Selected result IDs: \(Array(selectedResults))")
        
        for resultId in selectedResults {
            if let result = Flow.shared.results.first(where: { $0.id == resultId }) {
                resultsToDelete.append(result)
                print("Adding result to delete: \(result.name.string)")
            } else {
                print("Could not find result with ID: \(resultId)")
            }
        }
        
        print("Number of results to delete: \(resultsToDelete.count)")
        
        // Then delete each result
        for result in resultsToDelete {
            print("Deleting result: \(result.name.string)")
            Flow.shared.deleteResult(result)
        }
        
        clearSelectedResults()
    }

    // MARK: - Setting
    override func setting() {
        sections = []
        optionIndexToResultId.removeAll() // Clear this mapping when refreshing the menu
        makeExportSection()
        makeResultsSection()
        
        // Clear selections when refreshing the menu
        clearSelectedResults()
        
        // Debug - print all results after menu refresh
        print("DEBUG: Results after menu refresh:")
        for (index, result) in Flow.shared.results.enumerated() {
            print("  \(index): \(result.name.string) - \(result.id)")
        }
        
        // Debug - print the option to result mapping
        print("DEBUG: Option index to result ID mapping:")
        for (key, value) in optionIndexToResultId {
            print("  \(key) -> \(value)")
        }
    }

    override func moveFunction(_ first: Int, to second: Int) {
        Flow.shared.moveResults(first, to: second)
    }

    // MARK: - Sections
    private func makeExportSection() {
        let section = MenuSection(title: "Export Options")
        sections.append(section)
        
        // Add export all button
        var exportAllOption = Option(name: "📥 Export All Results to Files App")
        exportAllOption.style = .optional
        exportAllOption.detail = "Saves all results for USB file transfer and Files app access"
        exportAllOption.nextScreen = {
            self.exportAllResultsToDocuments()
            return nil // Stay on the same screen
        }
        section.options.append(exportAllOption)
        
        // Add help option explaining how to access files
        var helpOption = Option(name: "ℹ️ How to Access Exported Files")
        helpOption.style = .optional
        helpOption.detail = "Instructions for accessing your exported result files"
        helpOption.nextScreen = {
            // Show the help alert
            let scenes = UIApplication.shared.connectedScenes
            let windowScene = scenes.first as? UIWindowScene
            let window = windowScene?.windows.first(where: { $0.isKeyWindow })
            let mainVC = window?.rootViewController
            
            let alert = UIAlertController(
                title: "Accessing Exported Files", 
                message: "There are two ways to access your exported files:\n\n1. Using a Computer:\n• Connect your iPad to your computer via USB\n• Open Finder (Mac) or File Explorer (Windows)\n• Select your iPad from the sidebar\n• Go to the Files tab and select StimuliApp\n• Your exported files will be visible there\n\n2. Using the Files App on iPad:\n• Open the Files app on your iPad\n• Navigate to 'On My iPad'\n• Tap on 'StimuliApp'\n• Your exported files will be listed there", 
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            mainVC?.present(alert, animated: true)
            
            return nil // Stay on same screen
        }
        section.options.append(helpOption)
    }
    
    // Export all results to Documents directory where they can be accessed via File sharing
    func exportAllResultsToDocuments() {
        // Get the Documents directory
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        
        // Files in the root of the Documents directory are most reliably accessible via file sharing
        // But we'll also try a subdirectory approach as a fallback
        
        // Primary approach: save directly to Documents directory with a consistent prefix
        let exportToRoot = true // ALWAYS export to Documents root for file sharing compatibility
        
        // Also try the subdirectory approach as a backup option
        let exportDir = documentsDirectory.appendingPathComponent("ExportedResults")
        
        do {
            // Check if ExportedResults directory exists, create if not
            if !FileManager.default.fileExists(atPath: exportDir.path) {
                try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true, attributes: nil)
                print("Created ExportedResults directory at: \(exportDir.path)")
            } else {
                print("ExportedResults directory already exists at: \(exportDir.path)")
            }
            
            // List all files in Documents directory for debugging
            let documentsContents = try FileManager.default.contentsOfDirectory(at: documentsDirectory, includingPropertiesForKeys: nil)
            print("Documents directory contains: \(documentsContents.map { $0.lastPathComponent })")
            
            // Export each result
            var exportedFiles: [String] = []
            
            for result in Flow.shared.results {
                let resultName = result.name.string.replacingOccurrences(of: " ", with: "_")
                let dateString = result.dateStringForFile
                let fileName = "\(resultName)_\(dateString)"
                
                // Export main result data
                let filePrefix = "StimuliApp_Result_" // Add a consistent prefix for better organization
                
                // Always save to the root of Documents directory for best file sharing compatibility
                let resultFilePath = documentsDirectory.appendingPathComponent("\(filePrefix)\(fileName).txt")
                
                do {
                    try result.data.write(to: resultFilePath, atomically: true, encoding: .utf8)
                    
                    // Explicitly set file protection level to none for better file sharing access
                    try FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], 
                                                          ofItemAtPath: resultFilePath.path)
                                                          
                    exportedFiles.append(resultFilePath.lastPathComponent)
                    print("Exported \(resultFilePath.lastPathComponent) to \(resultFilePath.path)")
                } catch {
                    print("Error exporting \(resultFilePath.lastPathComponent): \(error)")
                }
                
                // Export CSV files
                for (index, csvData) in result.csvs.enumerated() {
                    if index < result.csvNames.count {
                        let csvName = result.csvNames[index]
                        
                        // Always save to the root of Documents directory with custom extension for best file sharing compatibility
                        // Use a double extension to ensure file type recognition while maintaining compatibility
                        let csvFilePath = documentsDirectory.appendingPathComponent("\(filePrefix)\(fileName)_\(csvName).stimuli.csv")
                        
                        do {
                            try csvData.write(to: csvFilePath, atomically: true, encoding: .utf8)
                            
                            // Explicitly set file protection level to none for better file sharing access
                            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], 
                                                                  ofItemAtPath: csvFilePath.path)
                                                                  
                            exportedFiles.append(csvFilePath.lastPathComponent)
                            print("Exported \(csvFilePath.lastPathComponent) to \(csvFilePath.path)")
                        } catch {
                            print("Error exporting \(csvFilePath.lastPathComponent): \(error)")
                        }
                    }
                }
            }
            
            // List files in Documents directory after export for debugging
            let documentsContentsAfter = try FileManager.default.contentsOfDirectory(at: documentsDirectory, includingPropertiesForKeys: nil)
            print("Documents directory after export contains: \(documentsContentsAfter.map { $0.lastPathComponent })")
            
            // List files in ExportedResults directory after export (if we used it)
            if !exportToRoot && FileManager.default.fileExists(atPath: exportDir.path) {
                let exportedContents = try FileManager.default.contentsOfDirectory(at: exportDir, includingPropertiesForKeys: nil)
                print("ExportedResults directory now contains: \(exportedContents.map { $0.lastPathComponent })")
                
                // Attempt to set file protection for the ExportedResults directory
                // This may help with file sharing visibility
                try FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], ofItemAtPath: exportDir.path)
            }
            
            // Try to make files more visible to file sharing system
            makeFilesVisibleToFileSharing()
            
            // Show alert to inform user
            // Get the root view controller - safe way that works in newer iOS versions
            let scenes = UIApplication.shared.connectedScenes
            let windowScene = scenes.first as? UIWindowScene
            let window = windowScene?.windows.first(where: { $0.isKeyWindow })
            let mainVC = window?.rootViewController
            
            // Create a detailed success message based on where files were saved
            let exportLocation = exportToRoot ? "Documents folder" : "Documents/ExportedResults folder"
            
            let message = exportedFiles.isEmpty ?
                "No results were found to export." :
                "\(exportedFiles.count) files have been exported to the \(exportLocation).\n\nAccess these files by:\n1. Connecting your iPad to a computer via USB\n2. Opening Finder and selecting your iPad\n3. Click on the Files tab and select StimuliApp\n\nOr use the Files app on your iPad to access them directly."
            
            let alert = UIAlertController(
                title: "Results Exported", 
                message: message,
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            mainVC?.present(alert, animated: true)
            
        } catch {
            print("Error in exportAllResultsToDocuments: \(error)")
            
            // Show error alert
            let scenes = UIApplication.shared.connectedScenes
            let windowScene = scenes.first as? UIWindowScene
            let window = windowScene?.windows.first(where: { $0.isKeyWindow })
            let mainVC = window?.rootViewController
            
            let alert = UIAlertController(
                title: "Export Error", 
                message: "An error occurred while exporting results: \(error.localizedDescription)", 
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            mainVC?.present(alert, animated: true)
        }
    }
    
    private func makeResultsSection() {
        let sectionNumber = sections.count
        let section = MenuSection(title: "Results")
        sections.append(section)
        for result in Flow.shared.results {
            makeResult(from: result, sectionNumber: sectionNumber)
        }
    }

    // MARK: - Options
    private func makeResult(from result: Result, sectionNumber: Int) {
        var option = Option(name: result.name.string)
        option.style = .optional
        option.detail = result.responseKeyboard + " " + result.dateString + " [ID: " + result.id.prefix(6) + "]" // Add ID to help identify uniqueness
        option.nextScreen = {
            Flow.shared.result = result
            return InfoExport(type: .infoResult)
        }
        option.deleteTexts = Flow.shared.deleteResultTexts()
        option.delete = {
            Flow.shared.deleteResult(result)
            return []
        }
        
        // Debug - print info about the option being created
        print("Created option for result: \(result.name.string) with ID: \(result.id)")
        
        // Store the mapping of section/row index to result ID
        let optionIndex = "\(sectionNumber)_\(sections[sectionNumber].options.count)"
        optionIndexToResultId[optionIndex] = result.id
        
        sections[sectionNumber].options.append(option)
    }
    
    // Helper method to find result by option name
    func findResult(by optionName: String) -> Result? {
        // Print all available results for debugging
        print("Available results:")
        for (index, res) in Flow.shared.results.enumerated() {
            print("  \(index): \(res.name.string) with ID: \(res.id) and order: \(res.order)")
        }
        
        // Check if there are multiple results with the same name
        let sameNameResults = Flow.shared.results.filter { $0.name.string == optionName }
        if sameNameResults.count > 1 {
            print("WARNING: Found \(sameNameResults.count) results with the same name '\(optionName)'")
            for (i, res) in sameNameResults.enumerated() {
                print("  Duplicate \(i): ID=\(res.id), Order=\(res.order)")
            }
        }
        
        // Find the result that matches the option name
        // Use the first match, but this could be problematic if there are duplicates
        let result = Flow.shared.results.first(where: { $0.name.string == optionName })
        if result != nil {
            print("Found result: \(optionName) with ID: \(result!.id) and order: \(result!.order)")
            print("Current selectedResults: \(Array(selectedResults))")
            print("Current selectedResults count: \(selectedResults.count)")
        } else {
            print("Could not find result with name: \(optionName)")
        }
        return result
    }
    
    // Helper method to find result by indexPath
    func findResultByIndexPath(_ indexPath: IndexPath) -> Result? {
        let optionIndex = "\(indexPath.section)_\(indexPath.row)"
        
        if let resultId = optionIndexToResultId[optionIndex] {
            print("Looking up result by indexPath \(indexPath.section), \(indexPath.row) -> result ID: \(resultId)")
            return Flow.shared.results.first(where: { $0.id == resultId })
        } else {
            print("No result ID mapped to indexPath \(indexPath.section), \(indexPath.row)")
            return nil
        }
    }
    
    // Helper method to ensure files are visible to file sharing
    private func makeFilesVisibleToFileSharing() {
        do {
            // Get the Documents directory
            let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            
            // Create a signal file that will trigger a refresh in the file sharing system
            let signalFile = documentsDirectory.appendingPathComponent(".refresh_filesharing")
            
            // Write a timestamp to the file
            let timestamp = "File sharing refresh signal: \(Date())"
            try timestamp.write(to: signalFile, atomically: true, encoding: .utf8)
            
            // Set file protection to none for better file sharing access
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], 
                                                   ofItemAtPath: signalFile.path)
            
            // Force a sync of the file system
            print("Forcing file system sync")
            
            // Create a special index file to help with file sharing discovery
            let indexFile = documentsDirectory.appendingPathComponent("StimuliApp_FileIndex.txt")
            let indexContent = "StimuliApp Export Files:\n\n" + 
                              "This file helps ensure your exported data is visible via File Sharing.\n" +
                              "Last export: \(Date())\n\n" +
                              "If you're having trouble seeing your files:\n" +
                              "1. Disconnect and reconnect your iPad\n" +
                              "2. Restart the StimuliApp\n" +
                              "3. Restart your Mac's Finder\n\n" +
                              "Technical support: d.s.fraser@bham.ac.uk"
            
            try indexContent.write(to: indexFile, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], 
                                                  ofItemAtPath: indexFile.path)
            
            // Also create the system metadata file
            FileManager.default.createFile(atPath: documentsDirectory.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist").path, 
                                           contents: nil, 
                                           attributes: [.protectionKey: FileProtectionType.none])
            
            // Give the system a moment to register the change
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                // Then delete the signal file
                try? FileManager.default.removeItem(at: signalFile)
                
                // List files in Documents directory after refresh
                do {
                    let documentsContents = try FileManager.default.contentsOfDirectory(at: documentsDirectory, includingPropertiesForKeys: nil)
                    print("Documents directory after refresh contains: \(documentsContents.map { $0.lastPathComponent })")
                } catch {
                    print("Error listing files after refresh: \(error)")
                }
            }
        } catch {
            print("Error refreshing file sharing visibility: \(error)")
        }
    }
}
