/// Reads a typed decimal number, or null if it is not one.
///
/// Many phone keyboards type a comma where the locale uses one, which
/// [double.tryParse] rejects: "82,5" would otherwise clear the weight.
double? parseDecimalInput(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));
