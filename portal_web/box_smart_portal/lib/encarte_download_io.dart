import 'dart:io';
import 'dart:typed_data';

Future<String> salvarPngEncarte(Uint8List bytes, String filename) async {
  final userProfile = Platform.environment['USERPROFILE'];
  final home = Platform.environment['HOME'];
  Directory dir;
  if (userProfile != null && Directory('$userProfile\\Downloads').existsSync()) {
    dir = Directory('$userProfile\\Downloads');
  } else if (home != null && Directory('$home/Downloads').existsSync()) {
    dir = Directory('$home/Downloads');
  } else {
    dir = Directory.systemTemp;
  }
  final sep = Platform.pathSeparator;
  final file = File('${dir.path}$sep$filename');
  await file.writeAsBytes(bytes, flush: true);
  return 'Imagem salva em: ${file.path}';
}