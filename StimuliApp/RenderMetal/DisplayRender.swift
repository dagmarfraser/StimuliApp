//  StimuliApp is licensed under the MIT License.
//  Copyright © 2020 Rafael Marín. All rights reserved.
//  Adapted by Dagmar Scott Fraser in 2025
//  Added enhanced touch recovery to include force, and pen attitude
//  Added real time trails to touch events ising trailRender in Functions.metal

import Foundation
import MetalKit
import GameKit
import CommonCrypto

var elapsed: Double = 0

// MARK: - Protocol
protocol DisplayRenderDelegate: AnyObject {

    func addBackButton(position: FixedXButton,
                       markers: Bool,
                       markersSize: Int,
                       markersHorizontal: Int,
                       markersVertical: Int)

    func end()
    func clear()

    func drawText(text: TextObject)
    func deleteText(text: TextObject)
    func playVideo(video: VideoObject)
    func stopVideo()
    func playAudios(audio: [Float])
    func playAudio()
    func stopAudio(forceStop: Bool)
    func stopOneAudio()
    func showKeyboard(type: FixedKeyboard, inTitle: Bool)
    func settingTimeLabel()
    func settingKeyResponses()
    func showFirstMessageTest()
    func pauseToSync()
    func pauseToWarn(error: ErrorTracker)
}

// MARK: - DisplayRender
class DisplayRender {

    var device: MTLDevice
    var size: CGSize
    var previewScene: Bool
    weak var displayRenderDelegate: DisplayRenderDelegate?

    enum Status {
        case playing
        case stopped
        case plusButton
        case minusButton

        var toFloat: Float {
            switch self {
            case .playing: return 1
            case .stopped: return 0
            case .plusButton: return 1
            case .minusButton: return -1
            }
        }
    }

    //controlling things
    var timeInFrames: Int = 0
    var sectionNumber: Int = 0
    var randomSeed: Int = 1
    var responded: Bool = false
    var inactive: Bool = false
    var status: Status = .playing

    var counter = 0

    var touching = false
    var userResponseTemp: Float?
    var objectsTouched: Int?

    var keyboard: Bool = false
    var keyboardType: FixedKeyboard = .normal
    var responseInTitle: Bool = false

    var needToSync: Bool = false
    
    // Existing trail-related properties
    var trails: [TrailPoint] = []
    let maxTrailPoints = 1000 // Consider making this configurable
    var trailDecayRate: Float = 0.99  // Increased decay rate for longer-lasting trails
    var maxEffectivePoints = 60 // Set to ~0.25s at 240Hz sampling rate (60 points)
     
     // New buffer-related properties
     var trailBuffer: MTLBuffer?
     
     // Add timestamp for controlling buffer update frequency
     var lastTrailBufferUpdate: TimeInterval = 0
    
    // Modify existing trail-related properties
    struct TrailPoint {
        var position: SIMD2<Float>
        var opacity: Float
        var isCurrentPosition: Bool // Flag to indicate if this is the current nib position
    }
    
    // Current nib position for debugging
    var currentNibPosition: SIMD2<Float>? = nil

    func prepareTrailBuffer(device: MTLDevice) {
        // Create a buffer large enough to hold the maximum number of trail points
        let bufferSize = MemoryLayout<TrailPoint>.stride * maxTrailPoints
        trailBuffer = device.makeBuffer(length: bufferSize, options: [.storageModeShared])
        
        // Initialize empty trails
        trails = []
        currentNibPosition = nil
        updateTrailBuffer()
    }
    
    func addTrailPoint(_ point: SIMD2<Float>) {
        // Simplified adaptive sampling based on distance only
        if let lastPoint = trails.last {
            let distance = length(lastPoint.position - point)
            // Fixed threshold for better performance, simpler logic
            if distance < 4.0 {
                // Update just the current position marker without adding a new trail point
                updateCurrentPositionMarker(point)
                return
            }
        }
        
        // Track current nib position
        currentNibPosition = point
        
        // Add trail point with initial opacity
        let newPoint = TrailPoint(position: point, opacity: 0.95, isCurrentPosition: false)
        trails.append(newPoint)
        
        // Update the current position marker
        updateCurrentPositionMarker(point)
        
        // Apply uniform decay to all points - simpler and more efficient
        for i in 0..<trails.count {
            trails[i].opacity *= trailDecayRate
        }
        
        // Single filter pass for both opacity and max count
        
        // If we have too many points, combine the filtering operations
        if trails.count > maxEffectivePoints {
            // First, filter out low opacity points
            trails = trails.filter { $0.opacity > 0.05 || $0.isCurrentPosition }
            
            // Then if still too many, trim to the maximum allowed
            if trails.count > maxEffectivePoints {
                // Keep all current position markers and most recent points
                let markers = trails.filter { $0.isCurrentPosition }
                let regularPoints = trails.filter { !$0.isCurrentPosition }
                                .suffix(maxEffectivePoints - markers.count)
                
                trails = Array(regularPoints) + markers
            }
        }
        
        // Update buffer only when we've actually modified the trail points
        updateTrailBuffer()
    }
    
    // Helper method to update current position marker
    private func updateCurrentPositionMarker(_ point: SIMD2<Float>) {
        // Remove any existing current position markers
        trails = trails.filter { !$0.isCurrentPosition }
        
        // Add a new current position marker
        let currentMarker = TrailPoint(position: point, opacity: 1.0, isCurrentPosition: true)
        trails.append(currentMarker)
    }

    func updateTrailBuffer() {
        guard let buffer = trailBuffer, !trails.isEmpty else { return }
        
        // Simplified buffer update - no complex sampling logic
        // The points are already filtered in addTrailPoint
        
        let bufferPointer = buffer.contents().bindMemory(to: TrailPoint.self, capacity: maxTrailPoints)
        
        // Zero out the buffer first to prevent stale data
        for i in 0..<maxTrailPoints {
            bufferPointer[i] = TrailPoint(position: SIMD2<Float>(0, 0), opacity: 0, isCurrentPosition: false)
        }
        
        // Copy trail points directly to the buffer without additional processing
        // We've already filtered and sampled the points in addTrailPoint
        for (index, trail) in trails.enumerated() {
            if index < maxTrailPoints {
                bufferPointer[index] = trail
            }
        }
    }
    
    // Add this new batch processing method for more efficient trail handling
    func processTrailPointBatch(_ points: [SIMD2<Float>]) {
        guard !points.isEmpty else { return }
        
        // Process points in batch to reduce overhead
        var newPoints: [SIMD2<Float>] = []
        var currentPoint: SIMD2<Float>? = nil
        
        // First pass - apply distance filtering to avoid redundant points
        if let lastPoint = trails.last?.position {
            for point in points {
                let distance = length(lastPoint - point)
                if distance >= 4.0 { // Simple distance threshold
                    newPoints.append(point)
                }
                currentPoint = point // Always track current position
            }
        } else {
            // No existing trail points - use all provided points
            newPoints = points
            currentPoint = points.last
        }
        
        // Second pass - add trail points from filtered set
        for point in newPoints {
            let newPoint = TrailPoint(position: point, opacity: 0.95, isCurrentPosition: false)
            trails.append(newPoint)
        }
        
        // Add current position marker (separate from trail points)
        if let currentPoint = currentPoint {
            // Remove any existing current position markers
            trails = trails.filter { !$0.isCurrentPosition }
            
            // Add the new current position marker
            let currentMarker = TrailPoint(position: currentPoint, opacity: 1.0, isCurrentPosition: true)
            trails.append(currentMarker)
            
            // Update current nib position for debugging
            currentNibPosition = currentPoint
        }
        
        // Apply uniform decay to all points
        for i in 0..<trails.count {
            trails[i].opacity *= trailDecayRate
        }
        
        // Filter low opacity points and enforce maximum trail length
        // Combine these operations for better performance
        trails = trails.filter { $0.opacity > 0.05 || $0.isCurrentPosition }
        
        // Trim to maximum length if necessary
        if trails.count > maxEffectivePoints {
            let markers = trails.filter { $0.isCurrentPosition }
            let regularPoints = trails.filter { !$0.isCurrentPosition }
                           .suffix(maxEffectivePoints - markers.count)
            
            trails = Array(regularPoints) + markers
        }
        
        // We only trigger buffer update once per frame in the update() method,
        // not here, for better performance
        // updateTrailBuffer() - removed to avoid redundant updates
    }
    
    func clearTrails() {
        trails = []
        
        // Ensure buffer is completely cleared
        guard let buffer = trailBuffer else { return }
        let bufferPointer = buffer.contents().bindMemory(to: TrailPoint.self, capacity: maxTrailPoints)
        
        for i in 0..<maxTrailPoints {
            bufferPointer[i] = TrailPoint(position: SIMD2<Float>(0, 0), opacity: 0, isCurrentPosition: false)
        }
        
        // Reset current nib position
        currentNibPosition = nil
    }
    

    // MARK: - Init
    init(device: MTLDevice, size: CGSize, previewScene: Bool) {
        self.device = device
        self.size = size
        self.previewScene = previewScene

        // Initialize lastTrailBufferUpdate with current time
        lastTrailBufferUpdate = CACurrentMediaTime()
        
        // Prepare trail buffer once during initialization
        prepareTrailBuffer(device: device)
        
        initSceneZero()
    }

    func initSceneZero() {
        Task.shared.sectionTask = Task.shared.sectionZeroTask
        Task.shared.sceneTask = Task.shared.sectionZeroTask.sceneTasks[0]

        // Initialize trails if needed
        if Task.shared.sceneTask.responseType == .path {
            clearTrails()
            prepareTrailBuffer(device: device)
        }

        // in the first scene we give time to initialize the device and everything, so we use a queue
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: {
            self.displayRenderDelegate?.addBackButton(position: Task.shared.xButtonPosition,
                                                      markers: Task.shared.testUsesReferenceMakers,
                                                      markersSize: Task.shared.testReferenceMarkersSize,
                                                      markersHorizontal: Task.shared.testReferenceMarkersHorizontal,
                                                      markersVertical: Task.shared.testReferenceMarkersVertical)
        })

        switch Task.shared.preview {
        case .no:
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: {
                self.displayRenderDelegate?.showFirstMessageTest()
            })
        default:
            break
        }
    }

    func initScene() {

        Flow.shared.initScene = true

        displayRenderDelegate?.clear()

        timeInFrames = 0
        counter = 0

        touching = false
        userResponseTemp = nil
        objectsTouched = nil
        responded = false

        // Store reference to previous scene task for comparison
        let previousResponseType = Task.shared.sceneTask.responseType
        
        let trial = Task.shared.sectionTask.currentTrial
        Task.shared.sceneTask = Task.shared.sectionTask.sceneTasks[Task.shared.sectionTask.sceneNumber]
        
        // Clear trails when starting a new scene to prevent visual artifacts
        // Only clear if current or previous scene involves path responses
        if previousResponseType == .path || Task.shared.sceneTask.responseType == .path {
            clearTrails()
        }

        if Task.shared.testUsesTrackerSeeSo {
            if (trial == 0) {
                Task.shared.sceneTask.trackerResponses.append(TrackerResponse())
                Task.shared.sceneTask.distanceResponses.append(DistanceResponse())
            }
        } else if Task.shared.testUsesTrackerARKit {
            if (trial == 0) {
                Task.shared.sceneTask.distanceResponses.append(DistanceResponse())
            }
        }

        Task.shared.responseMovingObject = nil
        
        Task.shared.updateScene(device: device, trial: trial, status: status)

        Task.shared.userResponse = UserResponse()

        keyboard = Task.shared.sceneTask.responseType == .keyboard
        keyboardType = Task.shared.sceneTask.responseKeyboard
        responseInTitle = Task.shared.sceneTask.responseInTitle

        inactive = false

        displayRenderDelegate?.settingKeyResponses()

        displayRenderDelegate?.settingTimeLabel()
        
        displayRenderDelegate?.playAudios(audio: Task.shared.sceneTask.audioFloats[trial])
        
    }

    func update() -> Bool {
        guard !inactive else {
            return false
        }

        if needToSync {
            needToSync = false
            displayRenderDelegate?.pauseToSync()
        }

        if responded {
            responded = false
            changeDisplay(realTimeInFrames: timeInFrames)
        }
        
        if (Task.shared.testUsesTrackerSeeSo || Task.shared.testUsesTrackerARKit) && Task.shared.warningTrackerPause != .no {
            displayRenderDelegate?.pauseToWarn(error: Task.shared.warningTrackerPause)
        }
        
        if Task.shared.testUsesTrackerSeeSo || Task.shared.testUsesTrackerARKit {
            if Task.shared.warningTracker {
                Task.shared.sectionTask.respondedInTime = false
                changeDisplay(realTimeInFrames: timeInFrames)
                Task.shared.warningTracker = false
            }
        }
        
        updateLabel()
        
        // Only update the trail buffer at 60Hz even on 120Hz/240Hz displays
        // This reduces GPU load while still providing smooth visuals
        let currentTime = CACurrentMediaTime()
        if !trails.isEmpty && currentTime - lastTrailBufferUpdate >= 1.0/60.0 {
            updateTrailBuffer()
            lastTrailBufferUpdate = currentTime
        }

        let currentTrial = Task.shared.sectionTask.currentTrial

        while timeInFrames >= Task.shared.sceneTask.checkPoints[currentTrial][counter].time {

            let action = Task.shared.sceneTask.checkPoints[currentTrial][counter].action
            let objectNumber = Task.shared.sceneTask.checkPoints[currentTrial][counter].objectNumber

            if startStop(action: action, objectNumber: objectNumber) {
                if status != .stopped {
                    timeInFrames += 1
                }
                return true
            } else {
                counter += 1
            }
        }

        Task.shared.updateData(device: device,
                               trial: Task.shared.sectionTask.currentTrial,
                               timeInFrames: timeInFrames,
                               status: status)

        if status == .playing {
            timeInFrames += 1
        } else {
            status = .stopped
        }
        return false
    }

    func reverse() {
        guard counter > 0 else { return }

        let currentTrial = Task.shared.sectionTask.currentTrial

        while timeInFrames < Task.shared.sceneTask.checkPoints[currentTrial][counter - 1].time {

            let action = Task.shared.sceneTask.checkPoints[currentTrial][counter - 1].action
            let objectNumber = Task.shared.sceneTask.checkPoints[currentTrial][counter - 1].objectNumber

            startStopReversed(action: action, objectNumber: objectNumber)
            counter -= 1
            if counter == 0 {
                break
            }
        }
    }

    private func updateLabel() {
        guard previewScene else { return }
        if timeInFrames % (Flow.shared.settings.frameRate / 2) == 0 {
            displayRenderDelegate?.settingTimeLabel()
        }
    }

    func startStop(action: SceneTask.Action, objectNumber: Int) -> Bool {
        let trial = Task.shared.sectionTask.currentTrial
        switch action {
        case .endScene:
            if keyboard {
                inactive = true
                displayRenderDelegate?.showKeyboard(type: keyboardType, inTitle: responseInTitle)
            } else {
                changeDisplay(realTimeInFrames: timeInFrames)
            }
            return true
        case .startText:
            displayRenderDelegate?.drawText(text: Task.shared.sceneTask.textObjects[trial][objectNumber])
            return false
        case .endText:
            displayRenderDelegate?.deleteText(text: Task.shared.sceneTask.textObjects[trial][objectNumber])
            return false
        case .startVideo:
            displayRenderDelegate?.playVideo(video: Task.shared.sceneTask.videoObjects[trial][objectNumber])
            return false
        case .endVideo:
            displayRenderDelegate?.stopVideo()
            return false
        case .startSound:
            displayRenderDelegate?.playAudio()
            return false
        case .endSound:
            displayRenderDelegate?.stopOneAudio()
            return false
        }
    }

    func startStopReversed(action: SceneTask.Action, objectNumber: Int) {
        let trial = Task.shared.sectionTask.currentTrial
        switch action {
        case .endScene:
            break
        case .startText:
            displayRenderDelegate?.deleteText(text: Task.shared.sceneTask.textObjects[trial][objectNumber])
        case .endText:
            displayRenderDelegate?.drawText(text: Task.shared.sceneTask.textObjects[trial][objectNumber])
        case .startVideo:
            displayRenderDelegate?.stopVideo()
        case .endVideo:
            displayRenderDelegate?.playVideo(video: Task.shared.sceneTask.videoObjects[trial][objectNumber])
        case .startSound:
            displayRenderDelegate?.stopOneAudio()
        case .endSound:
            displayRenderDelegate?.playAudio()
        }
    }

    func changeDisplay(realTimeInFrames: Int) {
        guard !previewScene else {
            changeToSection(sectionNumber: 0)
            return
        }
        inactive = true
        if Task.shared.sectionTask.sceneNumber < Task.shared.sectionTask.sceneTasks.count - 1 && !Task.shared.warningTracker {
            changeToNextSceneInSection()
        } else {
            var exitLoop = false
            lastSceneOfSection()
            for condition in Task.shared.sectionTask.conditions where !exitLoop {
                guard let type = condition.type else {
                    if Task.shared.sectionTask.currentTrial + 1 < Task.shared.sectionTask.numberOfTrials {
                        changeToSection(sectionNumber: sectionNumber)
                    } else {
                        changeToSection(sectionNumber: condition.sectionNumber)
                    }
                    return
                }
                switch type {
                case .lastCorrect:
                    if Task.shared.sectionTask.last == 1 {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .lastIncorrect:
                    if Task.shared.sectionTask.last == 0 {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .lastResponded:
                    if Task.shared.sectionTask.respondedInTime {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .lastNotResponded:
                    if !Task.shared.sectionTask.respondedInTime {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .numberOfNotResponses:
                    if Task.shared.sectionTask.numberOfNotRespondedInTime == condition.n {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .numberCorrects:
                    if Task.shared.sectionTask.numberOfCorrects == condition.n {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .numberIncorrects:
                    if Task.shared.sectionTask.numberOfIncorrects == condition.n {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .numberOfResponses:
                    if Task.shared.sectionTask.numberOfRespondedInTime == condition.n {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .numberOfTrials:
                    if Task.shared.sectionTask.currentTrial + 1 == condition.n {
                        changeToSection(sectionNumber: condition.sectionNumber)
                        exitLoop = true
                    }
                case .biggerAccuracy:
                    let totalTrials = Task.shared.sectionTask.currentTrial + 1
                    let n = condition.n
                    if totalTrials % n == 0 {
                        let accuracy = Float(Task.shared.sectionTask.correctValue.suffix(n).reduce(0, +)) / Float(n)
                        if accuracy + Constants.epsilon >= condition.a {
                            changeToSection(sectionNumber: condition.sectionNumber)
                            exitLoop = true
                        }
                    }
                case .smallerAccuracy:
                    let totalTrials = Task.shared.sectionTask.currentTrial + 1
                    let n = condition.n
                    if totalTrials % n == 0 {
                        let accuracy = Float(Task.shared.sectionTask.correctValue.suffix(n).reduce(0, +)) / Float(n)
                        if accuracy < condition.a {
                            changeToSection(sectionNumber: condition.sectionNumber)
                            exitLoop = true
                        }
                    }
                }
            }
        }
    }

    func changeToNextSceneInSection() {
        Task.shared.previousSceneTask = Task.shared.sceneTask
        Task.shared.previousSceneTrial = Task.shared.sectionTask.totalTrials
        Task.shared.sceneTask.saveSceneData(trial: Task.shared.sectionTask.currentTrial)
        Task.shared.sectionTask.sceneNumber += 1
        initScene()
    }

    func lastSceneOfSection() {
        Task.shared.previousSceneTask = Task.shared.sceneTask
        Task.shared.previousSceneTrial = Task.shared.sectionTask.totalTrials
        Task.shared.sceneTask.saveSceneData(trial: Task.shared.sectionTask.currentTrial)
        
        let numberOfTrials = Task.shared.sectionTask.sceneTasks[0].realStartTime.count
        
        for sceneTask in Task.shared.sectionTask.sceneTasks {
            while sceneTask.realStartTime.count < numberOfTrials {
                sceneTask.realStartTime.append(Double.nan)
                sceneTask.realEndTime.append(Double.nan)
            }
        }
        if Task.shared.testUsesTrackerSeeSo {
            for sceneTask in Task.shared.sectionTask.sceneTasks {
                while sceneTask.trackerResponses.count < numberOfTrials {
                    sceneTask.trackerResponses.append(TrackerResponse())
                }
                while sceneTask.distanceResponses.count < numberOfTrials {
                    sceneTask.distanceResponses.append(DistanceResponse())
                }
                while sceneTask.userResponses.count < numberOfTrials {
                    sceneTask.userResponses.append(UserResponse())
                }
            }
        } else if Task.shared.testUsesTrackerARKit {
            for sceneTask in Task.shared.sectionTask.sceneTasks {
                while sceneTask.distanceResponses.count < numberOfTrials {
                    sceneTask.distanceResponses.append(DistanceResponse())
                }
                while sceneTask.userResponses.count < numberOfTrials {
                    sceneTask.userResponses.append(UserResponse())
                }
            }
        }
        
        Task.shared.sectionTask.sceneNumber = 0

        if Task.shared.sectionTask.respondedInTime {
            Task.shared.sectionTask.numberOfRespondedInTime += 1
            Task.shared.sectionTask.respondedValue.append(1)
        } else {
            Task.shared.sectionTask.numberOfNotRespondedInTime += 1
            Task.shared.sectionTask.respondedValue.append(0)
            if Task.shared.sectionTask.defaultValueNoResponse == nil || Task.shared.sectionTask.respondedOutTime {
                Task.shared.sectionTask.last = 0
            }
        }

        if Task.shared.sectionTask.last == 1 {
            Task.shared.sectionTask.numberOfCorrects += 1
            Task.shared.sectionTask.correctValue.append(1)
        } else {
            Task.shared.sectionTask.numberOfIncorrects += 1
            Task.shared.sectionTask.correctValue.append(0)
        }

    }

    func changeToSection(sectionNumber: Int) {
        Task.shared.sectionTask.respondedInTime = true
        Task.shared.sectionTask.respondedOutTime = false

        Task.shared.sectionTask.totalTrials += 1
        if Task.shared.sectionTask.currentTrial < Task.shared.sectionTask.numberOfTrials - 1 {
            Task.shared.sectionTask.currentTrial += 1
        } else {
            Task.shared.sectionTask.currentTrial = 0
        }

        Task.shared.updateDependentVariableTrial()

        if sectionNumber == -1 {
            inactive = true
            displayRenderDelegate?.end()
        } else {
            Task.shared.sectionTask = Task.shared.sectionTasks[sectionNumber]
            self.sectionNumber = sectionNumber
            initScene()
        }
    }
}
