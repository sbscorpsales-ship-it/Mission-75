package com.paramitsolutions.gativx

import kotlin.math.ln

internal data class GativxBodyMeasurement(
    val id: String,
    val measuredOn: String,
    val weightKg: Double?,
    val waistCm: Double?,
    val neckCm: Double?,
    val hipCm: Double?
)

internal data class GativxBodyCompositionMetrics(
    val bmi: Double? = null,
    val bodyFatPercent: Double? = null,
    val fatMassKg: Double? = null,
    val leanMassKg: Double? = null,
    val waistToHeightRatio: Double? = null,
    val waistToHipRatio: Double? = null
)

internal object GativxBodyComposition {
    fun calculate(heightCm: Double?, weightKg: Double?, waistCm: Double?, neckCm: Double?, hipCm: Double?, sex: String?): GativxBodyCompositionMetrics {
        fun valid(value: Double?, low: Double, high: Double) = value != null && value.isFinite() && value in low..high
        fun log10(value: Double) = ln(value) / ln(10.0)
        fun inches(cm: Double) = cm / 2.54

        val bmi = if (valid(heightCm, 80.0, 250.0) && valid(weightKg, 25.0, 400.0)) {
            val height = heightCm!! / 100.0
            weightKg!! / (height * height)
        } else null
        val waistHeight = if (valid(heightCm, 80.0, 250.0) && valid(waistCm, 30.0, 250.0)) waistCm!! / heightCm!! else null
        val waistHip = if (valid(waistCm, 30.0, 250.0) && valid(hipCm, 40.0, 250.0)) waistCm!! / hipCm!! else null
        if (!valid(heightCm, 80.0, 250.0) || !valid(waistCm, 30.0, 250.0) || !valid(neckCm, 20.0, 100.0) || waistCm!! <= neckCm!!) {
            return GativxBodyCompositionMetrics(bmi = bmi, waistToHeightRatio = waistHeight, waistToHipRatio = waistHip)
        }
        val height = heightCm!!
        val waist = waistCm!!
        val neck = neckCm!!
        val fat = when (sex?.trim()?.lowercase()) {
            "male" -> 86.010 * log10(inches(waist - neck)) - 70.041 * log10(inches(height)) + 36.76
            "female" -> if (valid(hipCm, 40.0, 250.0) && waist + hipCm!! > neck) {
                163.205 * log10(inches(waist + hipCm!! - neck)) - 97.684 * log10(inches(height)) - 78.387
            } else null
            else -> null
        }?.takeIf { it.isFinite() && it in 2.0..75.0 }
        val fatMass = if (fat != null && valid(weightKg, 25.0, 400.0)) weightKg!! * fat / 100.0 else null
        return GativxBodyCompositionMetrics(
            bmi = bmi,
            bodyFatPercent = fat,
            fatMassKg = fatMass,
            leanMassKg = if (fatMass != null) weightKg!! - fatMass else null,
            waistToHeightRatio = waistHeight,
            waistToHipRatio = waistHip
        )
    }
}
