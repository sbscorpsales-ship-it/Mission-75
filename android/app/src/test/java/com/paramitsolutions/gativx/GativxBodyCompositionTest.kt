package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class GativxBodyCompositionTest {
    @Test fun maleUsNavyEstimateAndBodyMassSplit() {
        val value = GativxBodyComposition.calculate(180.0, 80.0, 90.0, 40.0, null, "male")
        assertEquals(24.691358, value.bmi!!, 0.00001)
        assertEquals(18.462079, value.bodyFatPercent!!, 0.00001)
        assertEquals(80.0, value.fatMassKg!! + value.leanMassKg!!, 0.000001)
    }

    @Test fun femaleFormulaAndRatios() {
        val value = GativxBodyComposition.calculate(165.0, 65.0, 75.0, 32.0, 100.0, "female")
        assertEquals(30.236806, value.bodyFatPercent!!, 0.00001)
        assertEquals(75.0 / 165.0, value.waistToHeightRatio!!, 0.000001)
        assertEquals(0.75, value.waistToHipRatio!!, 0.000001)
    }

    @Test fun missingSexOrFemaleHipDoesNotInventBodyFat() {
        assertNull(GativxBodyComposition.calculate(180.0, 80.0, 90.0, 40.0, null, null).bodyFatPercent)
        assertNull(GativxBodyComposition.calculate(165.0, 65.0, 75.0, 32.0, null, "female").bodyFatPercent)
    }

    @Test fun invalidMeasurementsAreRejected() {
        val value = GativxBodyComposition.calculate(Double.NaN, 0.0, 20.0, 30.0, 10.0, "male")
        assertNull(value.bmi)
        assertNull(value.bodyFatPercent)
        assertNull(value.waistToHeightRatio)
        assertNull(value.waistToHipRatio)
    }
}
