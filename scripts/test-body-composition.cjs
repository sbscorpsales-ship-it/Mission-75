const assert = require('node:assert/strict');
const { calculate } = require('./body-composition.js');

const male = calculate({ heightCm: 180, weightKg: 80, waistCm: 90, neckCm: 40, sex: 'male' });
assert.ok(Math.abs(male.bmi - 24.691358) < 0.00001);
assert.ok(Math.abs(male.bodyFatPercent - 18.4620789) < 0.00001);
assert.ok(Math.abs(male.fatMassKg + male.leanMassKg - 80) < 0.000001);
assert.equal(male.bodyFatMethod, 'US Navy circumference estimate');

const female = calculate({ heightCm: 165, weightKg: 65, waistCm: 75, neckCm: 32, hipCm: 100, sex: 'female' });
assert.ok(Math.abs(female.bodyFatPercent - 30.2368064) < 0.00001);
assert.ok(Math.abs(female.waistToHeightRatio - 75 / 165) < 0.000001);
assert.ok(Math.abs(female.waistToHipRatio - 0.75) < 0.000001);

const missingSex = calculate({ heightCm: 180, weightKg: 80, waistCm: 90, neckCm: 40, sex: '' });
assert.equal(missingSex.bmi !== null, true);
assert.equal(missingSex.bodyFatPercent, null);

const missingHip = calculate({ heightCm: 165, weightKg: 65, waistCm: 75, neckCm: 32, sex: 'female' });
assert.equal(missingHip.bodyFatPercent, null);

const invalid = calculate({ heightCm: 0, weightKg: 0, waistCm: 20, neckCm: 30, sex: 'male' });
assert.equal(invalid.bmi, null);
assert.equal(invalid.bodyFatPercent, null);
console.log('Body composition formula and validation checks passed.');
