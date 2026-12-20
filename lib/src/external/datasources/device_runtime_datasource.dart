import 'package:feature_file_picker/feature_file_picker.dart'
    hide PickedFileEntity;
import 'package:feature_url_opener/feature_url_opener.dart';
import 'package:flutter/services.dart';

import '../../domain/dto/entities/picked_file_entity.dart';
import '../../domain/failures/nothing_opens_url_failure.dart';

class DeviceRuntimeDatasource {
  const DeviceRuntimeDatasource(this.picker, this.urlOpener);

  final FilePicker picker;
  final UrlOpener urlOpener;

  Future<void> copyToClipboard(String text) async {
    await Clipboard.setData(
      ClipboardData(text: text),
    );
  }

  Future<String?> getClipboardData() async {
    final clipboard = await Clipboard.getData('text/plain');

    return clipboard?.text;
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
    final hasOpened = await urlOpener.open(Uri.parse(url));

    if (hasOpened == false) {
      throw NothingOpensUrlFailure(url, StackTrace.current);
    }
  }
}
