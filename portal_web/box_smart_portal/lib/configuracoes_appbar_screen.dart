import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class ConfiguracoesAppBarScreen extends StatefulWidget {
  final String token;
  final String baseUrl;

  const ConfiguracoesAppBarScreen({
    super.key,
    required this.token,
    required this.baseUrl,
  });

  @override
  State<ConfiguracoesAppBarScreen> createState() =>
      _ConfiguracoesAppBarScreenState();
}

class _ConfiguracoesAppBarScreenState extends State<ConfiguracoesAppBarScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _corFundoController = TextEditingController();
  final TextEditingController _corIconesController = TextEditingController();
  final TextEditingController _tituloController = TextEditingController();
  final TextEditingController _logoUrlController = TextEditingController();

  bool _exibirLogo = false;
  bool _carregando = true;
  bool _salvando = false;

  // Paleta rápida para facilitar a escolha no painel
  final List<String> _paletaFundo = [
    '#2E7D32', // Verde Tescarollo
    '#81C784', // Verde Claro
    '#0F172A', // Azul Escuro / Slate
    '#1E3A8A', // Azul Marinho
    '#DA251C', // Vermelho Destaque
    '#FFFFFF', // Branco
  ];

  final List<String> _paletaIcones = [
    '#FFFFFF', // Branco
    '#0F172A', // Escuro
    '#2E7D32', // Verde
    '#FACC15', // Amarelo Ouro
    '#DA251C', // Vermelho
  ];

  @override
  void initState() {
    super.initState();
    _carregarConfiguracoesAtuais();
  }

  @override
  void dispose() {
    _corFundoController.dispose();
    _corIconesController.dispose();
    _tituloController.dispose();
    _logoUrlController.dispose();
    super.dispose();
  }

  Color _parseHexColor(String hexString, Color fallback) {
    try {
      String hex = hexString.trim().replaceFirst('#', '');
      if (hex.length == 6) {
        return Color(int.parse('FF$hex', radix: 16));
      } else if (hex.length == 8) {
        return Color(int.parse(hex, radix: 16));
      }
    } catch (_) {}
    return fallback;
  }

  String? _validarHex(String? v) {
    if (v == null || v.trim().isEmpty) return 'Campo obrigatório';
    final hex = v.trim().replaceFirst('#', '');
    final regex = RegExp(r'^[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$');
    if (!regex.hasMatch(hex)) {
      return 'Use formato hexadecimal válido (Ex: #2E7D32)';
    }
    return null;
  }

  Future<void> _carregarConfiguracoesAtuais() async {
    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/api/configuracoes-app'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200 && mounted) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        setState(() {
          _corFundoController.text = data['appbar_cor_fundo'] ?? '#2E7D32';
          _corIconesController.text = data['appbar_cor_icones'] ?? '#FFFFFF';
          _tituloController.text = data['appbar_titulo_texto'] ?? 'Box Smart';
          _exibirLogo = data['appbar_exibir_logo'] ?? false;
          _logoUrlController.text = data['appbar_logo_url'] ?? '';
          _carregando = false;
        });
      } else if (mounted) {
        setState(() => _carregando = false);
      }
    } catch (e) {
      debugPrint('Erro ao carregar configurações: $e');
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _salvarConfiguracoes() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _salvando = true);

    String normalizarHex(String raw) {
      final clean = raw.trim().toUpperCase();
      return clean.startsWith('#') ? clean : '#$clean';
    }

    try {
      final response = await http.put(
        Uri.parse('${widget.baseUrl}/api/admin/configuracoes-app'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: json.encode({
          "appbar_cor_fundo": normalizarHex(_corFundoController.text),
          "appbar_cor_icones": normalizarHex(_corIconesController.text),
          "appbar_titulo_texto": _tituloController.text.trim(),
          "appbar_exibir_logo": _exibirLogo,
          "appbar_logo_url": _logoUrlController.text.trim(),
        }),
      );

      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Configurações da AppBar atualizadas com sucesso! 🎉'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception('Erro ${response.statusCode} ao salvar no servidor.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao salvar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Widget _buildSeletorRapido({
    required List<String> cores,
    required TextEditingController controller,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: cores.map((hex) {
          final cor = _parseHexColor(hex, Colors.grey);
          final selecionada =
              controller.text.trim().toUpperCase() == hex.toUpperCase();
          return InkWell(
            onTap: () {
              setState(() {
                controller.text = hex;
              });
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: cor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selecionada ? Colors.blueAccent : Colors.grey.shade400,
                  width: selecionada ? 3 : 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 3,
                  ),
                ],
              ),
              child: selecionada
                  ? Icon(
                Icons.check,
                size: 16,
                color: cor.computeLuminance() > 0.5
                    ? Colors.black
                    : Colors.white,
              )
                  : null,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPreviewAppBar() {
    final corFundo = _parseHexColor(
      _corFundoController.text,
      const Color(0xFF2E7D32),
    );
    final corIcones = _parseHexColor(_corIconesController.text, Colors.white);
    final titulo = _tituloController.text.trim().isNotEmpty
        ? _tituloController.text.trim()
        : 'Box Smart';
    final logoUrl = _logoUrlController.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pré-visualização no Aplicativo',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: corFundo,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(16),
              bottom: Radius.circular(24),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.account_circle_outlined, color: corIcones),
                      const SizedBox(width: 12),
                      Icon(Icons.shopping_bag_outlined, color: corIcones),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: (_exibirLogo && logoUrl.startsWith('http'))
                          ? Image.network(
                        logoUrl,
                        height: 42,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Text(
                          titulo,
                          style: TextStyle(
                            color: corIcones,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      )
                          : Text(
                        titulo,
                        style: TextStyle(
                          color: corIcones,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Icon(Icons.favorite_border_rounded, color: corIcones),
                      const SizedBox(width: 12),
                      Icon(Icons.notifications_none_rounded, color: corIcones),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 18, color: Colors.grey.shade500),
                    const SizedBox(width: 8),
                    Text(
                      'O que você procura hoje?',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final corFundoAtual = _parseHexColor(_corFundoController.text, Colors.green);
    final corIconesAtual = _parseHexColor(
      _corIconesController.text,
      Colors.white,
    );

    final bool isMobileLayout = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      appBar: isMobileLayout ? null : AppBar(
        title: const Text('Personalizar AppBar do Aplicativo'),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: EdgeInsets.all(isMobileLayout ? 12.0 : 24.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aparência da Barra Superior (AppBar)',
                    style: TextStyle(
                      fontSize: isMobileLayout ? 17 : 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Essas alterações refletem automaticamente no aplicativo dos clientes.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const Divider(height: 28),

                  // Pré-visualização ao vivo
                  _buildPreviewAppBar(),
                  const SizedBox(height: 24),

                  // Título da AppBar
                  TextFormField(
                    controller: _tituloController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Título da AppBar',
                      border: OutlineInputBorder(),
                      hintText: 'Ex: Box Smart',
                    ),
                    validator: (v) =>
                    v!.trim().isEmpty ? 'Campo obrigatório' : null,
                  ),
                  const SizedBox(height: 16),

                  // Cor de Fundo
                  TextFormField(
                    controller: _corFundoController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Cor de Fundo (Hexadecimal)',
                      border: const OutlineInputBorder(),
                      hintText: 'Ex: #2E7D32',
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(10),
                        child: CircleAvatar(
                          backgroundColor: corFundoAtual,
                          radius: 10,
                        ),
                      ),
                    ),
                    validator: _validarHex,
                  ),
                  _buildSeletorRapido(
                    cores: _paletaFundo,
                    controller: _corFundoController,
                  ),
                  const SizedBox(height: 18),

                  // Cor dos Ícones/Textos
                  TextFormField(
                    controller: _corIconesController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Cor dos Ícones e Textos (Hexadecimal)',
                      border: const OutlineInputBorder(),
                      hintText: 'Ex: #FFFFFF',
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(10),
                        child: CircleAvatar(
                          backgroundColor: corIconesAtual,
                          radius: 10,
                        ),
                      ),
                    ),
                    validator: _validarHex,
                  ),
                  _buildSeletorRapido(
                    cores: _paletaIcones,
                    controller: _corIconesController,
                  ),
                  const SizedBox(height: 18),

                  // Switch para exibir logo
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Exibir imagem de Logo em vez do Título de Texto',
                    ),
                    value: _exibirLogo,
                    onChanged: (val) => setState(() => _exibirLogo = val),
                  ),
                  const SizedBox(height: 12),

                  // URL da Logo (se o switch estiver ativo)
                  if (_exibirLogo) ...[
                    TextFormField(
                      controller: _logoUrlController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'URL da Logo',
                        border: OutlineInputBorder(),
                        hintText: 'https://seusite.com/logo.png',
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const SizedBox(height: 20),

                  // Botão de Salvar
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _salvando ? null : _salvarConfiguracoes,
                      child: _salvando
                          ? const CircularProgressIndicator(
                        color: Colors.white,
                      )
                          : const Text(
                        'Salvar Configurações',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}