import 'file_picker.dart';

Future<PickedFile?> pickVideoFile() => pickImageFile();

Future<PickedFile?> pickImageFile() =>
    throw UnsupportedError('The file picker is only available on web.');
