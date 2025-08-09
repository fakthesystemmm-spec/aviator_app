import 'dart:math';

class PredictionService {
  // Basit: Son N ortalaması
  double predict(List<double> values, {int window = 10}) {
    if (values.isEmpty) return double.nan;
    final start = values.length > window ? values.length - window : 0;
    final slice = values.sublist(start);
    final avg = slice.reduce((a, b) => a + b) / slice.length;
    // Hafif bir düzenleme: küçük random jitter kaldırıldı
    return avg;
  }
}
