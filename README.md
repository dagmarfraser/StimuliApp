# StimuliApp

StimuliApp is a comprehensive application designed to create psychophysical tests with precise timing on iOS and iPadOS devices. It enables researchers, educators, and clinicians to design and run tests to assess perceptual capabilities directly on mobile devices without requiring programming skills.

## Features

- **Precise Timing**: Utilizing the Metal framework for direct GPU access ensures frames are not dropped
- **Flexible Frame Rates**: Option to run tests at 60 or 120 Hz depending on device capabilities
- **Synchronized Stimulation**: Perfect synchronization of visual and auditory stimuli
- **Real-time Preview**: Interactive creation and testing of stimuli
- **Flexible Units**: Use different spatial and time units based on your requirements
- **Gamma Correction**: Built-in gamma correction features
- **Data Export**: Multiple options for exporting results (email, file system, USB)
- **Shareable Tests**: Easily export and share tests between devices

## StimuliAppUoB 2.0.0 (University of Birmingham fork)

This is Dagmar Scott Fraser's fork of [marinraf/StimuliApp](https://github.com/marinraf/StimuliApp). It adds enhanced Apple Pencil and touch recording, and real-time trails for path responses. Version 2.0.0 is built on upstream StimuliApp v2.2 (commit `6411ec2`, December 2025). The app's bundle id is `com.daggr.StimuliOS`.

The build used for the Test-Retest paper is pinned as tag [`testretest-v1.0`](https://github.com/dagmarfraser/StimuliApp/releases/tag/testretest-v1.0) (app 1.9, build 1). Do not use 2.0.0 to add data to that study.

### ⚠️ Time recording differs from testretest-v1.0

| | testretest-v1.0 (1.9) | 2.0.0 |
|---|---|---|
| Scene start | CPU draw time of the scene's first frame | Time the first frame was actually **presented** on screen. This is about 1–2 frames later and more accurate. |
| Core CSVs (main, trajectories) | Seconds from scene start | `offset + (1 + slope) × clock`. Without Neon sync this is **Unix-epoch seconds**, not scene-relative. Subtract the exported scene start to get scene-relative times. |
| Trajectories file name | `<section>-trajectories.csv` | `<section>_trajectories.csv` (renamed upstream) |
| Enhanced CSV `time_seconds` | Seconds from scene start, 3 decimals (1 ms) | Seconds from the presented scene start, 6 decimals |
| Enhanced CSV raw time | none | `touch_timestamp`: raw `UITouch.timestamp` (seconds since boot, 6 decimals) |
| Enhanced CSV `trial` | Scene index (mislabelled) | The real trial. The scene index is in `scene_index`. |
| Pen-down | First sample of every stroke duplicated (Δt = 0) | Recorded once |
| Standard trajectories | Downsampled when 12 or more coalesced touches arrived at once | Every coalesced sample kept |
| Path trials | `respondedInTime` was false on every path trial | The first lift marks the trial as answered, and several strokes are still allowed |

Analyses of the power law use only time differences, so the onset shift does not affect β. Any MATLAB script that reads absolute times from the core CSVs, or the old enhanced columns, must be updated before it reads 2.0.0 data.

**Enhanced CSV columns (2.0.0):** `scene_index, scene_name, trial, touch_index, time_seconds, touch_timestamp, x, y, force, altitude_angle, azimuth_angle, azimuth_x, azimuth_y, touch_type`. `x` and `y` are UIKit points, with the origin at the top left and y pointing down. The trajectories CSV uses response units from the centre, with y pointing up.

### Taken from upstream v2.2

- Presented-time scene onset
- Raw touch timestamps
- Fix to the hit test for rotated objects
- `stopAudio(forceStop:)` fix
- SceneDelegate and macOS fixes
- User-device (viewing) distance in every scene
- Circular grating stimulus
- Calibration screen

**Eye tracking (SeeSo/ARKit) and Neon sync:** the code is included, but everything is off by default. The SeeSo SDK is not part of this project, so SeeSo is not compiled. ARKit eye tracking and Neon sync run only if a test turns them on.

### Desiderata (planned, not yet built)

- **iOS MIDI timing sync, out and in**: send MIDI events at scene and stimulus onsets, and timestamp incoming MIDI events on the same clock as touches, so the app can sync with external recording systems.
- **Huh & Sejnowski shapes**: a new "curve" stimulus drawing the pure-frequency curves of Huh & Sejnowski (2015, *PNAS* 112, E3950), where log curvature is a sinusoid in the tangent angle (parameters ν, ε, orientation). The target path is exported for the MATLAB shapes pipeline.
- **Metronome dot**: a dot that moves along the curve with v = g·κ^(−β), where β can be 0, 1/3, a user value or the H&S prediction β(ν). The period is snapped to whole frames, and a `<section>-metronome.csv` logs which frames were actually presented.
- **Trace display modes**: a per-scene `traceMode` (`full`, `fading` by time, `dotOnly`, `hidden`) with width, colour and marker settings. Recording is identical in every mode, and the trial's mode is written to the results. These modes replace the current trail renderer.
- **Optional eye tracking**: make the upstream ARKit or SeeSo eye tracking an opt-in feature, documented for UoB studies.

## Recent Enhancements (2025)

- **File Export System**: Direct export of results to the file system
- **Enhanced Touch Data Recovery**: Improved sampling and recovery of touch trajectories
- **Multi-select Delete for Results**: Ability to select and delete multiple results at once
- **USB Export for Results**: Export results directly to connected computers via USB
- **Path-based Trails**: Advanced path tracking and analysis for trajectory-based experiments

- **Result File Management**: Improved organization and access to result files

## Project Structure

### Core Components

- **Audio/**: Audio processing system
  - `AudioSystem.swift`: Core audio functionality
  - `MyAudioUnit.h/m`: Audio unit implementation
  
- **Data/**: Core data models and structures
  - **DataModelAndFlow/**: Core app data flow
    - `Flow.swift`: Central coordinator for app state
    - `DataModel.swift`: Core data model
  - **FrameControl/**: Frame timing control
  - **Object/**: Object model definitions
  - **Property/**: Property handling and units
  - **Result/**: Result handling and storage
    - `Result.swift`: Result data model
    - `ResultData.swift`: Result data utilities
  - **Scene/**: Scene model and configuration
  - **Screens/**: Screen definitions and controllers
    - `InfoExport.swift`: Handles export of results
  - **Section/**: Test section definitions
  - **Settings/**: App and device settings
  - **Stimulus/**: Stimulus type definitions
  - **Task/**: Task calculation and processing
  - **Test/**: Test definition and properties
  - **Variables/**: Variable handling

### User Interface

- **Menus/**: Menu system implementations
  - **ListOfValues/**: Value list editors
  - **Results/**: Results menu and management
    - `ResultsMenu.swift`: Results list and export
  - **Run/**: Test running controls
  - **Sections/**: Section editing menus
  - **Settings/**: Settings menus
  - **Stimuli/**: Stimulus creation menus
  - **Tests/**: Test management menus

- **ViewControllers/**: UI view controllers
  - `InfoExportViewController.swift`: Handles result exports
  - `DisplayViewController.swift`: Core display rendering
  - Various UI controllers and helpers

- **Views/**: XIB files for interface layouts

### Rendering

- **RenderMetal/**: GPU-based rendering
  - `Renderer.swift`: Core render engine
  - `DisplayRender.swift`: Display rendering
  - `DisplayTouches.swift`: Touch visualization
  - `.metal` files: Metal shaders for GPU rendering
  
- **Elements/**: Basic rendering elements
  - `Stimuli.metal`: Shader code for stimuli
  - `StimuliType.swift`: Stimulus type definitions
  - `TimeFunctions.swift`: Time-based function utilities

### Support

- **Demo Tests/**: Sample test definitions
- **Resources/**: App resources and assets
- **Supporting Files/**: Application support files
- **Helpers/**: Utility functions and helpers

## Requirements

- iOS 16.6+ / iPadOS 16.6+
- Xcode 27 or later, with the Metal Toolchain component installed (`xcodebuild -downloadComponent MetalToolchain`)
- A real iPhone or iPad. From 2.0.0 the app does not build for the Simulator, because the presented-time APIs it uses do not exist there.

## Installation

The project doesn't have external dependencies. To get started:

1. Clone the repository
2. Open `StimuliAppUoB.xcodeproj`
3. Choose a connected iPad as the run destination, and run the app (`cmd + R`)

## Using Results Export

We've added several ways to export and access your experiment results:

1. **Email Export**: Use the built-in email functionality in the Results menu
2. **File Export**: Use the new "Export All Results to Files" option in the Results menu
3. **USB Access**: Connect your iPad to your Mac and access exported files via Finder
   - Connect your iPad to your Mac
   - Open Finder and select your iPad from the sidebar
   - Go to the Files tab and select StimuliApp
   - Navigate to the ExportedResults folder

## Contribute

Contributions to StimuliApp are welcome. Check the [LICENSE](https://github.com/marinraf/StimuliApp/blob/master/LICENSE) file for more information.

## Documentation and Tutorials

Visit our [website](https://www.stimuliapp.com) for comprehensive documentation and tutorials, or consult the [documentation PDF](https://www.stimuliapp.com/ipa/StimuliApp_documentation.pdf).

## Citation

When using StimuliApp in your research, please cite:

Marin-Campos, R., Dalmau, J., Compte, A., & Linares, D. StimuliApp: Psychophysical tests on mobile devices. Behav Res (2020). https://doi.org/10.3758/s13428-020-01491-4

## Authors

- **Rafael Marín** – marinraf@gmail.com (Original developer)
- **Dagmar Scott Fraser** – d.s.fraser@bham.ac.uk (2025 Enhancements)
- **Claude AI** – Contributed to 2025 code changes

## License

Licensed under the MIT license. See [LICENSE](https://github.com/marinraf/StimuliApp/blob/master/LICENSE) for more information.
