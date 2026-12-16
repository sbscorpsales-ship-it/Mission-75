import Foundation

struct GATIVXBodyMeasurement: Decodable, Equatable, Identifiable {
    let id: UUID
    let measuredOn: String
    let weightKg: Double?
    let waistCm: Double?
    let neckCm: Double?
    let hipCm: Double?
    let source: String?

    enum CodingKeys: String, CodingKey {
        case id
        case measuredOn = "measured_on"
        case weightKg = "weight_kg"
        case waistCm = "waist_cm"
        case neckCm = "neck_cm"
        case hipCm = "hip_cm"
        case source
    }
}

struct GATIVXBodyCompositionMetrics: Equatable {
    var bmi: Double?
    var bodyFatPercent: Double?
    var fatMassKg: Double?
    var leanMassKg: Double?
    var waistToHeightRatio: Double?
    var waistToHipRatio: Double?
    var method: String?

    static func calculate(
        heightCm: Double?, weightKg: Double?, waistCm: Double?, neckCm: Double?,
        hipCm: Double?, sex: String?
    ) -> GATIVXBodyCompositionMetrics {
        func valid(_ value: Double?, _ range: ClosedRange<Double>) -> Bool {
            guard let value else { return false }
            return value.isFinite && range.contains(value)
        }
        func inches(_ centimetres: Double) -> Double { centimetres / 2.54 }
        var result = GATIVXBodyCompositionMetrics(
            bmi: nil, bodyFatPercent: nil, fatMassKg: nil, leanMassKg: nil,
            waistToHeightRatio: nil, waistToHipRatio: nil, method: nil
        )
        if valid(heightCm, 80...250), valid(weightKg, 25...400), let heightCm, let weightKg {
            result.bmi = weightKg / pow(heightCm / 100, 2)
        }
        if valid(heightCm, 80...250), valid(waistCm, 30...250), let heightCm, let waistCm {
            result.waistToHeightRatio = waistCm / heightCm
        }
        if valid(waistCm, 30...250), valid(hipCm, 40...250), let waistCm, let hipCm {
            result.waistToHipRatio = waistCm / hipCm
        }
        guard valid(heightCm, 80...250), valid(waistCm, 30...250),
              valid(neckCm, 20...100), let heightCm, let waistCm, let neckCm,
              waistCm > neckCm else { return result }
        let normalizedSex = sex?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let bodyFat: Double?
        if normalizedSex == "male" {
            bodyFat = 86.010 * log10(inches(waistCm - neckCm)) - 70.041 * log10(inches(heightCm)) + 36.76
        } else if normalizedSex == "female", valid(hipCm, 40...250), let hipCm,
                  waistCm + hipCm > neckCm {
            bodyFat = 163.205 * log10(inches(waistCm + hipCm - neckCm)) - 97.684 * log10(inches(heightCm)) - 78.387
        } else {
            bodyFat = nil
        }
        guard let bodyFat, bodyFat.isFinite, (2...75).contains(bodyFat) else { return result }
        result.bodyFatPercent = bodyFat
        result.method = "US Navy circumference estimate"
        if valid(weightKg, 25...400), let weightKg {
            result.fatMassKg = weightKg * bodyFat / 100
            result.leanMassKg = weightKg - (result.fatMassKg ?? 0)
        }
        return result
    }
}
