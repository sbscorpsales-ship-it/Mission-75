(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (root) root.GativxBodyComposition = api;
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  const finite = (v) => v !== null && v !== undefined && v !== '' && Number.isFinite(Number(v));
  const cmToIn = (cm) => Number(cm) / 2.54;
  const log10 = (v) => Math.log(v) / Math.LN10;

  function calculate(input = {}) {
    const height = Number(input.heightCm);
    const weight = Number(input.weightKg);
    const waist = Number(input.waistCm);
    const neck = Number(input.neckCm);
    const hip = Number(input.hipCm);
    const sex = String(input.sex || '').trim().toLowerCase();
    const result = { bmi: null, bodyFatPercent: null, fatMassKg: null, leanMassKg: null,
      waistToHeightRatio: null, waistToHipRatio: null, bodyFatMethod: null, missing: [] };

    if (finite(input.heightCm) && height >= 80 && height <= 250 && finite(input.weightKg) && weight >= 25 && weight <= 400) {
      result.bmi = weight / ((height / 100) ** 2);
    } else {
      if (!finite(input.heightCm) || height < 80 || height > 250) result.missing.push('valid height');
      if (!finite(input.weightKg) || weight < 25 || weight > 400) result.missing.push('valid weight');
    }
    if (finite(input.heightCm) && height >= 80 && height <= 250 && finite(input.waistCm) && waist >= 30 && waist <= 250) {
      result.waistToHeightRatio = waist / height;
    }
    if (finite(input.waistCm) && waist > 0 && finite(input.hipCm) && hip >= 40 && hip <= 250) result.waistToHipRatio = waist / hip;

    const validBase = finite(input.heightCm) && height >= 80 && height <= 250 &&
      finite(input.waistCm) && waist >= 30 && waist <= 250 &&
      finite(input.neckCm) && neck >= 20 && neck <= 100 && waist > neck;
    if (sex === 'male' && validBase) {
      result.bodyFatPercent = 86.010 * log10(cmToIn(waist - neck)) - 70.041 * log10(cmToIn(height)) + 36.76;
    } else if (sex === 'female' && validBase && finite(input.hipCm) && hip >= 40 && hip <= 250 && waist + hip > neck) {
      result.bodyFatPercent = 163.205 * log10(cmToIn(waist + hip - neck)) - 97.684 * log10(cmToIn(height)) - 78.387;
    } else {
      result.missing.push(sex === 'male' || sex === 'female' ? 'measurements required for the selected formula' : 'profile sex for the selected formula');
    }
    if (result.bodyFatPercent != null) {
      if (result.bodyFatPercent < 2 || result.bodyFatPercent > 75) {
        result.bodyFatPercent = null;
        result.missing.push('circumference values within the method’s supported result range');
      } else {
        result.bodyFatMethod = 'US Navy circumference estimate';
        if (finite(input.weightKg) && weight >= 25 && weight <= 400) {
          result.fatMassKg = weight * result.bodyFatPercent / 100;
          result.leanMassKg = weight - result.fatMassKg;
        }
      }
    }
    result.missing = [...new Set(result.missing)];
    return result;
  }

  return { calculate };
});
