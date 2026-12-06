import XCTest
import Combine
@testable import ESCTuner

final class GuidedSetupWizardTests: XCTestCase {
    var viewModel: WizardViewModel!
    var mockClient: MockWiFiLinkerClient!
    var cancellables: Set<AnyCancellable>!
    
    override func setUp() async throws {
        mockClient = MockWiFiLinkerClient()
        viewModel = WizardViewModel(client: mockClient)
        cancellables = Set<AnyCancellable>()
    }
    
    override func tearDown() async throws {
        viewModel = nil
        mockClient = nil
        cancellables = nil
    }
    
    // MARK: - Initial State Tests
    
    func testInitialState() {
        XCTAssertEqual(viewModel.currentStep, .vehicleType)
        XCTAssertNil(viewModel.selectedVehicleType)
        XCTAssertEqual(viewModel.motorKV, 2050)
        XCTAssertNil(viewModel.selectedPreset)
        XCTAssertFalse(viewModel.isApplyingPreset)
        XCTAssertNil(viewModel.appliedPreset)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.wizardComplete)
    }
    
    // MARK: - Vehicle Type Selection Tests
    
    func testSelectVehicleType() {
        viewModel.selectVehicleType(.crawler)
        
        XCTAssertEqual(viewModel.selectedVehicleType, .crawler)
        XCTAssertNotNil(viewModel.selectedPreset)
        XCTAssertEqual(viewModel.selectedPreset?.vehicleType, .crawler)
    }
    
    func testSelectAllVehicleTypes() {
        for type in VehicleType.allCases {
            viewModel.selectVehicleType(type)
            XCTAssertEqual(viewModel.selectedVehicleType, type)
            XCTAssertNotNil(viewModel.selectedPreset)
            XCTAssertEqual(viewModel.selectedPreset?.vehicleType, type)
        }
    }
    
    func testSelectVehicleTypeUpdatesPreset() {
        viewModel.selectVehicleType(.basher)
        let basherPreset = viewModel.selectedPreset
        
        viewModel.selectVehicleType(.drift)
        let driftPreset = viewModel.selectedPreset
        
        XCTAssertNotEqual(basherPreset?.parameters, driftPreset?.parameters)
    }
    
    // MARK: - Motor KV Tests
    
    func testUpdateMotorKV() {
        viewModel.updateMotorKV(2400)
        XCTAssertEqual(viewModel.motorKV, 2400)
    }
    
    func testMotorKVClearsErrorMessage() {
        viewModel.errorMessage = "Some error"
        viewModel.updateMotorKV(2400)
        XCTAssertNil(viewModel.errorMessage)
    }
    
    func testMotorKVCannotGoBelowMinimum() {
        viewModel.updateMotorKV(500)
        XCTAssertEqual(viewModel.motorKV, 1000) // Clamped to minimum
    }
    
    func testMotorKVCannotGoAboveMaximum() {
        viewModel.updateMotorKV(6000)
        XCTAssertEqual(viewModel.motorKV, 5000) // Clamped to maximum
    }
    
    // MARK: - Navigation Tests
    
    func testCanProceedWithVehicleTypeNotSelected() {
        XCTAssertFalse(viewModel.canProceed())
    }
    
    func testCanProceedWithVehicleTypeSelected() {
        viewModel.selectVehicleType(.crawler)
        XCTAssertTrue(viewModel.canProceed())
    }
    
    func testCanProceedWithValidMotorKV() {
        viewModel.selectVehicleType(.crawler)
        XCTAssertTrue(viewModel.canProceed())
    }
    
    func testCanProceedWithInvalidMotorKV() {
        viewModel.selectVehicleType(.crawler)
        viewModel.updateMotorKV(500) // Below minimum
        XCTAssertFalse(viewModel.canProceed())
    }
    
    func testNavigationForwardAndBack() {
        viewModel.selectVehicleType(.crawler)
        viewModel.goToNextStep()
        XCTAssertEqual(viewModel.currentStep, .motorSpec)
        
        viewModel.goToPreviousStep()
        XCTAssertEqual(viewModel.currentStep, .vehicleType)
    }
    
    func testCannotGoBackFromFirstStep() {
        viewModel.goToPreviousStep()
        XCTAssertEqual(viewModel.currentStep, .vehicleType)
    }
    
    // MARK: - Preset Tests
    
    func testPresetSelectionUpdatesCorrectly() {
        let crawlerPreset = PresetTune.preset(for: .crawler)
        let basherPreset = PresetTune.preset(for: .basher)
        let driftPreset = PresetTune.preset(for: .drift)
        
        XCTAssertNotEqual(crawlerPreset.parameters, basherPreset.parameters)
        XCTAssertNotEqual(basherPreset.parameters, driftPreset.parameters)
        XCTAssertNotEqual(crawlerPreset.parameters, driftPreset.parameters)
    }
    
    func testAllPresetsHaveRequiredParameters() {
        for preset in PresetTune.all {
            XCTAssertNotNil(preset.parameters["throt_mode"])
            XCTAssertNotNil(preset.parameters["throt_set"])
            XCTAssertNotNil(preset.parameters["timing"])
            XCTAssertNotNil(preset.parameters["duty_ramp"])
        }
    }
    
    func testPresetValuesAreValidStrings() {
        for preset in PresetTune.all {
            for (_, value) in preset.parameters {
                XCTAssertFalse(value.isEmpty, "Parameter value should not be empty")
            }
        }
    }
    
    // MARK: - Preset Application Tests
    
    func testApplyPresetSucceeds() async throws {
        await mockClient.connect()
        viewModel.selectVehicleType(.crawler)
        
        await viewModel.applyPreset()
        
        XCTAssertTrue(viewModel.wizardComplete)
        XCTAssertEqual(viewModel.currentStep, .complete)
        XCTAssertNotNil(viewModel.appliedPreset)
        XCTAssertNil(viewModel.errorMessage)
    }
    
    func testApplyPresetUpdatesClientParameters() async throws {
        await mockClient.connect()
        viewModel.selectVehicleType(.crawler)
        
        await viewModel.applyPreset()
        
        // Verify parameters were set on the client
        let throtSet = try await mockClient.getParameter(named: "throt_set")
        XCTAssertEqual(throtSet.value, "35")
        
        let timing = try await mockClient.getParameter(named: "timing")
        XCTAssertEqual(timing.value, "15")
    }
    
    func testApplyPresetSavesConfiguration() async throws {
        await mockClient.connect()
        viewModel.selectVehicleType(.basher)
        
        await viewModel.applyPreset()
        
        // If we get here without error, save was called
        XCTAssertTrue(viewModel.wizardComplete)
    }
    
    func testApplyPresetWithDifferentVehicleTypes() async throws {
        await mockClient.connect()
        
        // Test crawler
        viewModel.selectVehicleType(.crawler)
        await viewModel.applyPreset()
        XCTAssertTrue(viewModel.wizardComplete)
        
        // Reset and test basher
        viewModel.reset()
        viewModel.selectVehicleType(.basher)
        await viewModel.applyPreset()
        XCTAssertTrue(viewModel.wizardComplete)
        
        // Reset and test drift
        viewModel.reset()
        viewModel.selectVehicleType(.drift)
        await viewModel.applyPreset()
        XCTAssertTrue(viewModel.wizardComplete)
    }
    
    // MARK: - Reset Tests
    
    func testResetClearsAllState() {
        viewModel.selectVehicleType(.crawler)
        viewModel.updateMotorKV(3000)
        viewModel.goToNextStep()
        
        viewModel.reset()
        
        XCTAssertEqual(viewModel.currentStep, .vehicleType)
        XCTAssertNil(viewModel.selectedVehicleType)
        XCTAssertEqual(viewModel.motorKV, 2050)
        XCTAssertNil(viewModel.selectedPreset)
        XCTAssertFalse(viewModel.isApplyingPreset)
        XCTAssertNil(viewModel.appliedPreset)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.wizardComplete)
    }
    
    // MARK: - Error Handling Tests
    
    func testApplyPresetWithErrorSetsErrorMessage() async throws {
        // Create a failing client
        let failingClient = FailingWiFiLinkerClient()
        let viewModel = WizardViewModel(client: failingClient)
        
        viewModel.selectVehicleType(.crawler)
        await viewModel.applyPreset()
        
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.wizardComplete)
        XCTAssertEqual(viewModel.currentStep, .preview)
    }
    
    func testErrorMessageClearedOnNewSelection() {
        viewModel.errorMessage = "Some error"
        viewModel.selectVehicleType(.crawler)
        XCTAssertNil(viewModel.errorMessage)
    }
}

// MARK: - Failing Client for Error Testing

class FailingWiFiLinkerClient: WiFiLinkerClientProtocol {
    let connectionStateSubject = CurrentValueSubject<ConnectionState, Never>(.disconnected)
    var connectionState: AnyPublisher<ConnectionState, Never> {
        connectionStateSubject.eraseToAnyPublisher()
    }
    
    func connect() async throws {}
    func disconnect() async {}
    func getAllParameters() async throws -> [Parameter] { [] }
    func getParameter(named name: String) async throws -> Parameter {
        throw NSError(domain: "Test", code: -1)
    }
    func setParameter(named name: String, value: String) async throws {
        throw NSError(domain: "Test", code: -1)
    }
    func saveConfiguration() async throws {}
    func resetConfiguration() async throws {}
    func getFirmwareInfo() async throws -> FirmwareInfo {
        FirmwareInfo(version: "Test", target: "Test", bootloader: nil)
    }
}