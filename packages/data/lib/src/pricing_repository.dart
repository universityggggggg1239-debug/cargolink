import 'package:cargolink_core/cargolink_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `config/pricing`. Missing document → [PricingConfig.defaults].
class PricingRepository {
  PricingRepository._();
  static final instance = PricingRepository._();

  DocumentReference<Map<String, dynamic>> get _doc =>
      FirebaseFirestore.instance.collection('config').doc('pricing');

  Stream<PricingConfig> watch() => _doc.snapshots().map((s) => PricingConfig.fromMap(s.data()));

  /// Admin only.
  Future<void> save(PricingConfig config) => _doc.set(config.toMap());
}
