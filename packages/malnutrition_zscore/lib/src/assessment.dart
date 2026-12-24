import 'guideline_table.dart';
import 'lms.dart';

enum Sex { male, female }

/// Bilateral pitting oedema grade.
enum Oedema { none, plus1, plus2, plus3 }

/// SAM = severe, MAM = moderate, normal = >= -2 z / above MUAC cut-off.
/// notApplicable = this indicator does not apply to the child's age.
enum NutritionStatus { notApplicable, normal, mam, sam }

/// Codes the UI turns into Arabic/English messages.
enum Notice {
  /// Any oedema: guideline says refer for inpatient care.
  oedemaReferInpatient,

  /// +++ oedema is a complication in the decision tree (Figure 1).
  severeOedemaComplication,

  /// Age exactly 60 months: the WHO 5-19 reference starts at 61 months,
  /// so BMI-for-age and weight-for-age are not calculated.
  bmiStartsAt61Months,

  /// Boy aged 14+ whose MUAC is close to the cut-off: guideline says refer.
  borderlineMuacBoy14Plus,

  /// Weight or height could not be measured, so there is no BMI-for-age.
  /// The guideline (page 3) allows admission on MUAC only in this case.
  weightHeightNotMeasured,

  /// Weight was reduced for winter clothes.
  clothesCorrectionApplied,

  /// The value sits on a printed cut-off line: the guideline table and the
  /// LMS equation disagree within rounding (< 0.05). The table decides;
  /// the z-score number is for information.
  onCutoffLine,
}

/// RULE: the guideline tables (pages 7-18) decide the classification.
/// A child is SAM when the value is below the printed -3 SD column and
/// MAM when it is below the printed -2 SD column. Enrolment below -2 is
/// stated in the guideline; SAM below -3 is the WHO convention ("severe
/// thinness"), approved by the nutrition team.
/// The LMS z-score is only the number shown to the nurse.
const double kMamZ = -2.0;
const double kSamZ = -3.0;

/// The printed tables have one decimal, so BMI and weight are rounded to
/// one decimal (half up) before they are compared with the table, as a
/// nurse does by hand. Approved by the nutrition team.
const bool kRoundToOneDecimal = true;

double roundOneDecimal(double x) => (x * 10 + 1e-9).round() / 10;

/// Clothes correction (guideline, page 3): 300 g under 10 years,
/// 400 g from 10 years. The guideline does not say which applies at
/// exactly 10 years; here 10 years uses 400 g.
const double kClothesUnder10Kg = 0.3;
const double kClothes10PlusKg = 0.4;

/// The guideline asks to refer "borderline" boys aged 14+ but gives no
/// number. Less than 5 mm above the cut-off: approved by the nutrition team.
const int kBorderlineMarginMm = 5;

/// Programme age range: 5 years 0 months to 17 years 11 months.
const int kMinAgeMonths = 60;
const int kMaxAgeMonths = 215;

/// Weight-for-age is used up to 10 years 0 months (last printed row).
const int kWfaMaxAgeMonths = 120;

class MuacCutoff {
  final int ageYears;
  final int samBelow; // SAM if MUAC < samBelow
  final int mamBelow; // MAM if samBelow <= MUAC < mamBelow
  const MuacCutoff(this.ageYears, this.samBelow, this.mamBelow);

  factory MuacCutoff.fromJson(Map<String, dynamic> j) => MuacCutoff(
      j['ageYears'] as int, j['samBelow'] as int, j['mamBelow'] as int);
}

class AssessmentInput {
  final Sex sex;
  final DateTime birthDate;
  final DateTime measureDate;

  /// Null when it could not be measured; then [muacMm] is required.
  final double? weightKg;
  final double? heightCm;
  final int? muacMm;
  final Oedema oedema;
  final bool winterClothes;

  const AssessmentInput({
    required this.sex,
    required this.birthDate,
    required this.measureDate,
    this.weightKg,
    this.heightCm,
    this.muacMm,
    this.oedema = Oedema.none,
    this.winterClothes = false,
  });
}

class AssessmentResult {
  final int ageMonths;
  final int ageYears;

  /// Null when the weight was not measured.
  final double? weightUsedKg;

  /// Null when the weight or the height was not measured.
  final double? bmi;
  final double? bmiZ;
  final NutritionStatus bmiStatus;
  final double? wfaZ;
  final NutritionStatus wfaStatus;
  final NutritionStatus muacStatus;
  final NutritionStatus overall;
  final bool eligible; // any indicator MAM/SAM
  final bool referInpatient;
  final List<Notice> notices;

  const AssessmentResult({
    required this.ageMonths,
    required this.ageYears,
    required this.weightUsedKg,
    required this.bmi,
    required this.bmiZ,
    required this.bmiStatus,
    required this.wfaZ,
    required this.wfaStatus,
    required this.muacStatus,
    required this.overall,
    required this.eligible,
    required this.referInpatient,
    required this.notices,
  });
}

/// Age in completed months, the way the printed tables are read
/// (5:3 means 5 years and 3 completed months = 63).
int completedMonths(DateTime birth, DateTime on) {
  var months = (on.year - birth.year) * 12 + (on.month - birth.month);
  if (on.day < birth.day) months -= 1;
  return months;
}

/// Classification from the printed guideline row (the authority).
NutritionStatus statusFromTable(double value, GuidelineRow row) {
  if (value < row.minus3) return NutritionStatus.sam;
  if (value < row.minus2) return NutritionStatus.mam;
  return NutritionStatus.normal;
}

NutritionStatus statusFromZ(double z) {
  if (z < kSamZ) return NutritionStatus.sam;
  if (z < kMamZ) return NutritionStatus.mam;
  return NutritionStatus.normal;
}

NutritionStatus worst(Iterable<NutritionStatus> s) =>
    s.fold(NutritionStatus.notApplicable, (a, b) => b.index > a.index ? b : a);

class MalnutritionCalculator {
  /// Guideline tables as printed: they decide SAM / MAM / normal.
  final GuidelineTable tableBmiBoys, tableBmiGirls, tableWfaBoys, tableWfaGirls;

  /// WHO LMS parameters: used only to show the z-score number.
  final LmsTable bmiBoys, bmiGirls, wfaBoys, wfaGirls;
  final Map<int, MuacCutoff> muac;

  MalnutritionCalculator({
    required this.tableBmiBoys,
    required this.tableBmiGirls,
    required this.tableWfaBoys,
    required this.tableWfaGirls,
    required this.bmiBoys,
    required this.bmiGirls,
    required this.wfaBoys,
    required this.wfaGirls,
    required List<MuacCutoff> muacCutoffs,
  }) : muac = {for (final c in muacCutoffs) c.ageYears: c};

  NutritionStatus muacStatus(int ageYears, int muacMm) {
    final c = muac[ageYears];
    if (c == null) return NutritionStatus.notApplicable;
    if (muacMm < c.samBelow) return NutritionStatus.sam;
    if (muacMm < c.mamBelow) return NutritionStatus.mam;
    return NutritionStatus.normal;
  }

  AssessmentResult assess(AssessmentInput i) {
    final heightCm = i.heightCm;
    var weight = i.weightKg;
    if (weight != null && (weight < 5 || weight > 150)) {
      throw ArgumentError.value(weight, 'weightKg', 'expected 5-150 kg');
    }
    if (heightCm != null && (heightCm < 70 || heightCm > 220)) {
      throw ArgumentError.value(heightCm, 'heightCm', 'expected 70-220 cm');
    }
    if (i.muacMm != null && (i.muacMm! < 70 || i.muacMm! > 400)) {
      throw ArgumentError.value(i.muacMm, 'muacMm', 'expected 70-400 mm');
    }
    if ((weight == null || heightCm == null) && i.muacMm == null) {
      throw ArgumentError.notNull('muacMm (weight or height not measured)');
    }
    final ageMonths = completedMonths(i.birthDate, i.measureDate);
    if (ageMonths < kMinAgeMonths || ageMonths > kMaxAgeMonths) {
      throw RangeError.range(ageMonths, kMinAgeMonths, kMaxAgeMonths,
          'ageMonths', 'guideline covers 5-17 years only');
    }
    final ageYears = ageMonths ~/ 12;
    final notices = <Notice>[];

    if (weight != null && i.winterClothes) {
      weight -= ageYears < 10 ? kClothesUnder10Kg : kClothes10PlusKg;
      notices.add(Notice.clothesCorrectionApplied);
    }

    if (weight != null && kRoundToOneDecimal) weight = roundOneDecimal(weight);
    double? bmi;
    if (weight != null && heightCm != null) {
      final hM = heightCm / 100;
      bmi = weight / (hM * hM);
      if (kRoundToOneDecimal) bmi = roundOneDecimal(bmi);
    }
    final male = i.sex == Sex.male;

    double? bmiZ;
    var bmiStatus = NutritionStatus.notApplicable;
    final bmiTableRow = (male ? tableBmiBoys : tableBmiGirls).rowFor(ageMonths);
    final bmiLmsRow = (male ? bmiBoys : bmiGirls).rowFor(ageMonths);
    if (bmiTableRow == null || bmiLmsRow == null) {
      notices.add(Notice.bmiStartsAt61Months);
    } else if (bmi == null) {
      notices.add(Notice.weightHeightNotMeasured);
    } else {
      bmiStatus = statusFromTable(bmi, bmiTableRow);
      bmiZ = bmiLmsRow.zScore(bmi);
      if (statusFromZ(bmiZ) != bmiStatus) notices.add(Notice.onCutoffLine);
    }

    double? wfaZ;
    var wfaStatus = NutritionStatus.notApplicable;
    final wfaTableRow = (male ? tableWfaBoys : tableWfaGirls).rowFor(ageMonths);
    final wfaLmsRow = (male ? wfaBoys : wfaGirls).rowFor(ageMonths);
    if (weight != null && wfaTableRow != null && wfaLmsRow != null) {
      wfaStatus = statusFromTable(weight, wfaTableRow);
      wfaZ = wfaLmsRow.zScore(weight);
      if (statusFromZ(wfaZ) != wfaStatus &&
          !notices.contains(Notice.onCutoffLine)) {
        notices.add(Notice.onCutoffLine);
      }
    }

    var muacSt = NutritionStatus.notApplicable;
    if (i.muacMm != null) {
      muacSt = muacStatus(ageYears, i.muacMm!);
      final c = muac[ageYears];
      if (male && ageYears >= 14 && c != null &&
          muacSt == NutritionStatus.normal &&
          i.muacMm! < c.mamBelow + kBorderlineMarginMm) {
        notices.add(Notice.borderlineMuacBoy14Plus);
      }
    }

    var overall = worst([bmiStatus, wfaStatus, muacSt]);
    final referInpatient = i.oedema != Oedema.none;
    if (referInpatient) {
      notices.add(Notice.oedemaReferInpatient);
      overall = NutritionStatus.sam;
    }
    if (i.oedema == Oedema.plus3) notices.add(Notice.severeOedemaComplication);

    return AssessmentResult(
      ageMonths: ageMonths,
      ageYears: ageYears,
      weightUsedKg: weight,
      bmi: bmi,
      bmiZ: bmiZ,
      bmiStatus: bmiStatus,
      wfaZ: wfaZ,
      wfaStatus: wfaStatus,
      muacStatus: muacSt,
      overall: overall,
      eligible: overall == NutritionStatus.mam || overall == NutritionStatus.sam,
      referInpatient: referInpatient,
      notices: notices,
    );
  }
}
