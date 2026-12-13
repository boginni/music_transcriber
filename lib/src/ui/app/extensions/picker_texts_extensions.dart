import 'package:feature_custom_file_picker/feature_custom_file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:media_playback_components/media_playback_components.dart';

extension PickerTextsExtensions on BuildContext {
  MediaPreviewTextsEntity get mediaPreviewTexts => MediaPreviewTextsEntity(
    play: l10n.play_a_preview,
    pause: l10n.pause,
    couldNotPlay: l10n.could_not_play_this_file,
  );

  FilePickerTextsEntity get filePickerTexts => FilePickerTextsEntity(
    places: {
      FilePlaceKindEnum.home: l10n.home_folder,
      FilePlaceKindEnum.desktop: l10n.desktop,
      FilePlaceKindEnum.documents: l10n.documents,
      FilePlaceKindEnum.downloads: l10n.downloads,
      FilePlaceKindEnum.music: l10n.music,
      FilePlaceKindEnum.pictures: l10n.pictures,
      FilePlaceKindEnum.videos: l10n.videos,
    },
    open: l10n.open,
    save: l10n.save,
    selectFolder: l10n.select_folder,
    cancel: l10n.cancel,
    search: l10n.search_this_folder,
    up: l10n.up_one_folder,
    hiddenFiles: l10n.show_hidden_files,
    newFolder: l10n.new_folder,
    folderName: l10n.folder_name,
    create: l10n.create,
    couldNotCreateFolder: l10n.could_not_create_the_folder,
    fileName: l10n.file_name,
    replace: l10n.replace,
    alreadyExists: l10n.x_already_exists,
    empty: l10n.nothing_to_pick_here,
    couldNotOpenFolder: l10n.could_not_open_this_folder,
    retry: l10n.try_again,
  );
}
