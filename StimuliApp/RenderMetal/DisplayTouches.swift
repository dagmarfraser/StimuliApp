//  StimuliApp is licensed under the MIT License.
//  Copyright © 2020 Rafael Marín. All rights reserved.
//  Adapted by Dagmar Scott Fraser in 2025
//  Added enhanced touch recovery to include force, and pen attitude
//  Added real time trails to touch events ising trailRender in Functions.metal

import MetalKit

struct TouchInView {

    var touch: UITouch
    var time: Double
    var view: UIView
    var originX: Float
    var originY: Float
    var coordinates: FixedPositionResponse
    var unit: Unit
    var unit1: Unit

    var location: CGPoint
    var screenSize: CGSize
    var screenRetina: CGFloat

    var realX: Float
    var realY: Float

    var x: Float
    var y: Float

    var realPolar: (radius: Float, angle: Float)
    var polar: (radius: Float, angle: Float)
    // Enhanced touch data
    var enhancedData: EnhancedTouchData

    init(touch: UITouch,
         time: Double,
         view: UIView,
         originX: Float,
         originY: Float,
         coordinates: FixedPositionResponse,
         unit: Unit,
         unit1: Unit) {

        self.touch = touch
        self.time = time
        self.view = view
        self.originX = originX
        self.originY = originY
        self.coordinates = coordinates
        self.unit = unit
        self.unit1 = unit1

        self.location = touch.location(in: view)
        self.screenSize = view.bounds.size
        self.screenRetina = UIScreen.main.scale
        
        self.realX = Float((location.x - screenSize.width / 2) * screenRetina)
        self.realY = Float((-location.y + screenSize.height / 2) * screenRetina)

        self.x = (realX - originX) / unit.factor
        self.y = (realY - originY) / unit1.factor

        self.realPolar = AppUtility.cartesianToPolar(xPos: realX - originX, yPos: realY - originY)
        self.polar = (radius: realPolar.0 / unit.factor, angle: realPolar.1 / unit1.factor)
        self.enhancedData = EnhancedTouchData(
        position: location,
        timestamp: touch.timestamp,  // Original timestamp from the system (absolute time)
        force: touch.force,
        altitudeAngle: touch.altitudeAngle,
        azimuthAngle: touch.azimuthAngle(in: view),
        azimuthVector: touch.azimuthUnitVector(in: view),
        touchType: touch.type
        )
    }
}


extension DisplayRender {
    
    func touchesBegan(_ view: UIView, touches: Set<UITouch>, with event: UIEvent?) {
        guard let uitouch = touches.first else { return }
        guard let coalescedTouches = event?.coalescedTouches(for: uitouch) else { return }
        guard let touch = coalescedTouches.first else { return }
        
        let trial = Task.shared.sectionTask.currentTrial
        let array = Task.shared.sceneTask.realStartTime
        guard (0 <= trial && trial < array.count) else { return }
        
        let time = touch.timestamp - array[trial]
        
        Task.shared.sceneTask.badTiming = time < Task.shared.sceneTask.responseStart
            || time > Task.shared.sceneTask.responseEnd

        guard !Task.shared.sceneTask.badTiming || Task.shared.sceneTask.responseOutWindow else { return }

        touching = true
        
        let touchInView = TouchInView(touch: touch,
                                      time: touch.timestamp,
                                      view: view,
                                      originX: Task.shared.sceneTask.responseOrigin.x,
                                      originY: Task.shared.sceneTask.responseOrigin.y,
                                      coordinates: Task.shared.sceneTask.responseCoordinates,
                                      unit: Task.shared.sceneTask.responseFirstUnit,
                                      unit1: Task.shared.sceneTask.responseSecondUnit)

        Task.shared.userResponse.enhancedTouchData.append(touchInView.enhancedData)
        
        switch Task.shared.sceneTask.responseType {
        case .leftRight:
            leftRightTouch(touchInView: touchInView)
        case .topBottom:
            topBottomTouch(touchInView: touchInView)
        case .touch:
            touchTouch(touchInView: touchInView)
        case .path:
            touchPath(touchInView: touchInView)
        case .touchObject:
            touchObjectTouch(touchInView: touchInView)
        case .twoFingersTouch:
            var twoTouches: [TouchInView] = []
            if let eventTouches = event?.allTouches {
                for t in eventTouches {
                    twoTouches.append(TouchInView(touch: t,
                                                  time: touch.timestamp,
                                                  view: view,
                                                  originX: Task.shared.sceneTask.responseOrigin.x,
                                                  originY: Task.shared.sceneTask.responseOrigin.y,
                                                  coordinates: Task.shared.sceneTask.responseCoordinates,
                                                  unit: Task.shared.sceneTask.responseFirstUnit,
                                                  unit1: Task.shared.sceneTask.responseSecondUnit))
                    if twoTouches.count == 2 {
                        twoFingersTouch(touchInView1: twoTouches[0], touchInView2: twoTouches[1])
                        break
                    }
                }
            }
        case .touchMultipleObjects:
            multipleObjectsTouch(touchInView: touchInView)
        case .moveObject, .keyboard, .keys, .none, .lift:
            break
        }
    }

    func touchesMoved(_ view: UIView, touches: Set<UITouch>, with event: UIEvent?) {
        touching = true
        switch Task.shared.sceneTask.responseType {
        case .path:
            // Optimize the touch event handling through batching and sampling
            let responseOriginX = Task.shared.sceneTask.responseOrigin.x
            let responseOriginY = Task.shared.sceneTask.responseOrigin.y
            let responseCoordinates = Task.shared.sceneTask.responseCoordinates
            let responseFirstUnit = Task.shared.sceneTask.responseFirstUnit
            let responseSecondUnit = Task.shared.sceneTask.responseSecondUnit
            let responseStart = Task.shared.sceneTask.responseStart
            let responseEnd = Task.shared.sceneTask.responseEnd
            let responseOutWindow = Task.shared.sceneTask.responseOutWindow

            // Scene start = presented time of the scene's first frame (same clock as touch.timestamp)
            let trial = Task.shared.sectionTask.currentTrial
            let startTimes = Task.shared.sceneTask.realStartTime
            guard (0 <= trial && trial < startTimes.count) else { return }
            let sceneStart = startTimes[trial]

            // Collection for screen coordinates (for visualization)
            var touchPoints: [SIMD2<Float>] = []
            // Flag to track if we need to record data
            var shouldRecordUserData = false
            
            for uitouch in touches {
                if let coalescedTouches = event?.coalescedTouches(for: uitouch) {
                    let predictedTouches = event?.predictedTouches(for: uitouch) ?? []
                    let touchCount = coalescedTouches.count
                    
                    // Process all coalesced touches for high-frequency capture (240Hz Apple Pencil)
                    for i in 0..<touchCount {
                        let touch = coalescedTouches[i]
                        let time = touch.timestamp - sceneStart

                        let badTiming = time < responseStart || time > responseEnd
                        guard !badTiming || responseOutWindow else { continue }
                        
                        // Cache calculations to avoid redundant work
                        let location = touch.location(in: view)
                        let screenSize = view.bounds.size
                        let screenRetina = UIScreen.main.scale
                        
                        let realX = Float((location.x - screenSize.width / 2) * screenRetina)
                        let realY = Float((-location.y + screenSize.height / 2) * screenRetina)
                        
                        touchPoints.append(SIMD2<Float>(realX, realY))
                        
                        // Calculate values for data storage (always store all points for enhanced data)
                        let x = (realX - responseOriginX) / responseFirstUnit.factor
                        let y = (realY - responseOriginY) / responseSecondUnit.factor
                        let realPolar = AppUtility.cartesianToPolar(xPos: realX - responseOriginX, yPos: realY - responseOriginY)
                        let polar = (radius: realPolar.0 / responseFirstUnit.factor, angle: realPolar.1 / responseSecondUnit.factor)
                        
                        // Create enhanced data for EVERY touch point at full 240Hz
                        let enhancedData = EnhancedTouchData(
                            position: location,
                            timestamp: touch.timestamp,
                            force: touch.force,
                            altitudeAngle: touch.altitudeAngle,
                            azimuthAngle: touch.azimuthAngle(in: view),
                            azimuthVector: touch.azimuthUnitVector(in: view),
                            touchType: touch.type
                        )
                        Task.shared.userResponse.enhancedTouchData.append(enhancedData)
                        
                        // Record every coalesced sample in the standard data too (no downsampling)
                        Task.shared.userResponse.xTouches.append(x)
                        Task.shared.userResponse.yTouches.append(y)
                        Task.shared.userResponse.radiusTouches.append(polar.radius)
                        Task.shared.userResponse.angleTouches.append(polar.angle)
                        Task.shared.userResponse.clocks.append(touch.timestamp)  // raw, like upstream
                    }
                    
                    // Always include the most recent touch point for visualization
                    let lastTouch = coalescedTouches[touchCount - 1]
                    let location = lastTouch.location(in: view)
                    let screenSize = view.bounds.size
                    let screenRetina = UIScreen.main.scale
                    
                    let realX = Float((location.x - screenSize.width / 2) * screenRetina)
                    let realY = Float((-location.y + screenSize.height / 2) * screenRetina)
                    
                    touchPoints.append(SIMD2<Float>(realX, realY))
                    
                    // Add just one predicted point for smooth trails during fast movement
                    if predictedTouches.count > 0 && touchCount > 2 {
                        let touch = predictedTouches[0]
                        let location = touch.location(in: view)
                        let screenSize = view.bounds.size
                        let screenRetina = UIScreen.main.scale
                        
                        let realX = Float((location.x - screenSize.width / 2) * screenRetina)
                        let realY = Float((-location.y + screenSize.height / 2) * screenRetina)
                        
                        touchPoints.append(SIMD2<Float>(realX, realY))
                    }
                }
            }
            
            // Process trail points in a batch - create a temporary array for the batch
            if !touchPoints.isEmpty {
                // Use a separate batch processing method for better performance
                processTrailPointBatch(touchPoints)
            }
        case .moveObject:
            moveObjectTouches(touches: touches, event: event, view: view)
        case .leftRight, .topBottom, .touch, .twoFingersTouch, .touchObject,
             .touchMultipleObjects, .keyboard, .keys, .none, .lift:
            // No special handling needed for these response types during move
            break
        }
    }

    func touchesEnded(_ view: UIView, touches: Set<UITouch>, with event: UIEvent?) {
        switch Task.shared.sceneTask.responseType {
        case .lift:
            // Existing lift case logic
            guard let uitouch = touches.first else { return }
            guard let coalescedTouches = event?.coalescedTouches(for: uitouch) else { return }
            guard let touch = coalescedTouches.first else { return }

            let trial = Task.shared.sectionTask.currentTrial
            let array = Task.shared.sceneTask.realStartTime
            guard (0 <= trial && trial < array.count) else { return }
            
            let time = touch.timestamp - array[trial]

            Task.shared.sceneTask.badTiming = time < Task.shared.sceneTask.responseStart
                || time > Task.shared.sceneTask.responseEnd

            guard !Task.shared.sceneTask.badTiming || Task.shared.sceneTask.responseOutWindow else { return }

            touching = false

            Task.shared.userResponse.float = Task.shared.sceneTask.responseObject[0]
            if let float = Task.shared.userResponse.float {
                Task.shared.userResponse.string = String(float)
            }

            Task.shared.userResponse.clocks.append(touch.timestamp)
            Task.shared.responseMovingObject = nil
            Task.shared.userResponse.liftClock = touch.timestamp
            displayRenderDelegate?.stopAudio(forceStop: false)
            responded = true

        case .moveObject:
            // Existing moveObject case logic
            guard touching else { return }
            guard let uitouch = touches.first else { return }
            guard let coalescedTouches = event?.coalescedTouches(for: uitouch) else { return }
            guard let touch = coalescedTouches.first else { return }

            let trial = Task.shared.sectionTask.currentTrial
            let array = Task.shared.sceneTask.realStartTime
            guard (0 <= trial && trial < array.count) else { return }
            
            let time = touch.timestamp - array[trial]

            Task.shared.sceneTask.badTiming = time < Task.shared.sceneTask.responseStart
                || time > Task.shared.sceneTask.responseEnd

            guard !Task.shared.sceneTask.badTiming || Task.shared.sceneTask.responseOutWindow else { return }

            touching = false
            Task.shared.responseMovingObject = nil

            if let userResponseTemp = userResponseTemp, Task.shared.sceneTask.endPath == .lift {
                Task.shared.userResponse.float = userResponseTemp
                if let float = Task.shared.userResponse.float {
                    Task.shared.userResponse.string = String(float)
                }
                Task.shared.userResponse.liftClock = touch.timestamp
                displayRenderDelegate?.stopAudio(forceStop: false)
                responded = true
            }
            
        case .path:
            guard touching else { return }
            guard let uitouch = touches.first else { return }
            guard let coalescedTouches = event?.coalescedTouches(for: uitouch) else { return }
            guard let touch = coalescedTouches.first else { return }

            let trial = Task.shared.sectionTask.currentTrial
            let array = Task.shared.sceneTask.realStartTime
            guard (0 <= trial && trial < array.count) else { return }
            
            let time = touch.timestamp - array[trial]

            Task.shared.sceneTask.badTiming = time < Task.shared.sceneTask.responseStart
                || time > Task.shared.sceneTask.responseEnd

            guard !Task.shared.sceneTask.badTiming || Task.shared.sceneTask.responseOutWindow else { return }

            touching = false
            Task.shared.responseMovingObject = nil

            // Record lift time (raw touch.timestamp, as upstream now stores all clocks)
            Task.shared.userResponse.liftClock = touch.timestamp

            // Mark the trial as answered (so respondedInTime is not set to false),
            // but leave responded = false so several strokes can still be drawn
            if Task.shared.userResponse.string == nil {
                Task.shared.userResponse.string = "path"
            }

            // Fade out the trails when stylus is lifted
            fadeTrails()

            // Don't end the trial yet - this allows multiple touch-lift cycles

        case .leftRight, .topBottom, .touch, .twoFingersTouch, .touchObject,
             .touchMultipleObjects, .keyboard, .keys, .none:
            // No special handling for these during touchesEnded
            return
        }
    }
    
    func fadeTrails() {
        // Very aggressive fade to quickly remove trails when lifting stylus
        for i in 0..<trails.count {
            trails[i].opacity *= 0.15 // Extremely aggressive fade - points disappear almost immediately
        }
        
        // Only keep the most recent few points with reasonable opacity for a clean finish
        trails = trails.filter { $0.opacity > 0.03 }
        
        // Keep at most 20 most recent points after lifting (up from 10)
        if trails.count > 20 {
            trails = Array(trails.suffix(20))
        }
        
        // Force an immediate buffer update to reflect the faded trails
        // Rather than waiting for the next frame
        updateTrailBuffer()
        lastTrailBufferUpdate = CACurrentMediaTime() // Reset timer for future updates
    }
    

    func leftRightTouch(touchInView: TouchInView) {
        if touchInView.location.x < touchInView.screenSize.width / 3 {
            Task.shared.userResponse.float = Task.shared.sceneTask.responseObject[0]
            if let float = Task.shared.userResponse.float {
                Task.shared.userResponse.string = String(float)
            }
            Task.shared.userResponse.xTouches.append(touchInView.x)
            Task.shared.userResponse.yTouches.append(touchInView.y)
            Task.shared.userResponse.clocks.append(touchInView.time)
            displayRenderDelegate?.stopAudio(forceStop: false)
            responded = true
        } else if touchInView.location.x > 2 * touchInView.screenSize.width / 3 {
            Task.shared.userResponse.float = Task.shared.sceneTask.responseObject[1]
            if let float = Task.shared.userResponse.float {
                Task.shared.userResponse.string = String(float)
            }
            Task.shared.userResponse.xTouches.append(touchInView.x)
            Task.shared.userResponse.yTouches.append(touchInView.y)
            Task.shared.userResponse.clocks.append(touchInView.time)
            displayRenderDelegate?.stopAudio(forceStop: false)
            responded = true
        }
    }

    func topBottomTouch(touchInView: TouchInView) {
        if touchInView.location.y < touchInView.screenSize.height / 3 {
            Task.shared.userResponse.float = Task.shared.sceneTask.responseObject[0]
            if let float = Task.shared.userResponse.float {
                Task.shared.userResponse.string = String(float)
            }
            Task.shared.userResponse.xTouches.append(touchInView.x)
            Task.shared.userResponse.yTouches.append(touchInView.y)
            Task.shared.userResponse.clocks.append(touchInView.time)
            displayRenderDelegate?.stopAudio(forceStop: false)
            responded = true
        } else if touchInView.location.y > 2 * touchInView.screenSize.height / 3 {
            Task.shared.userResponse.float = Task.shared.sceneTask.responseObject[1]
            if let float = Task.shared.userResponse.float {
                Task.shared.userResponse.string = String(float)
            }
            Task.shared.userResponse.xTouches.append(touchInView.x)
            Task.shared.userResponse.yTouches.append(touchInView.y)
            Task.shared.userResponse.clocks.append(touchInView.time)
            displayRenderDelegate?.stopAudio(forceStop: false)
            responded = true
        }
    }

    func touchTouch(touchInView: TouchInView) {
        Task.shared.userResponse.xTouches.append(touchInView.x)
        Task.shared.userResponse.yTouches.append(touchInView.y)
        let polar = touchInView.polar
        Task.shared.userResponse.radiusTouches.append(polar.radius)
        Task.shared.userResponse.angleTouches.append(polar.angle)
        Task.shared.userResponse.clocks.append(touchInView.time)
        displayRenderDelegate?.stopAudio(forceStop: false)
        Task.shared.userResponse.string = "touch"
        responded = true
    }

    func twoFingersTouch(touchInView1: TouchInView, touchInView2: TouchInView) {
        Task.shared.userResponse.xTouches.append(touchInView1.x)
        Task.shared.userResponse.yTouches.append(touchInView1.y)
        let polar = touchInView1.polar
        Task.shared.userResponse.radiusTouches.append(polar.radius)
        Task.shared.userResponse.angleTouches.append(polar.angle)
        Task.shared.userResponse.clocks.append(touchInView1.time)

        Task.shared.userResponse.xTouch2 = touchInView2.x
        Task.shared.userResponse.yTouch2 = touchInView2.y
        let polar2 = touchInView2.polar
        Task.shared.userResponse.radiusTouch2 = polar2.radius
        Task.shared.userResponse.angleTouch2 = polar2.angle

        displayRenderDelegate?.stopAudio(forceStop: false)
        Task.shared.userResponse.string = "two fingers touch"
        responded = true
    }

    func touchPath(touchInView: TouchInView) {
        Task.shared.userResponse.xTouches.append(touchInView.x)
        Task.shared.userResponse.yTouches.append(touchInView.y)
        let polar = touchInView.polar
        Task.shared.userResponse.radiusTouches.append(polar.radius)
        Task.shared.userResponse.angleTouches.append(polar.angle)
        Task.shared.userResponse.clocks.append(touchInView.time)
        // enhancedData for this sample is already appended in touchesBegan

        // Use the batch processing method instead of individual point processing
        // This is more efficient for initial touch events
        processTrailPointBatch([SIMD2<Float>(touchInView.realX, touchInView.realY)])
    }

    func isTouched(object: Int, trial: Int, touchInView: TouchInView) -> Bool {
        guard DataTask.activatedBools[object] else { return false }

        let centerX = Task.shared.sceneTask.xCenter0[trial][object]
        let centerY = Task.shared.sceneTask.yCenter0[trial][object]
        let xSize = Task.shared.sceneTask.xSizeMax0[trial][object]
        let ySize = Task.shared.sceneTask.ySizeMax0[trial][object]

        let rotation = DataTask.metalValues[object][MetalValues.rotation]
        let shapeType = DataTask.metalValues[object][MetalValues.shapeType]

        var posX = touchInView.realX - centerX
        var posY = touchInView.realY - centerY

        let rotatedX = posX * cos(rotation) + posY * sin(rotation)
        let rotatedY = -posX * sin(rotation) + posY * cos(rotation)
        posX = rotatedX
        posY = rotatedY

        if shapeType == 0 {        //rectangle
            if abs(posX) < xSize / 2 && abs(posY) < ySize / 2 {
                return true
            } else {
                return false
            }
        } else if shapeType == 1 {        //ellipse
            if pow(posX, 2) / pow(xSize / 2, 2) + pow(posY, 2) / pow(ySize / 2, 2) < 1 {
                return true
            } else {
                return false
            }
        } else {         //cross, polygon, ring, wedge
            if pow(posX, 2) + pow(posY, 2) < pow(xSize / 2, 2) {
                return true
            } else {
                return false
            }
        }
    }

    func touchObjectTouch(touchInView: TouchInView) {
        let trial = Task.shared.sectionTask.currentTrial
        let numberOfObjects = DataTask.metalValues.count
        var allowBackground = true

        for object in (0 ..< numberOfObjects).reversed() {
            if isTouched(object: object, trial: trial, touchInView: touchInView) {
                allowBackground = false
                if let objectValue = Task.shared.sceneTask.responseObject[object] {
                    Task.shared.userResponse.float = objectValue
                    if let float = Task.shared.userResponse.float {
                        Task.shared.userResponse.string = String(float)
                    }
                    Task.shared.userResponse.xTouches.append(touchInView.x)
                    Task.shared.userResponse.yTouches.append(touchInView.y)
                    Task.shared.userResponse.clocks.append(touchInView.time)
                    displayRenderDelegate?.stopAudio(forceStop: false)
                    responded = true
                    return
                }
            }
        }
        if allowBackground {
            if let backgroundValue = Task.shared.sceneTask.responseBackground {
                Task.shared.userResponse.float = backgroundValue
                if let float = Task.shared.userResponse.float {
                    Task.shared.userResponse.string = String(float)
                }
                Task.shared.userResponse.xTouches.append(touchInView.x)
                Task.shared.userResponse.yTouches.append(touchInView.y)
                Task.shared.userResponse.clocks.append(touchInView.time)
                displayRenderDelegate?.stopAudio(forceStop: false)
                responded = true
            }
        }
    }

    func multipleObjectsTouch(touchInView: TouchInView) {

        let multipleTouches = Task.shared.sceneTask.responseDimensions
        let trial = Task.shared.sectionTask.currentTrial
        let numberOfObjects = DataTask.metalValues.count
        var allowBackground = true

        for object in (0 ..< numberOfObjects).reversed() where
            !Task.shared.userResponse.multipleInts.contains(object) {
            if isTouched(object: object, trial: trial, touchInView: touchInView) {

                allowBackground = false
                if let objectValue = Task.shared.sceneTask.responseObject[object] {
                    
                    Task.shared.sceneTask.metalFloats[trial][object][MetalValues.contrastValue] = 0.5

                    Task.shared.userResponse.float = objectValue
                    Task.shared.userResponse.multipleInts.append(object)
                    Task.shared.userResponse.multipleFloats.append(objectValue)
                    if Task.shared.userResponse.multipleInts.count == 1 {
                        Task.shared.userResponse.string = "\(objectValue)"
                    } else if Task.shared.userResponse.multipleInts.count >= multipleTouches {
                        Task.shared.userResponse.string! += ";\(objectValue)"
                        Task.shared.userResponse.clocks.append(touchInView.time)
                        displayRenderDelegate?.stopAudio(forceStop: false)
                        responded = true
                        return
                    } else {
                        Task.shared.userResponse.string! += ";\(objectValue)"
                    }
                }
            }
        }
        if allowBackground {
            if Task.shared.sceneTask.responseBackground != nil {
                Task.shared.userResponse.float = nil
                Task.shared.userResponse.multipleInts = []
                Task.shared.userResponse.multipleFloats = []
                Task.shared.userResponse.string = "NaN"
                Task.shared.userResponse.clocks.append(touchInView.time)
                displayRenderDelegate?.stopAudio(forceStop: false)
                responded = true
            }
        }

    }

    // Keep this function for backward compatibility
    // It now ensures all coalesced touches are recorded at full fidelity
    func pathTouches(touches: Set<UITouch>, event: UIEvent?, view: UIView) {
        for uitouch in touches {
            guard let coalescedTouches = event?.coalescedTouches(for: uitouch) else { return }
            // Process ALL coalesced touches for high-frequency capture at 240Hz
            for touch in coalescedTouches {
                let trial = Task.shared.sectionTask.currentTrial
                let array = Task.shared.sceneTask.realStartTime
                guard (0 <= trial && trial < array.count) else { return }
                
                let time = touch.timestamp - array[trial]

                Task.shared.sceneTask.badTiming = time < Task.shared.sceneTask.responseStart
                    || time > Task.shared.sceneTask.responseEnd

                guard !Task.shared.sceneTask.badTiming || Task.shared.sceneTask.responseOutWindow else { return }

                let touchInView = TouchInView(touch: touch,
                                              time: touch.timestamp,
                                              view: view,
                                              originX: Task.shared.sceneTask.responseOrigin.x,
                                              originY: Task.shared.sceneTask.responseOrigin.y,
                                              coordinates: Task.shared.sceneTask.responseCoordinates,
                                              unit: Task.shared.sceneTask.responseFirstUnit,
                                              unit1: Task.shared.sceneTask.responseSecondUnit)

                Task.shared.userResponse.xTouches.append(touchInView.x)
                Task.shared.userResponse.yTouches.append(touchInView.y)
                let polar = touchInView.polar
                Task.shared.userResponse.radiusTouches.append(polar.radius)
                Task.shared.userResponse.angleTouches.append(polar.angle)
                Task.shared.userResponse.clocks.append(touch.timestamp)
                Task.shared.userResponse.enhancedTouchData.append(touchInView.enhancedData)
            }
        }
    }

    func moveObjectTouches(touches: Set<UITouch>, event: UIEvent?, view: UIView) {
        for uitouch in touches {
            guard let coalescedTouches = event?.coalescedTouches(for: uitouch) else { return }
            for touch in coalescedTouches {
                let trial = Task.shared.sectionTask.currentTrial
                let array = Task.shared.sceneTask.realStartTime
                guard (0 <= trial && trial < array.count) else { return }
                
                let time = touch.timestamp - array[trial]

                Task.shared.sceneTask.badTiming = time < Task.shared.sceneTask.responseStart
                    || time > Task.shared.sceneTask.responseEnd

                guard !Task.shared.sceneTask.badTiming || Task.shared.sceneTask.responseOutWindow else { return }

                let touchInView = TouchInView(touch: touch,
                                              time: touch.timestamp,
                                              view: view,
                                              originX: Task.shared.sceneTask.responseOrigin.x,
                                              originY: Task.shared.sceneTask.responseOrigin.y,
                                              coordinates: Task.shared.sceneTask.responseCoordinates,
                                              unit: Task.shared.sceneTask.responseFirstUnit,
                                              unit1: Task.shared.sceneTask.responseSecondUnit)


                let numberOfObjects = DataTask.metalValues.count

                if Task.shared.responseMovingObject == nil {
                    for object in (0 ..< numberOfObjects).reversed() {
                        if Task.shared.sceneTask.responseObjectInteractive[object] {
                            if let objectValue = Task.shared.sceneTask.responseObject[object] {
                                if isTouched(object: object, trial: trial, touchInView: touchInView) {

                                    Task.shared.userResponse.xTouches.append(touchInView.x)
                                    Task.shared.userResponse.yTouches.append(touchInView.y)
                                    let polar = touchInView.polar
                                    Task.shared.userResponse.radiusTouches.append(polar.radius)
                                    Task.shared.userResponse.angleTouches.append(polar.angle)
                                    Task.shared.userResponse.clocks.append(touch.timestamp)

                                    Task.shared.userResponse.enhancedTouchData.append(touchInView.enhancedData)
                                    
                                    Task.shared.sceneTask.xCenter0[trial][object] = touchInView.realX
                                    Task.shared.sceneTask.yCenter0[trial][object] = touchInView.realY

                                    Task.shared.responseMovingObject = object
                                    userResponseTemp = objectValue
                                    if Task.shared.sceneTask.endPath == .touch {
                                        touchObjectTouches(touchInView: touchInView)
                                    }
                                    return
                                }
                            }
                        }
                    }
                } else if let object = Task.shared.responseMovingObject {

                    Task.shared.userResponse.xTouches.append(touchInView.x)
                    Task.shared.userResponse.yTouches.append(touchInView.y)
                    let polar = touchInView.polar
                    Task.shared.userResponse.radiusTouches.append(polar.radius)
                    Task.shared.userResponse.angleTouches.append(polar.angle)
                    Task.shared.userResponse.clocks.append(touch.timestamp)

                    Task.shared.sceneTask.xCenter0[trial][object] = touchInView.realX
                    Task.shared.sceneTask.yCenter0[trial][object] = touchInView.realY

                    if Task.shared.sceneTask.endPath == .touch {
                        touchObjectTouches(touchInView: touchInView)
                    }
                    return
                }
            }
        }
    }

    func touchObjectTouches(touchInView: TouchInView) {
        let trial = Task.shared.sectionTask.currentTrial
        let numberOfObjects = DataTask.metalValues.count

        var objectsTouchedTemp = 0
        var stopObject: Int? = nil
        for object in (0 ..< numberOfObjects).reversed() where Task.shared.responseMovingObject != object {
            if isTouched(object: object, trial: trial, touchInView: touchInView) {
                objectsTouchedTemp += 1
                stopObject = object
            }
        }
        if objectsTouched == nil {
            objectsTouched = objectsTouchedTemp
        }
        if objectsTouched != objectsTouchedTemp {
            Task.shared.userResponse.float = userResponseTemp
            var float2: Float? = nil
            if let stopObject = stopObject {
                float2 = Task.shared.sceneTask.responseObject[stopObject]
            }

            if let float = Task.shared.userResponse.float {
                if let float2 = float2 {
                    Task.shared.userResponse.multipleFloats = [float, float2]
                    Task.shared.userResponse.string = "\(float);\(float2)"
                } else {
                    Task.shared.userResponse.multipleFloats = [float]
                    Task.shared.userResponse.string = "\(float);NaN"
                }
            } else {
                Task.shared.userResponse.multipleFloats = []
                Task.shared.userResponse.string = "NaN"
            }
            displayRenderDelegate?.stopAudio(forceStop: false)
            responded = true
        }
    }
}

