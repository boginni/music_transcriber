import 'dart:io';

import 'package:feature_file_picker/feature_file_picker.dart'
    hide PickedFileEntity;
import 'package:flutter/services.dart';

import '../../domain/dto/entities/picked_file_entity.dart';

class DeviceRuntimeDatasource {
  const DeviceRuntimeDatasource(this.picker);

  final FilePicker picker;

  Future<void> copyToClipboard(String text) async {
    await Clipboard.setData(
      ClipboardData(text: text),
    );
  }

  Future<String?> getClipboardData() async {
    final data = await Clipboard.getData('text/plain');

    return data?.text;
  }

  Future<PickedFileEntity?> pickFile({
    required String label,
    required List<String> extensions,
  }) async {
    final file = await picker.pickFile(
      types: [
        FileTypeGroupEntity(label: label, extensions: extensions),
      ],
    );

    if (file == null) {
      return null;
    }

    return PickedFileEntity(path: file.path, name: file.name);
  }

  Future<void> openExternally(String url) async {
    final opener = Platform.isMacOS
        ? 'open'
        : Platform.isWindows
        ? 'explorer'
        : 'xdg-open';

    await Process.run(opener, [url]);
  }
}
