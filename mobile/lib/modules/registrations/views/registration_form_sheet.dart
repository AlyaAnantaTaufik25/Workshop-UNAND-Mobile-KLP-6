import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../core/data/participant_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/workshop_widgets.dart';

/// Sama dengan batas backend (formPendaftaran.util.js: MAKS_BERKAS 5 MB)
const maxAnswerFileBytes = 5 * 1024 * 1024;

const _mimeOf = {
  'pdf': ['application/pdf'],
  'jpg': ['image/jpeg'],
  'png': ['image/png'],
};

/// Galat validasi per pertanyaan `{questionId: pesan}` (kosong = valid).
/// [savedFiles] = id pertanyaan berkas yang sudah tersimpan di server.
Map<String, String> validateAnswers(
    List<RegistrationQuestion> form, Map<String, Object?> values,
    {Set<String> savedFiles = const {}}) {
  final errors = <String, String>{};
  for (final q in form) {
    final v = values[q.id];
    if (q.isFile) {
      if (v is AnswerFile) {
        final allowed = q.accept.expand((t) => _mimeOf[t] ?? const []);
        if (!allowed.contains(v.mimeType)) {
          errors[q.id] =
              'Berkas harus ${q.accept.map((t) => t.toUpperCase()).join('/')}';
        } else if (v.bytes.length > maxAnswerFileBytes) {
          errors[q.id] = 'Ukuran berkas maksimal 5 MB';
        }
      } else if (q.required && !savedFiles.contains(q.id)) {
        errors[q.id] = 'Wajib diunggah';
      }
      continue;
    }
    final empty = v == null ||
        (v is String && v.trim().isEmpty) ||
        (v is List && v.isEmpty);
    if (q.required && empty) {
      errors[q.id] = 'Wajib diisi';
    } else if (q.type == 'angka' &&
        !empty &&
        num.tryParse(v.toString().trim()) == null) {
      errors[q.id] = 'Harus berupa angka';
    }
  }
  return errors;
}

/// Nilai form → payload API (berkas menjadi data URL base64).
Map<String, dynamic> encodeAnswers(
    List<RegistrationQuestion> form, Map<String, Object?> values) {
  final out = <String, dynamic>{};
  for (final q in form) {
    final v = values[q.id];
    if (v == null) continue;
    if (v is AnswerFile) {
      out[q.id] = {
        'dataUrl': 'data:${v.mimeType};base64,${base64Encode(v.bytes)}',
        'nama': v.name,
      };
    } else if (v is List) {
      if (v.isNotEmpty) out[q.id] = v;
    } else if (v is String) {
      if (v.trim().isNotEmpty) out[q.id] = v.trim();
    }
  }
  return out;
}

/// Nilai awal dari jawaban tersimpan (mode lengkapi/ubah).
Map<String, Object?> initialValues(
    List<RegistrationQuestion> form, List<RegistrationAnswer> answers) {
  final values = <String, Object?>{};
  for (final q in form) {
    final a = answers.where((x) => x.questionId == q.id).firstOrNull;
    final value = a?.value;
    if (value == null || q.isFile) continue;
    values[q.id] = switch (q.type) {
      'centang' =>
        value.split(', ').where(q.options.contains).toList(growable: true),
      'ya-tidak' => value.toLowerCase(),
      _ => value,
    };
  }
  return values;
}

/// Lembar isian form pendaftaran. Mengembalikan payload jawaban siap kirim,
/// atau null bila dibatalkan.
Future<Map<String, dynamic>?> showRegistrationFormSheet(
  BuildContext context,
  Workshop workshop, {
  Registration? existing,
  String title = 'Formulir Pendaftaran',
  String submitLabel = 'Daftar',
  String? note,
}) =>
    showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xF7FFFFFF),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (_) => RegistrationFormSheet(
          workshop: workshop,
          existing: existing,
          title: title,
          submitLabel: submitLabel,
          note: note),
    );

class RegistrationFormSheet extends StatefulWidget {
  const RegistrationFormSheet(
      {super.key,
      required this.workshop,
      this.existing,
      required this.title,
      required this.submitLabel,
      this.note});
  final Workshop workshop;
  final Registration? existing;
  final String title, submitLabel;
  final String? note;

  @override
  State<RegistrationFormSheet> createState() => _RegistrationFormSheetState();
}

class _RegistrationFormSheetState extends State<RegistrationFormSheet> {
  late final List<RegistrationQuestion> form = widget.workshop.registrationForm;
  late final Map<String, Object?> values =
      initialValues(form, widget.existing?.answers ?? const []);
  late final Map<String, String> savedFiles = {
    for (final a in widget.existing?.answers ?? const <RegistrationAnswer>[])
      if (a.fileName != null) a.questionId: a.fileName!
  };
  Map<String, String> errors = {};
  bool agreed = false;

  void _set(String id, Object? value) => setState(() {
        values[id] = value;
        if (errors.isNotEmpty) {
          errors = validateAnswers(form, values,
              savedFiles: savedFiles.keys.toSet());
        }
      });

  Future<void> _pickFile(RegistrationQuestion q) async {
    final extensions = [
      for (final t in q.accept) ...(t == 'jpg' ? ['jpg', 'jpeg'] : [t])
    ];
    final file = await openFile(acceptedTypeGroups: [
      XTypeGroup(
          label: q.accept.map((t) => t.toUpperCase()).join('/'),
          extensions: extensions,
          mimeTypes: [for (final t in q.accept) ...?_mimeOf[t]]),
    ]);
    if (file == null) return;
    if (await file.length() > maxAnswerFileBytes) {
      if (mounted) {
        showMessage(context, 'Ukuran berkas maksimal 5 MB.', error: true);
      }
      return;
    }
    final bytes = await file.readAsBytes();
    _set(q.id, AnswerFile(name: file.name, bytes: bytes));
  }

  void _submit() {
    final result =
        validateAnswers(form, values, savedFiles: savedFiles.keys.toSet());
    setState(() => errors = result);
    if (result.isNotEmpty) {
      showMessage(context, 'Lengkapi isian yang ditandai.', error: true);
      return;
    }
    Navigator.pop(context, encodeAnswers(form, values));
  }

  @override
  Widget build(BuildContext context) {
    final creating = widget.existing == null;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: .88,
        minChildSize: .5,
        maxChildSize: .95,
        builder: (context, controller) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
            child: Row(children: [
              Expanded(
                  child: Text(widget.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800))),
              IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20)),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              children: [
                Text(widget.workshop.title,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
                if (widget.note != null) ...[
                  const SizedBox(height: 6),
                  Text(widget.note!,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.muted)),
                ],
                const SizedBox(height: 14),
                for (final (i, q) in form.indexed) _question(i, q),
                if (creating) ...[
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    value: agreed,
                    onChanged: (v) => setState(() => agreed = v ?? false),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    title: const Text(
                        'Saya memastikan data sudah benar dan bersedia mengikuti kegiatan.',
                        style: TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(children: [
                Expanded(
                    child: AppButton('Batal',
                        secondary: true,
                        onPressed: () => Navigator.pop(context))),
                const SizedBox(width: 10),
                Expanded(
                    child: AppButton(widget.submitLabel,
                        onPressed: creating && !agreed ? null : _submit)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _question(int index, RegistrationQuestion q) {
    final error = errors[q.id];
    final value = values[q.id];
    return Container(
      key: ValueKey('q-${q.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: error != null ? AppColors.redBg : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: error != null ? const Color(0xFFF1A5A5) : AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: '${index + 1}. ',
                  style: const TextStyle(color: AppColors.muted)),
              TextSpan(text: q.label),
              if (q.required)
                const TextSpan(
                    text: ' *', style: TextStyle(color: AppColors.red))
              else
                const TextSpan(
                    text: ' (opsional)',
                    style: TextStyle(
                        color: AppColors.muted, fontWeight: FontWeight.w400)),
            ]),
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.heading)),
        if (q.hint != null) ...[
          const SizedBox(height: 2),
          Text(q.hint!,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
        ],
        const SizedBox(height: 8),
        _input(q, value),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error,
              style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.red,
                  fontWeight: FontWeight.w600)),
        ],
      ]),
    );
  }

  Widget _input(RegistrationQuestion q, Object? value) {
    switch (q.type) {
      case 'ya-tidak':
      case 'pilihan':
        final options = q.type == 'ya-tidak'
            ? const [('ya', 'Ya'), ('tidak', 'Tidak')]
            : [for (final o in q.options) (o, o)];
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (val, label) in options)
            ChoiceChip(
              label: Text(label),
              selected: value == val,
              onSelected: (_) => _set(q.id, val),
              selectedColor: AppColors.paleGreen,
              side: BorderSide(
                  color: value == val ? AppColors.green : AppColors.border),
            ),
        ]);
      case 'centang':
        final selected = value is List ? value.cast<String>() : <String>[];
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in q.options)
            FilterChip(
              label: Text(o),
              selected: selected.contains(o),
              onSelected: (on) => _set(
                  q.id,
                  on
                      ? [...selected, o]
                      : selected.where((x) => x != o).toList()),
              selectedColor: AppColors.paleGreen,
              checkmarkColor: AppColors.primary,
            ),
        ]);
      case 'berkas':
        final saved = savedFiles[q.id];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (value is AnswerFile || saved != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                const Icon(Icons.attach_file, size: 16, color: AppColors.green),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(
                        value is AnswerFile ? value.name : '$saved (tersimpan)',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5))),
                if (value is AnswerFile)
                  IconButton(
                      tooltip: 'Hapus berkas',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _set(q.id, null),
                      icon: const Icon(Icons.close,
                          size: 16, color: AppColors.red)),
              ]),
            ),
          OutlinedButton.icon(
            onPressed: () => _pickFile(q),
            icon: const Icon(Icons.upload_file, size: 18),
            label: Text(value is AnswerFile || saved != null
                ? 'Ganti berkas'
                : 'Pilih berkas'),
          ),
          const SizedBox(height: 4),
          Text('${q.accept.map((t) => t.toUpperCase()).join(', ')} · maks 5 MB',
              style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        ]);
      default:
        return TextFormField(
          initialValue: value is String ? value : null,
          onChanged: (v) => _set(q.id, v),
          maxLines: q.type == 'paragraf' ? 4 : 1,
          maxLength: q.type == 'paragraf' ? 2000 : 300,
          keyboardType: q.type == 'angka'
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: const InputDecoration(
              isDense: true, counterText: '', border: OutlineInputBorder()),
        );
    }
  }
}
