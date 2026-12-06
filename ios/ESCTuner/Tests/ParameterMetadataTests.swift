import XCTest
@testable import ESCTuner

class ParameterMetadataTests: XCTestCase {
    
    func testParameterDescriptions() {
        // Test that all known parameters have descriptions
        let knownParameters = [
            "arm", "throt_set", "damp", "revdir", "brushed",
            "throt_mode", "throt_rev", "throt_ztc", "throt_cal",
            "input_mode", "telem_mode", "prot_sens", "bec",
            "timing", "sine_range", "sine_power", "freq_min",
            "duty_spup", "duty_ramp", "music", "volume"
        ]
        
        for param in knownParameters {
            let description = ParameterMetadata.getDescription(for: param)
            XCTAssertNotNil(description, "Parameter '\(param)' should have a description")
            XCTAssertFalse(description!.isEmpty, "Description for '\(param)' should not be empty")
        }
    }
    
    func testUnknownParameterHasNoDescription() {
        let description = ParameterMetadata.getDescription(for: "unknown_param")
        XCTAssertNil(description, "Unknown parameter should not have a description")
    }
    
    func testParameterBounds() {
        // Test numeric parameters have bounds
        let numericParams = [
            "throt_set", "timing", "sine_range", "sine_power",
            "freq_min", "duty_spup", "duty_ramp", "volume"
        ]
        
        for param in numericParams {
            let bounds = ParameterMetadata.getBounds(for: param)
            XCTAssertNotNil(bounds, "Parameter '\(param)' should have bounds")
            
            // Verify bounds are valid numbers
            XCTAssertNotNil(Int(bounds!.min), "Min bound for '\(param)' should be a valid number")
            XCTAssertNotNil(Int(bounds!.max), "Max bound for '\(param)' should be a valid number")
            
            // Verify min <= max
            let min = Int(bounds!.min)!
            let max = Int(bounds!.max)!
            XCTAssertLessThanOrEqual(min, max, "Min should be <= max for '\(param)'")
        }
    }
    
    func testBooleanParametersHaveNoBounds() {
        let booleanParams = ["arm", "damp", "revdir", "brushed", "throt_ztc", "throt_cal"]
        
        for param in booleanParams {
            let bounds = ParameterMetadata.getBounds(for: param)
            XCTAssertNil(bounds, "Boolean parameter '\(param)' should not have bounds")
        }
    }
    
    func testEnumParametersHaveEnumValues() {
        let enumParams = [
            "arm", "damp", "revdir", "brushed", "throt_ztc", "throt_cal",
            "throt_mode", "throt_rev", "input_mode", "telem_mode", "bec", "duty_lock"
        ]
        
        for param in enumParams {
            let enumValues = ParameterMetadata.getEnumValues(for: param)
            XCTAssertFalse(enumValues.isEmpty, "Enum parameter '\(param)' should have enum values")
        }
    }
    
    func testThrottleModeEnumValues() {
        let enumValues = ParameterMetadata.getEnumValues(for: "throt_mode")
        XCTAssertEqual(enumValues, ["0", "1", "2", "3", "4", "5", "6", "7"])
    }
    
    func testBecEnumValues() {
        let enumValues = ParameterMetadata.getEnumValues(for: "bec")
        XCTAssertEqual(enumValues, ["0", "1", "2", "3", "4"])
    }
    
    func testNumericParametersHaveNoEnumValues() {
        let numericParams = ["throt_set", "timing", "sine_range", "freq_min"]
        
        for param in numericParams {
            let enumValues = ParameterMetadata.getEnumValues(for: param)
            XCTAssertTrue(enumValues.isEmpty, "Numeric parameter '\(param)' should not have enum values")
        }
    }
    
    func testUnknownParameterHasNoEnumValues() {
        let enumValues = ParameterMetadata.getEnumValues(for: "unknown_param")
        XCTAssertTrue(enumValues.isEmpty, "Unknown parameter should not have enum values")
    }
}

class ParameterModelTests: XCTestCase {
    
    func testParameterCreation() {
        let param = Parameter(
            id: "test",
            name: "test_param",
            value: "42",
            description: "Test parameter",
            category: .basic,
            bounds: ParameterBounds(min: "0", max: "100"),
            enumValues: []
        )
        
        XCTAssertEqual(param.id, "test")
        XCTAssertEqual(param.name, "test_param")
        XCTAssertEqual(param.value, "42")
        XCTAssertEqual(param.description, "Test parameter")
        XCTAssertEqual(param.category, .basic)
        XCTAssertEqual(param.bounds?.min, "0")
        XCTAssertEqual(param.bounds?.max, "100")
        XCTAssertTrue(param.enumValues.isEmpty)
    }
    
    func testParameterWithEnumValues() {
        let param = Parameter(
            id: "throt_mode",
            name: "throt_mode",
            value: "2",
            description: "Throttle mode",
            category: .throttle,
            bounds: nil,
            enumValues: ["0", "1", "2", "3", "4", "5", "6", "7"]
        )
        
        XCTAssertEqual(param.enumValues.count, 8)
        XCTAssertTrue(param.enumValues.contains("2"))
    }
    
    func testParameterEquality() {
        let param1 = Parameter(
            id: "test",
            name: "test",
            value: "1",
            description: nil,
            category: .basic,
            bounds: nil,
            enumValues: []
        )
        
        let param2 = Parameter(
            id: "test",
            name: "test",
            value: "1",
            description: nil,
            category: .basic,
            bounds: nil,
            enumValues: []
        )
        
        XCTAssertEqual(param1, param2)
    }
}

class ParameterListViewModelTests: XCTestCase {
    
    func testParameterListFiltering() {
        // This would test the filtering logic if we had a view model
        // For now, this is a placeholder to show the test structure
    }
}