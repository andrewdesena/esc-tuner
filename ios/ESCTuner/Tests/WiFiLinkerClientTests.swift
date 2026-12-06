import XCTest
@testable import ESCTuner

final class WiFiLinkerClientTests: XCTestCase {
    var mockClient: MockWiFiLinkerClient!
    
    override func setUp() async throws {
        mockClient = MockWiFiLinkerClient()
    }
    
    override func tearDown() async throws {
        mockClient = nil
    }
    
    func testConnection() async throws {
        // Test connection flow
        await mockClient.connect()
        
        // Give it time to transition
        try await Task.sleep(nanoseconds: 100_000_000)
        
        // Verify we're connected
        var connected = false
        let expectation = XCTestExpectation(description: "Connection state")
        
        mockClient.connectionState
            .sink { state in
                if case .connected = state {
                    connected = true
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)
        
        await wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(connected)
        
        // Test disconnection
        await mockClient.disconnect()
        
        var disconnected = false
        let disconnectExpectation = XCTestExpectation(description: "Disconnection")
        
        mockClient.connectionState
            .sink { state in
                if case .disconnected = state {
                    disconnected = true
                    disconnectExpectation.fulfill()
                }
            }
            .store(in: &cancellables)
        
        await wait(for: [disconnectExpectation], timeout: 1.0)
        XCTAssertTrue(disconnected)
    }
    
    func testGetAllParameters() async throws {
        await mockClient.connect()
        
        let parameters = try await mockClient.getAllParameters()
        
        XCTAssertFalse(parameters.isEmpty)
        XCTAssertTrue(parameters.contains(where: { $0.name == "arm" }))
        XCTAssertTrue(parameters.contains(where: { $0.name == "throt_set" }))
    }
    
    func testGetParameter() async throws {
        await mockClient.connect()
        
        let param = try await mockClient.getParameter(named: "arm")
        
        XCTAssertEqual(param.name, "arm")
        XCTAssertEqual(param.value, "0")
    }
    
    func testSetParameter() async throws {
        await mockClient.connect()
        
        try await mockClient.setParameter(named: "arm", value: "1")
        
        let param = try await mockClient.getParameter(named: "arm")
        XCTAssertEqual(param.value, "1")
    }
    
    func testSaveConfiguration() async throws {
        await mockClient.connect()
        
        // Should not throw
        try await mockClient.saveConfiguration()
    }
    
    func testResetConfiguration() async throws {
        await mockClient.connect()
        
        // Set a parameter
        try await mockClient.setParameter(named: "arm", value: "1")
        
        // Reset
        try await mockClient.resetConfiguration()
        
        // Verify it's back to default
        let param = try await mockClient.getParameter(named: "arm")
        XCTAssertEqual(param.value, "0")
    }
    
    func testGetFirmwareInfo() async throws {
        await mockClient.connect()
        
        let info = try await mockClient.getFirmwareInfo()
        
        XCTAssertEqual(info.version, "ESCape32 v16.1 (Mock)")
        XCTAssertEqual(info.target, "STM32F072")
        XCTAssertEqual(info.bootloader, "v1.10")
    }
    
    func testParameterNotFound() async throws {
        await mockClient.connect()
        
        do {
            _ = try await mockClient.getParameter(named: "nonexistent")
            XCTFail("Should have thrown an error")
        } catch {
            // Expected
        }
    }
    
    private var cancellables = Set<AnyCancellable>()
}