import Foundation
import Combine

// MARK: - Throttle Curve Domain Models

/// A single control point on the throttle curve
struct ThrottleCurvePoint: Codable, Equatable, Identifiable {
    let id: UUID
    var inputPercent: Double // 0-100% throttle input (X axis)
    var outputPercent: Double // 0-100% throttle output (Y axis)
    
    init(
        id: UUID = UUID(),
        inputPercent: Double,
        outputPercent: Double
    ) {
        self.id = id
        self.inputPercent = max(0, min(100, inputPercent))
        self.outputPercent = max(0, min(100, outputPercent))
    }
}

/// A throttle curve representing input-to-output mapping
struct ThrottleCurve: Codable, Equatable {
    var points: [ThrottleCurvePoint]
    var name: String
    
    init(
        points: [ThrottleCurvePoint] = ThrottleCurve.defaultPoints(),
        name: String = "Linear"
    ) {
        // Ensure points are sorted by inputPercent
        self.points = points.sorted { $0.inputPercent < $1.inputPercent }
        self.name = name
    }
    
    /// Default linear curve: (0,0), (100,100)
    static func defaultPoints() -> [ThrottleCurvePoint] {
        return [
            ThrottleCurvePoint(inputPercent: 0, outputPercent: 0),
            ThrottleCurvePoint(inputPercent: 100, outputPercent: 100)
        ]
    }
    
    /// Preset: aggressive curve for racing
    static func aggressiveCurve() -> ThrottleCurve {
        return ThrottleCurve(
            points: [
                ThrottleCurvePoint(inputPercent: 0, outputPercent: 0),
                ThrottleCurvePoint(inputPercent: 30, outputPercent: 60),
                ThrottleCurvePoint(inputPercent: 70, outputPercent: 90),
                ThrottleCurvePoint(inputPercent: 100, outputPercent: 100)
            ],
            name: "Aggressive"
        )
    }
    
    /// Preset: progressive curve for crawling
    static func progressiveCurve() -> ThrottleCurve {
        return ThrottleCurve(
            points: [
                ThrottleCurvePoint(inputPercent: 0, outputPercent: 0),
                ThrottleCurvePoint(inputPercent: 50, outputPercent: 25),
                ThrottleCurvePoint(inputPercent: 80, outputPercent: 60),
                ThrottleCurvePoint(inputPercent: 100, outputPercent: 100)
            ],
            name: "Progressive"
        )
    }
    
    /// Preset: digital curve for straight response
    static func digitalCurve() -> ThrottleCurve {
        return ThrottleCurve(
            points: [
                ThrottleCurvePoint(inputPercent: 0, outputPercent: 0),
                ThrottleCurvePoint(inputPercent: 50, outputPercent: 100),
                ThrottleCurvePoint(inputPercent: 100, outputPercent: 100)
            ],
            name: "Digital"
        )
    }
    
    /// Calculate output percentage for a given input percentage
    /// Uses linear interpolation between control points
    func outputFor(input inputPercent: Double) -> Double {
        let clampedInput = max(0, min(100, inputPercent))
        
        // Handle edge cases
        guard !points.isEmpty else { return 0 }
        
        // If input is before first point, return first point's output
        guard let first = points.first else { return 0 }
        if clampedInput <= first.inputPercent {
            return first.outputPercent
        }
        
        // If input is after last point, return last point's output
        guard let last = points.last else { return 0 }
        if clampedInput >= last.inputPercent {
            return last.outputPercent
        }
        
        // Find the two points that bracket the input
        for i in 0..<(points.count - 1) {
            let p1 = points[i]
            let p2 = points[i + 1]
            
            if clampedInput >= p1.inputPercent && clampedInput <= p2.inputPercent {
                // Linear interpolation
                let inputRange = p2.inputPercent - p1.inputPercent
                let outputRange = p2.outputPercent - p1.outputPercent
                
                if inputRange == 0 {
                    // Vertical line segment, return p2's output
                    return p2.outputPercent
                }
                
                let progress = (clampedInput - p1.inputPercent) / inputRange
                return p1.outputPercent + (progress * outputRange)
            }
        }
        
        return 0
    }
    
    /// Sample the curve at regular intervals for rendering
    func samplePoints(count: Int = 50) -> [(input: Double, output: Double)] {
        guard count > 1 else { return [(0, 0)] }
        
        let step = 100.0 / Double(count - 1)
        return (0..<count).map { i in
            let input = Double(i) * step
            return (input: input, output: outputFor(input: input))
        }
    }
    
    /// Add a new control point
    mutating func addPoint(inputPercent: Double, outputPercent: Double) {
        let newPoint = ThrottleCurvePoint(inputPercent: inputPercent, outputPercent: outputPercent)
        points.append(newPoint)
        points.sort { $0.inputPercent < $1.inputPercent }
    }
    
    /// Remove a control point by ID
    mutating func removePoint(id: UUID) {
        points.removeAll { $0.id == id }
        // Ensure minimum 2 points
        if points.count < 2 {
            points = ThrottleCurve.defaultPoints()
        }
    }
    
    /// Move an existing point to new position
    mutating func movePoint(id: UUID, inputPercent: Double, outputPercent: Double) {
        guard let index = points.firstIndex(where: { $0.id == id }) else { return }
        
        points[index].inputPercent = max(0, min(100, inputPercent))
        points[index].outputPercent = max(0, min(100, outputPercent))
        
        // Re-sort after move
        points.sort { $0.inputPercent < $1.inputPercent }
    }
    
    /// Export curve to JSON representation
    func toJSON() -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        if let data = try? encoder.encode(self),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return json
        }
        
        // Fallback to manual encoding
        return [
            "name": name,
            "points": points.map { point in
                [
                    "input": point.inputPercent,
                    "output": point.outputPercent
                ]
            }
        ]
    }
    
    /// Import curve from JSON representation
    static func fromJSON(_ json: [String: Any]) -> ThrottleCurve? {
        guard let name = json["name"] as? String,
              let pointsArray = json["points"] as? [[String: Any]] else {
            return nil
        }
        
        let points: [ThrottleCurvePoint] = pointsArray.compactMap { pointDict in
            guard let input = pointDict["input"] as? Double,
                  let output = pointDict["output"] as? Double else {
                return nil
            }
            return ThrottleCurvePoint(inputPercent: input, outputPercent: output)
        }
        
        guard points.count >= 2 else { return nil }
        
        return ThrottleCurve(points: points, name: name)
    }
}

// MARK: - Throttle Curve View Model

/// View model for managing throttle curve editing
class ThrottleCurveViewModel: ObservableObject {
    @Published var curve: ThrottleCurve
    @Published var selectedPointId: UUID? = nil
    @Published var dragState: DragState = .idle
    
    enum DragState: Equatable {
        case idle
        case dragging(UUID)
    }
    
    private let client: WiFiLinkerClientProtocol
    
    init(curve: ThrottleCurve = ThrottleCurve(), client: WiFiLinkerClientProtocol? = nil) {
        self.curve = curve
        self.client = client
    }
    
    /// Start dragging a point
    func startDragging(pointId: UUID) {
        selectedPointId = pointId
        dragState = .dragging(pointId)
    }
    
    /// Update point position while dragging
    func updateDrag(inputPercent: Double, outputPercent: Double) {
        guard case .dragging(let pointId) = dragState else { return }
        
        curve.movePoint(id: pointId, inputPercent: inputPercent, outputPercent: outputPercent)
    }
    
    /// End dragging
    func endDragging() {
        dragState = .idle
        selectedPointId = nil
    }
    
    /// Add a new point at the specified position
    func addPoint(inputPercent: Double, outputPercent: Double) {
        curve.addPoint(inputPercent: inputPercent, outputPercent: outputPercent)
    }
    
    /// Remove a point
    func removePoint(id: UUID) {
        curve.removePoint(id: id)
    }
    
    /// Get the curve name
    func curveName() -> String {
        return curve.name
    }
    
    /// Set curve name
    func setCurveName(_ name: String) {
        curve.name = name
    }
    
    /// Apply a preset curve
    func applyPreset(_ preset: ThrottleCurve) {
        curve = preset
    }
    
    /// Export curve to JSON
    func exportToJSON() -> [String: Any] {
        return curve.toJSON()
    }
    
    /// Save curve to profile (requires client connection)
    func saveToProfile() async throws {
        guard let client = client else {
            throw NSError(
                domain: "ThrottleCurveViewModel",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "No WiFi Linker client connected"]
            )
        }
        
        // For now, we'll encode the curve as a JSON string in a parameter
        // In a full implementation, this would be a dedicated profile field
        let jsonData = try JSONEncoder().encode(curve)
        guard let jsonString = String(data: jsonData, encoding: .utf8) else {
            throw NSError(
                domain: "ThrottleCurveViewModel",
                code: -2,
                userInfo: [NSLocalizedDescriptionKey: "Failed to encode curve"]
            )
        }
        
        try await client.setParameter(named: "throttle_curve", value: jsonString)
    }
    
    /// Load curve from profile
    func loadFromProfile() async throws {
        guard let client = client else {
            throw NSError(
                domain: "ThrottleCurveViewModel",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "No WiFi Linker client connected"]
            )
        }
        
        let param = try await client.getParameter(named: "throttle_curve")
        
        guard let data = param.value.data(using: .utf8),
              let loadedCurve = try? JSONDecoder().decode(ThrottleCurve.self, from: data) else {
            // If we can't decode, keep the current curve
            return
        }
        
        curve = loadedCurve
    }
}