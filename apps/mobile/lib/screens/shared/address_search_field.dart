import 'dart:async';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

/// Looks up addresses. Defaults to OpenStreetMap; tests pass their own.
typedef AddressSearch = Future<List<AddressSuggestion>> Function(String query);

/// Address box with OpenStreetMap suggestions under it. Picking one gives exact coordinates
/// (and so the real road distance). Typing without picking still works, without coordinates.
class AddressSearchField extends StatefulWidget {
  const AddressSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    required this.onPicked,
    required this.onEdited,
    this.picked = false,
    this.search,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;

  /// A suggestion was chosen.
  final ValueChanged<AddressSuggestion> onPicked;

  /// The text was changed by hand (coordinates no longer match).
  final VoidCallback onEdited;

  /// Shows a green tick when the current text came from a suggestion.
  final bool picked;
  final AddressSearch? search;

  @override
  State<AddressSearchField> createState() => _AddressSearchFieldState();
}

class _AddressSearchFieldState extends State<AddressSearchField> {
  Timer? _debounce;
  List<AddressSuggestion> _results = const [];
  bool _loading = false;
  int _query = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _changed(String text) {
    widget.onEdited();
    _debounce?.cancel();
    if (text.trim().length < 3) {
      setState(() => _results = const []);
      return;
    }
    // Nominatim allows one request per second: wait until the user pauses typing.
    _debounce = Timer(const Duration(milliseconds: 700), () => _run(text));
  }

  Future<void> _run(String text) async {
    final id = ++_query;
    setState(() => _loading = true);
    final found = await (widget.search ?? GeoService.instance.search)(text);
    if (!mounted || id != _query) return; // a newer search started
    setState(() {
      _results = found;
      _loading = false;
    });
  }

  void _pick(AddressSuggestion s) {
    widget.controller.text = s.label;
    widget.onPicked(s);
    FocusScope.of(context).unfocus();
    setState(() => _results = const []);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: widget.controller,
        onChanged: _changed,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: Icon(widget.icon),
          suffixIcon: _loading
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : widget.picked
                  ? const Icon(Icons.check_circle, color: AppColors.successText)
                  : null,
        ),
      ),
      if (_results.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Material(
            color: Colors.transparent,
            child: Column(children: [
              for (final r in _results)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_outlined, color: AppColors.orange),
                  title: Text(r.label),
                  onTap: () => _pick(r),
                ),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 10.5, color: AppColors.hint)),
              ),
            ]),
          ),
        ),
    ]);
  }
}
