import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';

import '../../domain/dto/entities/picked_file_entity.dart';

class DeviceRuntimeDatasource {
  const DeviceRuntimeDatasource();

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
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: label, extensions: extensions),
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
