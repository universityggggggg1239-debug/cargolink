/// One item the customer wants to move. Sizes are in centimetres, weight in kg.
class CargoItem {
  const CargoItem({
    required this.name,
    required this.lengthCm,
    required this.widthCm,
    required this.heightCm,
    required this.weightKg,
    this.quantity = 1,
    this.measuredByAR = false,
    this.photoUrl,
  });

  final String name;
  final double lengthCm;
  final double widthCm;
  final double heightCm;
  final double weightKg;
  final int quantity;
  final bool measuredByAR;
  final String? photoUrl;

  double get volumeCm3 => lengthCm * widthCm * heightCm * quantity;
  double get volumeM3 => volumeCm3 / 1000000;
  double get totalWeightKg => weightKg * quantity;

  /// "120 × 80 × 70 cm"
  String get sizeLabel =>
      '${lengthCm.toStringAsFixed(0)} × ${widthCm.toStringAsFixed(0)} × ${heightCm.toStringAsFixed(0)} cm';

  /// "2 × Chair" or "Sofa set"
  String get label => quantity > 1 ? '$quantity × $name' : name;

  CargoItem copyWith({
    String? name,
    double? lengthCm,
    double? widthCm,
    double? heightCm,
    double? weightKg,
    int? quantity,
    bool? measuredByAR,
    String? photoUrl,
  }) =>
      CargoItem(
        name: name ?? this.name,
        lengthCm: lengthCm ?? this.lengthCm,
        widthCm: widthCm ?? this.widthCm,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        quantity: quantity ?? this.quantity,
        measuredByAR: measuredByAR ?? this.measuredByAR,
        photoUrl: photoUrl ?? this.photoUrl,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'lengthCm': lengthCm,
        'widthCm': widthCm,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'quantity': quantity,
        'measuredByAR': measuredByAR,
        if (photoUrl != null) 'photoUrl': photoUrl,
      };

  factory CargoItem.fromMap(Map<String, dynamic> m) => CargoItem(
        name: (m['name'] ?? '') as String,
        lengthCm: (m['lengthCm'] as num?)?.toDouble() ?? 0,
        widthCm: (m['widthCm'] as num?)?.toDouble() ?? 0,
        heightCm: (m['heightCm'] as num?)?.toDouble() ?? 0,
        weightKg: (m['weightKg'] as num?)?.toDouble() ?? 0,
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
        measuredByAR: (m['measuredByAR'] ?? false) as bool,
        photoUrl: m['photoUrl'] as String?,
      );
}
