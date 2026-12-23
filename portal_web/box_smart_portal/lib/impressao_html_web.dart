// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

bool abrirHtmlImpressao(String htmlConteudo) {
  final blob = html.Blob([htmlConteudo], 'text/html');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank', 'width=420,height=650');
  return true;
}