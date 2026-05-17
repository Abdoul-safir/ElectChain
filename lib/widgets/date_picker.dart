import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// A read-only text field that opens a date+time picker on tap.
/// `controller.text` is set to an ISO 8601 string when a date is selected.
class VoteDate extends StatefulWidget {
  final String  title;
  final String? hint;
  final IconData? prefixIcon;
  final TextEditingController controller;
  final DateTime? earliest;

  const VoteDate({
    super.key,
    required this.title,
    required this.controller,
    this.hint,
    this.prefixIcon,
    this.earliest,
  });

  @override
  State<VoteDate> createState() => _VoteDateState();
}

class _VoteDateState extends State<VoteDate> {
  static final DateFormat _displayFormat = DateFormat('yyyy-MM-dd HH:mm');

  Future<void> _pick() async {
    final now = DateTime.now();
    final initial = widget.controller.text.isEmpty
        ? now
        : (DateTime.tryParse(widget.controller.text) ?? now);

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: widget.earliest ?? DateTime(now.year - 1),
      lastDate:  DateTime(now.year + 5),
      helpText: widget.title,
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;

    final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    widget.controller.text = combined.toIso8601String();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final raw = widget.controller.text;
    final display = raw.isEmpty
        ? (widget.hint ?? widget.title)
        : _displayFormat.format(DateTime.parse(raw));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: InkWell(
        onTap: _pick,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: widget.title,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(widget.prefixIcon, color: Colors.indigo[400]),
          ),
          child: Text(
            display,
            style: TextStyle(
              fontSize: 16,
              color: raw.isEmpty ? Colors.black54 : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
