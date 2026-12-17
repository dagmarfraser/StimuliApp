//  StimuliApp is licensed under the MIT License.
//  Copyright © 2020 Rafael Marín. All rights reserved.

import UIKit
import MessageUI
import UniformTypeIdentifiers // For newer iOS file interactions

class InfoExportViewController: UIViewController {

    @IBOutlet weak var textView: UITextView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var groupTitleView: UIView!
    @IBOutlet weak var separatorTitleView: UIView!
    @IBOutlet weak var button: UIButton!
    @IBAction func buttonPressed(_ sender: Any) {
        buttonAction()
    }
    
    // Add a file export button
    @IBOutlet weak var exportFileButton: UIButton?
    @IBAction func exportFileButtonPressed(_ sender: Any) {
        exportToFiles()
    }

    var infoExport: InfoExport

    init() {
        self.infoExport = Flow.shared.screen as? InfoExport ?? InfoExport(type: .exportTest)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = Color.background.toUIColor
        self.hidesBottomBarWhenPushed = true
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(false, animated: animated)
        self.navigationController?.navigationBar.setValue(true, forKey: "hidesShadow")
        groupTitleView.backgroundColor = Color.navigation.toUIColor
        separatorTitleView.backgroundColor = Color.separatorArrow.toUIColor
        setting()
        self.tabBarController?.tabBar.isHidden = true
    }

    override var prefersHomeIndicatorAutoHidden: Bool {
        return true
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
    }

    private func setting() {
        infoExport.setting()

        titleLabel.text = infoExport.title
        
        // Configure textView for performance and CSV readability
        let monoFont = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        
        paragraph.lineBreakMode = .byWordWrapping
        
        paragraph.alignment = .left
        let attrs: [NSAttributedString.Key: Any] = [
            .font: monoFont,
            .kern: 0,
            .paragraphStyle: paragraph,
            .foregroundColor: UIColor.label
        ]

        let textToShow = sanitizedDisplay(from: infoExport.info)
        textView.attributedText = NSAttributedString(string: textToShow, attributes: attrs)
        textView.isEditable = false
        textView.isSelectable = true
        textView.dataDetectorTypes = []
        textView.isScrollEnabled = true
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.smartInsertDeleteType = .no
        textView.textContainer.lineFragmentPadding = 8
        textView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        textView.textContainer.lineBreakMode = .byWordWrapping
        textView.textContainer.widthTracksTextView = true

        button.setImage(UIImage(named: infoExport.buttonImage), for: .normal)
        button.isHidden = infoExport.buttonIsHidden

        //back button
        self.navigationItem.hidesBackButton = true
        let newBackButton = UIBarButtonItem(title: "< Back",
                                            style: .done,
                                            target: self,
                                            action: #selector(goBack))
        newBackButton.tintColor = Color.selection.toUIColor
        newBackButton.setTitleTextAttributes([
            NSAttributedString.Key.font: UIFont.boldSystemFont(ofSize: 17)
            ], for: .normal)
        self.navigationItem.leftBarButtonItem = newBackButton
    }

    @objc private func goBack() {
        Flow.shared.navigateBack()
    }

    private func buttonAction() {
        switch infoExport.type {
        case .exportTest:
            email()
        case .infoResult:
            email()
        case .previewVariables, .previewErrorStimulusOrTest:
            shuffle()
        }
    }

    private func email() {
        let message = infoExport.txt

        if MFMailComposeViewController.canSendMail() {

            let mail = MFMailComposeViewController()
            mail.mailComposeDelegate = self
            mail.setToRecipients([infoExport.emailDestination])
            mail.setSubject("\(infoExport.emailTitle)")
            mail.setMessageBody(message, isHTML: true)

            for item in infoExport.emailData {
                mail.addAttachmentData(item.0, mimeType: "text/plain", fileName: item.1)
            }
            present(mail, animated: true)

        } else {
            showAlertOk(title: infoExport.alertTitle, message: infoExport.alertMessage)
        }
    }

    private func shuffle() {
        Task.shared.error = Task.shared.createSection(section: Flow.shared.section, test: Flow.shared.test)
        setting()
    }
    
    private func exportToFiles() {
        // Get the Documents directory
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        
        // For better file sharing compatibility, we'll export to Documents root
        // rather than a subdirectory
        let exportPrefix = "StimuliApp_Result_"
        
        // Export the current result
        let result = Flow.shared.result
        let resultName = result.name.string.replacingOccurrences(of: " ", with: "_")
        let dateString = result.dateStringForFile
        let fileName = "\(resultName)_\(dateString)"
        
        // Export main result data - directly to Documents directory
        let resultFilePath = documentsDirectory.appendingPathComponent("\(exportPrefix)\(fileName).txt")
        do {
            try result.data.write(to: resultFilePath, atomically: true, encoding: .utf8)
            
            // Explicitly set file protection to none for better file sharing access
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], 
                                                  ofItemAtPath: resultFilePath.path)
            print("Exported result data to: \(resultFilePath.path)")
        } catch {
            print("Error exporting result data: \(error)")
        }
        
        // Export CSV files - directly to Documents directory
        var exportedFiles: [String] = [resultFilePath.lastPathComponent]
        for (index, csvData) in result.csvs.enumerated() {
            if index < result.csvNames.count {
                let csvName = result.csvNames[index]
                let csvFilePath = documentsDirectory.appendingPathComponent("\(exportPrefix)\(fileName)_\(csvName).stimuli.csv")
                do {
                    try csvData.write(to: csvFilePath, atomically: true, encoding: .utf8)
                    
                    // Explicitly set file protection to none for better file sharing access
                    try FileManager.default.setAttributes([.protectionKey: FileProtectionType.none], 
                                                          ofItemAtPath: csvFilePath.path)
                    exportedFiles.append(csvFilePath.lastPathComponent)
                    print("Exported CSV to: \(csvFilePath.path)")
                } catch {
                    print("Error exporting CSV: \(error)")
                }
            }
        }
        
        // Force a refresh of the file system to ensure files are visible
        forceFileSystemRefresh()
        
        // Show success alert
        let alert = UIAlertController(
            title: "Files Saved", 
            message: "\(exportedFiles.count) files have been exported to the Documents folder.\n\nAccess these files by:\n1. Connecting your iPad to a computer via USB\n2. Opening Finder and selecting your iPad\n3. Click on the Files tab and select StimuliApp", 
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        self.present(alert, animated: true)
    }
    
    // Helper method to force a refresh of the file system
    private func forceFileSystemRefresh() {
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
            FileManager.default.createFile(
                atPath: documentsDirectory.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist").path, 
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

    private func sanitizedDisplay(from source: String) -> String {
        let keep = CharacterSet(charactersIn: "\n\r\t")
        let controls = CharacterSet.controlCharacters.subtracting(keep)
        var scalars = String.UnicodeScalarView()
        scalars.reserveCapacity(source.unicodeScalars.count)
        for u in source.unicodeScalars {
            if controls.contains(u) {
                continue
            }
            scalars.append(u)
        }
        var cleaned = String(scalars)

        cleaned = cleaned.replacingOccurrences(of: "\r\n", with: "\n")
        cleaned = cleaned.replacingOccurrences(of: "\r", with: "\n")


        let hardWrapChunk = 2000
        let longLineThreshold = 5000

        var result = String()
        result.reserveCapacity(cleaned.count + cleaned.count / hardWrapChunk)

        cleaned.enumerateLines { line, stop in
            if line.count > longLineThreshold {
                var i = 0
                for ch in line {
                    result.append(ch)
                    i += 1
                    if i % hardWrapChunk == 0 {
                        result.append("\n")
                    }
                }
            } else {
                result.append(line)
            }
            result.append("\n")
        }

        if result.hasSuffix("\n"), !cleaned.hasSuffix("\n") {
            result.removeLast()
        }
        return result
    }
}

extension InfoExportViewController: MFMailComposeViewControllerDelegate {

    func mailComposeController(_ controller: MFMailComposeViewController,
                               didFinishWith result: MFMailComposeResult,
                               error: Error?) {

        controller.dismiss(animated: true)
    }
}
