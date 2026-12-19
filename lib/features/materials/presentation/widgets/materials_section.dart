import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';
import 'package:classtrack/features/materials/presentation/viewmodels/materials_view_model.dart';

/// Lectures of a class. The teacher ([canEdit]) also adds and deletes them.
class MaterialsSection extends StatelessWidget {
  const MaterialsSection({super.key, required this.classId, this.canEdit = false});

  final String classId;
  final bool canEdit;

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => sl<MaterialsViewModel>()..init(classId),
        child: _MaterialsView(canEdit: canEdit),
      );
}

class _MaterialsView extends StatelessWidget {
  const _MaterialsView({required this.canEdit});

  final bool canEdit;

  Future<void> _do(BuildContext context, Future<String?> action) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await action;
    if (message != null) {
      messenger.showSnackBar(
        SnackBar(backgroundColor: AppColors.card, content: Text(message)),
      );
    }
  }

  Future<void> _addLink(BuildContext context) async {
    final vm = context.read<MaterialsViewModel>();
    final link = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _LinkDialog(),
    );
    if (link != null && context.mounted) await _do(context, vm.addLink(link.$1, link.$2));
  }

  Future<void> _delete(BuildContext context, LectureMaterial m) async {
    final vm = context.read<MaterialsViewModel>();
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Delete this lecture?'),
        content: Text('"${m.title}" will be removed for all students.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (yes == true && context.mounted) await _do(context, vm.delete(m));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MaterialsViewModel, MaterialsState>(
      builder: (context, state) {
        final vm = context.read<MaterialsViewModel>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (canEdit) ...[
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: state.busy ? null : () => _do(context, vm.uploadFile()),
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Upload file'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.muted,
                        side: const BorderSide(color: AppColors.primaryDark),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: state.busy ? null : () => _addLink(context),
                      icon: const Icon(Icons.link),
                      label: const Text('Add link'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Files up to ${AppConstants.maxFileMegabytes} MB. For larger files or videos, add a link.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 10),
            ],
            if (state.upload != null) ...[
              Text('Uploading ${(state.upload! * 100).round()}%'),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: state.upload == 0 ? null : state.upload),
              const SizedBox(height: 12),
            ],
            if (state.error != null)
              Row(
                children: [
                  Expanded(
                    child: Text(state.error!, style: const TextStyle(color: AppColors.danger)),
                  ),
                  TextButton(onPressed: vm.retry, child: const Text('Try again')),
                ],
              )
            else if (state.loading)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.items.isEmpty)
              Text(
                canEdit ? 'No lectures yet. Add the first one.' : 'No lectures yet.',
                style: const TextStyle(color: AppColors.muted),
              ),
            for (final m in state.items)
              _MaterialTile(
                material: m,
                busy: state.busyId == m.id,
                onOpen: state.busy ? null : () => _do(context, vm.open(m)),
                onDelete: canEdit && !state.busy ? () => _delete(context, m) : null,
              ),
          ],
        );
      },
    );
  }
}

class _MaterialTile extends StatelessWidget {
  const _MaterialTile({
    required this.material,
    required this.busy,
    required this.onOpen,
    required this.onDelete,
  });

  final LectureMaterial material;
  final bool busy;
  final VoidCallback? onOpen;
  final VoidCallback? onDelete;

  static final _date = DateFormat('d MMM');

  @override
  Widget build(BuildContext context) {
    final m = material;
    final ext = m.fileName.split('.').last.toLowerCase();
    final icon = m.isLink
        ? Icons.link
        : switch (ext) {
            'pdf' => Icons.picture_as_pdf_outlined,
            'ppt' || 'pptx' => Icons.slideshow_outlined,
            'png' || 'jpg' || 'jpeg' => Icons.image_outlined,
            _ => Icons.description_outlined,
          };
    final details = [
      if (m.createdAt != null) _date.format(m.createdAt!),
      if (m.isLink)
        Uri.tryParse(m.url!)?.host ?? 'Link'
      else
        '${ext.toUpperCase()} · ${m.sizeLabel}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(
              children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        details,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete lecture',
                    icon: const Icon(Icons.delete_outline, color: AppColors.muted),
                    onPressed: onDelete,
                  ),
                SizedBox.square(
                  dimension: 36,
                  child: busy
                      ? const Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(m.isLink ? Icons.open_in_new : Icons.download,
                          color: AppColors.success),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkDialog extends StatefulWidget {
  const _LinkDialog();

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  final _title = TextEditingController();
  final _url = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  void _add() {
    if (LectureMaterial.normalizeUrl(_url.text) == null) {
      setState(() => _error = 'Enter a full link');
      return;
    }
    Navigator.pop(context, (_title.text, _url.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.bg,
      title: const Text('Add a lecture link'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('link-title'),
              controller: _title,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Title', counterText: ''),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('link-url'),
              controller: _url,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: 'Link', errorText: _error),
              onSubmitted: (_) => _add(),
            ),
            const SizedBox(height: 8),
            const Text(
              'On Google Drive, share it as "Anyone with the link" first.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: _add, child: const Text('Add')),
      ],
    );
  }
}
