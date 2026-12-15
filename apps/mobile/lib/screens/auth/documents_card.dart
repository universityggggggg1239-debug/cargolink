import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app.dart';

/// A verification document a driver or helper uploads.
enum DocKind {
  cnic('CNIC (front side)', 'cnic', Icons.badge_outlined),
  licence('Driving licence', 'licence', Icons.credit_card_outlined);

  const DocKind(this.label, this.folder, this.icon);
  final String label;
  final String folder;
  final IconData icon;

  String? urlOf(AppUser u) => this == DocKind.cnic ? u.cnicUrl : u.licenceUrl;

  /// Drivers upload both; helpers only the CNIC.
  static List<DocKind> neededBy(AppUser u) => u.role == UserRole.driver ? values : const [DocKind.cnic];
}

/// Picks a photo from the camera or gallery; null if the user cancelled. Tests pass their own.
typedef PhotoPicker = Future<Uint8List?> Function(ImageSource source);

/// Uploads the photo and saves its link on the profile. Tests pass their own.
typedef DocumentSaver = Future<void> Function(DocKind kind, Uint8List bytes);

/// "Your documents": CNIC (and licence for drivers), each with a photo or an "Add photo" button.
/// The admin looks at these before verifying the account.
class DocumentsCard extends StatefulWidget {
  const DocumentsCard({super.key, required this.me, this.pick, this.save});

  final AppUser me;
  final PhotoPicker? pick;
  final DocumentSaver? save;

  @override
  State<DocumentsCard> createState() => _DocumentsCardState();
}

class _DocumentsCardState extends State<DocumentsCard> {
  DocKind? _busy;

  /// Photos saved in this session, shown until the profile update arrives.
  final Map<DocKind, Uint8List> _local = {};

  Future<Uint8List?> _defaultPick(ImageSource source) async {
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    return file?.readAsBytes();
  }

  Future<void> _defaultSave(DocKind kind, Uint8List bytes) async {
    final url = await UploadService.instance
        .uploadImage(bytes, folder: kind.folder, filename: '${kind.folder}_${widget.me.uid}.jpg');
    await UserRepository.instance.setDocument(
      widget.me.uid,
      cnicUrl: kind == DocKind.cnic ? url : null,
      licenceUrl: kind == DocKind.licence ? url : null,
    );
  }

  Future<void> _add(DocKind kind) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _busy = kind);
    try {
      final bytes = await (widget.pick ?? _defaultPick)(source);
      if (bytes == null) return;
      await (widget.save ?? _defaultSave)(kind, bytes);
      if (!mounted) return;
      setState(() => _local[kind] = bytes);
      showMessage(context, '${kind.label} uploaded.');
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kinds = DocKind.neededBy(widget.me);
    return SectionCard(
      title: 'Your documents',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text(
          'Upload clear photos so the admin can check who you are. '
          'Only you and the CargoLink admin can see them.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final k in kinds) ...[
          _DocRow(
            kind: k,
            url: k.urlOf(widget.me),
            local: _local[k],
            busy: _busy == k,
            locked: widget.me.verified,
            onAdd: _busy == null ? () => _add(k) : null,
          ),
          if (k != kinds.last) const Divider(height: 20),
        ],
      ]),
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({
    required this.kind,
    required this.url,
    required this.local,
    required this.busy,
    required this.locked,
    required this.onAdd,
  });

  final DocKind kind;
  final String? url;
  final Uint8List? local;
  final bool busy;
  final bool locked;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final has = url != null || local != null;
    Widget thumb;
    if (local != null) {
      thumb = Image.memory(local!,
          fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(kind.icon, color: AppColors.successText));
    } else if (url != null) {
      thumb = Image.network(url!,
          fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(kind.icon, color: AppColors.textSecondary));
    } else {
      thumb = Icon(kind.icon, color: AppColors.textSecondary);
    }
    return Row(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(width: 72, height: 48, color: AppColors.inputFill, child: thumb),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kind.label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(
            has ? 'Uploaded' : 'Needed',
            style: TextStyle(fontSize: 12.5, color: has ? AppColors.successText : AppColors.pendingText),
          ),
        ]),
      ),
      if (busy)
        const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
      else if (!locked)
        TextButton(onPressed: onAdd, child: Text(has ? 'Replace' : 'Add photo')),
    ]);
  }
}
