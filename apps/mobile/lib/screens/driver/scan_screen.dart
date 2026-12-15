import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Saves a successful scan. Defaults to Firestore; tests pass their own.
typedef ScanSaver = Future<void> Function(Booking booking, ScanStep step);

Future<void> _saveToFirestore(Booking b, ScanStep step) =>
    step == ScanStep.pickup ? BookingRepository.instance.markPickedUp(b) : BookingRepository.instance.markDelivered(b);

/// Driver scans the customer's shipment QR at pickup and at delivery.
///
/// Opened from a job (then only that job's code is accepted) or from the Home "Scan" button
/// (any of the driver's jobs). If the camera cannot read the code, the driver can type the
/// six-character code shown under the customer's QR.
class ScanScreen extends StatefulWidget {
  const ScanScreen({
    super.key,
    required this.me,
    required this.jobs,
    this.expected,
    this.camera = true,
    this.save = _saveToFirestore,
  });

  final AppUser me;

  /// The driver's jobs at the time of opening.
  final List<Booking> jobs;

  /// When scanning from a job screen: the booking the code must belong to.
  final Booking? expected;

  /// False in widget tests (no camera there).
  final bool camera;
  final ScanSaver save;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  MobileScannerController? _controller;

  /// Result being shown (success or error). While set, new camera frames are ignored.
  QrCheckResult? _result;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    if (widget.camera) _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  List<Booking> get _scannable => [
        for (final j in widget.expected == null ? widget.jobs : [widget.expected!])
          if (j.status == BookingStatus.assigned || j.status == BookingStatus.inTransit) j,
      ];

  void _onDetect(BarcodeCapture capture) {
    if (_result != null || _saving) return;
    final raw = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
    if (raw == null) return;
    _handle(QrCheck.checkQr(raw, jobs: widget.jobs, driverId: widget.me.uid, expected: widget.expected));
  }

  Future<void> _handle(QrCheckResult r) async {
    setState(() => _result = r);
    if (!r.ok) return;
    setState(() => _saving = true);
    try {
      await widget.save(r.booking!, r.step!);
      if (mounted) setState(() => _saved = true);
    } catch (e) {
      if (mounted) setState(() => _result = QrCheckResult.fail(AuthRepository.friendlyError(e), r.booking));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _again() => setState(() {
        _result = null;
        _saved = false;
      });

  Future<void> _typeCode() async {
    final jobs = _scannable;
    if (jobs.isEmpty) {
      _handle(const QrCheckResult.fail('No job is waiting for a pickup or delivery scan.'));
      return;
    }
    final picked = await showDialog<(Booking, String)>(
      context: context,
      builder: (_) => _TypeCodeDialog(jobs: jobs),
    );
    if (picked == null || !mounted) return;
    _handle(QrCheck.checkShortCode(picked.$2, job: picked.$1, driverId: widget.me.uid));
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.expected == null ? 'Scan shipment QR' : 'Scan ${widget.expected!.code}';
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(title)),
      body: Stack(children: [
        Positioned.fill(
          child: _controller == null
              ? const ColoredBox(color: Colors.black)
              : MobileScanner(controller: _controller!, onDetect: _onDetect),
        ),
        if (_result == null) ...[
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.orange, width: 4),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 30,
            child: Column(children: [
              const Text('Point the camera at the QR code on the customer\'s phone',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 15)),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _typeCode,
                icon: const Icon(Icons.keyboard_outlined),
                label: const Text('Type the code instead'),
              ),
            ]),
          ),
        ] else
          Positioned.fill(
            child: _ResultPanel(
              result: _result!,
              saving: _saving,
              saved: _saved,
              onAgain: _again,
              onDone: () => Navigator.pop(context, _saved),
            ),
          ),
      ]),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.result,
    required this.saving,
    required this.saved,
    required this.onAgain,
    required this.onDone,
  });

  final QrCheckResult result;
  final bool saving;
  final bool saved;
  final VoidCallback onAgain;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final ok = result.ok;
    final b = result.booking;
    final String title;
    final String text;
    if (!ok) {
      title = 'Scan refused';
      text = result.error!;
    } else if (!saved) {
      title = 'Checking…';
      text = 'Saving the scan for ${b!.code}.';
    } else if (result.step == ScanStep.pickup) {
      title = 'Pickup confirmed';
      text = '${b!.code} · ${b.customerName.split(' ').first}\nLoad the goods, then tap "Start trip".';
    } else {
      title = 'Delivered!';
      text = '${b!.code} reached the right customer. Job complete.';
    }

    return Container(
      color: ok ? AppColors.successText : AppColors.dangerText,
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (saving)
          const CircularProgressIndicator(color: Colors.white)
        else
          Icon(ok ? Icons.check_circle : Icons.error_outline, color: Colors.white, size: 90),
        const SizedBox(height: 20),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
        const SizedBox(height: 28),
        if (!saving)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: ok ? AppColors.successText : AppColors.dangerText,
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: ok ? onDone : onAgain,
              child: Text(ok ? 'DONE' : 'SCAN AGAIN'),
            ),
          ),
        if (!ok && !saving)
          TextButton(onPressed: onDone, child: const Text('Close', style: TextStyle(color: Colors.white))),
      ]),
    );
  }
}

class _TypeCodeDialog extends StatefulWidget {
  const _TypeCodeDialog({required this.jobs});

  final List<Booking> jobs;

  @override
  State<_TypeCodeDialog> createState() => _TypeCodeDialogState();
}

class _TypeCodeDialogState extends State<_TypeCodeDialog> {
  late Booking _job = widget.jobs.first;
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Type the code'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.jobs.length > 1)
          DropdownButton<Booking>(
            value: _job,
            isExpanded: true,
            items: [
              for (final j in widget.jobs)
                DropdownMenuItem(value: j, child: Text('${j.code} · ${j.customerName.split(' ').first}')),
            ],
            onChanged: (j) => setState(() => _job = j ?? _job),
          )
        else
          Text('${_job.code} · ${_job.customerName.split(' ').first}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        const Text('Ask the customer for the 6-character code under their QR.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        const SizedBox(height: 8),
        TextField(
          controller: _code,
          autofocus: true,
          maxLength: 6,
          style: const TextStyle(fontSize: 22, letterSpacing: 5, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(hintText: 'ABC123', counterText: ''),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(minimumSize: const Size(100, 44)),
          onPressed: () => Navigator.pop(context, (_job, _code.text)),
          child: const Text('CHECK'),
        ),
      ],
    );
  }
}
