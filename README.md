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

- iOS 11.0+ / iPadOS 11.0+
- Xcode 11.0+

## Installation

The project doesn't have external dependencies. To get started:

1. Clone the repository
2. Open `StimuliApp.xcodeproj` or `StimuliAppUoB.xcodeproj`
3. Run the app (`cmd + R`)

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
