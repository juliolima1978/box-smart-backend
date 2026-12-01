import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_portal_screen.dart';
import 'login_admin_screen.dart';
import 'fila_pedidos_separador_screen.dart';
import 'theme/admin_theme.dart';

Map<String, dynamic> _extrairPayloadJwt(String token) {
  try {
    final partes = token.split('.');
    if (partes.length != 3) return {};
    String payload = partes[1].replaceAll('-', '+').replaceAll('_', '/');
    switch (payload.length % 4) {
      case 2:
        payload += '==';
        break;
      case 3:
        payload += '=';
        break;
    }
    final decoded = utf8.decode(base64Decode(payload));
    final map = jsonDecode(decoded);
    if (map is Map<String, dynamic>) return map;
  } catch (_) {}
  return {};
}

bool _tokenExpirado(Map<String, dynamic> jwt) {
  final exp = jwt['exp'];
  if (exp is num) {
    final expDate = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return DateTime.now().isAfter(expDate);
  }
  return false;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();

  // Permite forçar logout abrindo a URL com ?login=1
  final bool forcarLogin =
      kIsWeb && Uri.base.queryParameters['login'] == '1';

  if (forcarLogin) {
    await prefs.remove('auth_token');
    await prefs.remove('token');
    await prefs.remove('user_perfil');
    await prefs.remove('perfil');
    await prefs.remove('user_nome');
    await prefs.remove('nome_separador');
  }

  String? tokenSalvo =
      prefs.getString('auth_token') ?? prefs.getString('token');
  String nomeSalvo =
  (prefs.getString('user_nome') ?? prefs.getString('nome_separador') ?? '')
      .trim();
  String perfilSalvo =
  (prefs.getString('user_perfil') ?? prefs.getString('perfil') ?? '')
      .trim()
      .toLowerCase();

  if (tokenSalvo != null && tokenSalvo.isNotEmpty) {
    final jwt = _extrairPayloadJwt(tokenSalvo);

    // Se o token JWT já venceu, limpa a sessão antiga e manda pro login
    if (_tokenExpirado(jwt)) {
      await prefs.remove('auth_token');
      await prefs.remove('token');
      await prefs.remove('user_perfil');
      await prefs.remove('perfil');
      tokenSalvo = null;
    } else {
      if (perfilSalvo.isEmpty) {
        perfilSalvo = (jwt['perfil'] ?? jwt['role'] ?? jwt['cargo'] ?? 'admin')
            .toString()
            .trim()
            .toLowerCase();
        await prefs.setString('user_perfil', perfilSalvo);
      }
      if (nomeSalvo.isEmpty) {
        nomeSalvo = (jwt['nome'] ?? jwt['name'] ?? 'Administrador')
            .toString()
            .trim();
        await prefs.setString('user_nome', nomeSalvo);
      }
    }
  }

  const String baseUrl = 'https://box-smart-backend.onrender.com';

  runApp(
    BoxSmartPortalApp(
      tokenSalvo: tokenSalvo,
      nomeSalvo: nomeSalvo.isNotEmpty ? nomeSalvo : 'Administrador',
      perfilSalvo: perfilSalvo,
      baseUrl: baseUrl,
    ),
  );
}

class AppColors {
  static const Color primaria = Color(0xFF2E7D32);
  static const Color primariaClara = Color(0xFF81C784);
  static const Color primariaMuitoClara = Color(0xFFE8F5E9);
  static const Color destaque = Color(0xFFda251c);
  static const Color fundo = Color(0xFFFFFFFF);
  static const Color textoPrincipal = Color(0xFF212121);
  static const Color textoSecundario = Color(0xFF757575);
}

class BoxSmartPortalApp extends StatelessWidget {
  final String? tokenSalvo;
  final String nomeSalvo;
  final String perfilSalvo;
  final String baseUrl;

  const BoxSmartPortalApp({
    super.key,
    this.tokenSalvo,
    required this.nomeSalvo,
    required this.perfilSalvo,
    required this.baseUrl,
  });

  @override
  Widget build(BuildContext context) {
    final bool jaEstaLogado = tokenSalvo != null && tokenSalvo!.isNotEmpty;

    Widget telaInicial;
    if (!jaEstaLogado) {
      telaInicial = LoginAdminScreen(baseUrl: baseUrl);
    } else if (perfilSalvo == 'separador') {
      telaInicial = FilaPedidosSeparadorScreen(
        baseUrl: baseUrl,
        token: tokenSalvo!,
        nomeSeparador: nomeSalvo,
      );
    } else {
      telaInicial = AdminPortalScreen(
        baseUrl: baseUrl,
        token: tokenSalvo!,
        nomeUsuario: nomeSalvo,
      );
    }

    return MaterialApp(
      title: 'Box Smart - Portal Gestão',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E3A8A),
      ),
      home: telaInicial,
    );
  }
}
