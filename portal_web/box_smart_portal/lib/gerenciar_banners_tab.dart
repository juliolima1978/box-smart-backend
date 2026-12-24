import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class GerenciarBannersTab extends StatefulWidget {
  final String baseUrl;
  final String token;

  const GerenciarBannersTab({
    super.key,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<GerenciarBannersTab> createState() => _GerenciarBannersTabState();
}

class _GerenciarBannersTabState extends State<GerenciarBannersTab> {
  List<dynamic> _banners = [];
  bool _isLoading = true;
  bool _mostrarFiltros = true; // 👁️ Estado para alternar a visibilidade do topo

  final TextEditingController _buscaController = TextEditingController();
  String _termoBusca = '';

  // 🌟 Filtro por Tipo de Banner (null = "Todos")
  String? _tipoFiltro;

  // 🌐 Filtro por Canal de Exibição (null = "Todos", 'ambos', 'site', 'app')
  String? _canalFiltro;

  @override
  void initState() {
    super.initState();
    _carregarBanners();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  Future<void> _carregarBanners() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/banners/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _banners = jsonDecode(response.body) ?? [];
          _isLoading = false;
        });
      } else {
        _mostrarErro('Erro ao carregar banners: ${response.statusCode}');
      }
    } catch (e) {
      _mostrarErro('Erro de conexão: $e');
    }
  }

  Future<void> _deletarBanner(int id, String titulo) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Excluir Banner'),
          ],
        ),
        content: Text('Tem certeza que deseja remover o banner "$titulo" do carrossel?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      final response = await http.delete(
        Uri.parse('${widget.baseUrl}/admin/banners/$id'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        _mostrarSucesso('Banner "$titulo" excluído com sucesso!');
        _carregarBanners();
      } else {
        _mostrarErro('Erro ao excluir: ${response.body}');
      }
    } catch (e) {
      _mostrarErro('Erro de conexão: $e');
    }
  }

  void _exibirFormularioBanner([Map<String, dynamic>? bannerExistente]) {
    final bool isEdicao = bannerExistente != null;
    final tituloCtrl = TextEditingController(text: bannerExistente?['titulo'] ?? '');
    final imagemUrlCtrl = TextEditingController(text: bannerExistente?['imagem_url'] ?? '');
    final acaoValorCtrl = TextEditingController(text: bannerExistente?['acao_valor'] ?? '');
    final ordemCtrl = TextEditingController(text: bannerExistente?['ordem']?.toString() ?? '0');

    String tipoSelecionado = bannerExistente?['tipo'] ?? 'principal';
    String canalSelecionado = ['ambos', 'site', 'app'].contains(bannerExistente?['canal'])
        ? bannerExistente!['canal']
        : 'ambos';
    String? acaoTipoSelecionado = bannerExistente?['acao_tipo'];
    bool ativo = bannerExistente?['ativo'] ?? true;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(
                isEdicao ? 'Editar Banner' : 'Novo Banner para a Home',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              content: SizedBox(
                width: 540,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: tituloCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Título do Banner *',
                          hintText: 'Ex: Ofertas Especiais de Fim de Semana',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.title_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: imagemUrlCtrl,
                        decoration: InputDecoration(
                          labelText: canalSelecionado == 'site'
                              ? 'URL da Imagem Widescreen (Proporção 3:1) *'
                              : 'URL da Imagem (Proporção 16:9) *',
                          hintText: 'https://exemplo.com/banner.jpg',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.image_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: canalSelecionado,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Canal de Exibição *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.devices_rounded),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'ambos',
                            child: Text('App Mobile e Site Web (Ambos)', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'site',
                            child: Text('Somente Site Web (Desktop / Widescreen)', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'app',
                            child: Text('Somente App Mobile (Celular)', overflow: TextOverflow.ellipsis),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) setStateModal(() => canalSelecionado = val);
                        },
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: tipoSelecionado,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Tipo de Banner *',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.view_carousel_outlined),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'principal',
                                  child: Text('Principal (Topo)', overflow: TextOverflow.ellipsis),
                                ),
                                DropdownMenuItem(
                                  value: 'secundario',
                                  child: Text('Secundário (Meio)', overflow: TextOverflow.ellipsis),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) setStateModal(() => tipoSelecionado = val);
                              },
                            ),
                          ),
                          if (tipoSelecionado == 'secundario') ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: ordemCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Posição na Home (Ordem)',
                                  hintText: 'Ex: 2 ou 3',
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.format_list_numbered_rounded),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String?>(
                        value: acaoTipoSelecionado,
                        decoration: const InputDecoration(
                          labelText: 'Comportamento ao Clicar',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.touch_app_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(value: null, child: Text('Meramente Informativo (Sem Ação)')),
                          DropdownMenuItem(value: 'categoria', child: Text('Abrir Categoria Específica')),
                          DropdownMenuItem(value: 'clube_prime', child: Text('Abrir Clube Box Prime')),
                        ],
                        onChanged: (val) {
                          setStateModal(() {
                            acaoTipoSelecionado = val;
                            if (val != 'categoria') {
                              acaoValorCtrl.clear();
                            }
                          });
                        },
                      ),
                      if (acaoTipoSelecionado == 'categoria') ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: acaoValorCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nome Exato da Categoria *',
                            hintText: 'Ex: Bebidas, Hortifrúti, Limpeza',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SwitchListTile(
                        activeColor: const Color(0xFF1E3A8A),
                        title: const Text('Banner Ativo', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                        subtitle: const Text('Exibir imediatamente nos canais selecionados.'),
                        value: ativo,
                        onChanged: (val) => setStateModal(() => ativo = val),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    if (tituloCtrl.text.trim().isEmpty || imagemUrlCtrl.text.trim().isEmpty) {
                      _mostrarErro('Preencha o título e a URL da imagem.');
                      return;
                    }

                    if (acaoTipoSelecionado == 'categoria' && acaoValorCtrl.text.trim().isEmpty) {
                      _mostrarErro('Informe o nome da categoria para a ação.');
                      return;
                    }

                    final payload = {
                      "titulo": tituloCtrl.text.trim(),
                      "imagem_url": imagemUrlCtrl.text.trim(),
                      "tipo": tipoSelecionado,
                      "canal": canalSelecionado,
                      "ordem": int.tryParse(ordemCtrl.text.trim()) ?? 0,
                      "ativo": ativo,
                      "acao_tipo": acaoTipoSelecionado,
                      "acao_valor": acaoTipoSelecionado == 'categoria' ? acaoValorCtrl.text.trim() : null,
                    };

                    try {
                      final url = isEdicao
                          ? '${widget.baseUrl}/admin/banners/${bannerExistente['id']}'
                          : '${widget.baseUrl}/admin/banners/';

                      final response = isEdicao
                          ? await http.put(Uri.parse(url), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'}, body: jsonEncode(payload))
                          : await http.post(Uri.parse(url), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'}, body: jsonEncode(payload));

                      if (response.statusCode == 200 || response.statusCode == 201) {
                        if (!mounted) return;
                        Navigator.pop(context);
                        _mostrarSucesso(isEdicao ? 'Banner atualizado com sucesso!' : 'Banner criado com sucesso!');
                        _carregarBanners();
                      } else {
                        _mostrarErro('Erro ${response.statusCode}: ${response.body}');
                      }
                    } catch (e) {
                      _mostrarErro('Erro de conexão: $e');
                    }
                  },
                  child: const Text('Salvar Banner', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _mostrarErro(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensagem), backgroundColor: const Color(0xFFB91C1C)));
  }

  void _mostrarSucesso(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensagem), backgroundColor: const Color(0xFF10B981)));
  }

  int get _totalBanners => _banners.length;
  int get _totalPrincipais => _banners.where((b) => (b['tipo'] ?? 'principal') == 'principal').length;
  int get _totalSecundarios => _banners.where((b) => b['tipo'] == 'secundario').length;
  int get _totalAtivos => _banners.where((b) => (b['ativo'] ?? true) == true).length;

  @override
  Widget build(BuildContext context) {
    final bannersFiltrados = _banners.where((b) {
      bool atendeBusca = true;
      if (_termoBusca.isNotEmpty) {
        String titulo = (b['titulo'] ?? '').toString().toLowerCase();
        atendeBusca = titulo.contains(_termoBusca.toLowerCase());
      }

      bool atendeTipo = true;
      if (_tipoFiltro != null) {
        atendeTipo = (b['tipo'] ?? 'principal') == _tipoFiltro;
      }

      bool atendeCanal = true;
      if (_canalFiltro != null) {
        String canalBanner = (b['canal'] ?? 'ambos').toString();
        atendeCanal = canalBanner == _canalFiltro;
      }

      return atendeBusca && atendeTipo && atendeCanal;
    }).toList();

    final bool isMobile = MediaQuery.sizeOf(context).width < 700;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12.0 : 20.0,
        vertical: isMobile ? 10.0 : 16.0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 👁️ PAINEL SUPERIOR COLAPSÁVEL (Cabeçalho, KPIs e Filtros)
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: _mostrarFiltros ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. CABEÇALHO 100% RESPONSIVO
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gestão de Banners',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A), letterSpacing: -0.4),
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Cadastre e gerencie os banners promocionais exibidos no aplicativo e no site.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            _mostrarFiltros ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                            color: const Color(0xFF334155),
                          ),
                          tooltip: _mostrarFiltros ? 'Ocultar Cabeçalho/Filtros' : 'Mostrar Cabeçalho/Filtros',
                          onPressed: () {
                            setState(() {
                              _mostrarFiltros = !_mostrarFiltros;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                          onPressed: () => _exibirFormularioBanner(),
                          icon: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                          label: const Text('Novo Banner', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. CARDS KPIs
                _buildKpiGrid(),
                const SizedBox(height: 14),

                // 3. BARRA DE FERRAMENTAS E FILTROS
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _buscaController,
                              decoration: InputDecoration(
                                hintText: 'Buscar banner por título...',
                                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                                prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B)),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5)),
                              ),
                              onChanged: (valor) {
                                setState(() => _termoBusca = valor.trim());
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF334155)),
                            onPressed: _carregarBanners,
                            tooltip: 'Atualizar Banners',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Filtros de Tipo e Canal
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildChipFiltro(
                              label: 'Todos os Tipos',
                              selecionado: _tipoFiltro == null,
                              onSelected: () => setState(() => _tipoFiltro = null),
                            ),
                            const SizedBox(width: 8),
                            _buildChipFiltro(
                              label: 'Principais (Topo)',
                              selecionado: _tipoFiltro == 'principal',
                              onSelected: () => setState(() => _tipoFiltro = _tipoFiltro == 'principal' ? null : 'principal'),
                            ),
                            const SizedBox(width: 8),
                            _buildChipFiltro(
                              label: 'Secundários',
                              selecionado: _tipoFiltro == 'secundario',
                              onSelected: () => setState(() => _tipoFiltro = _tipoFiltro == 'secundario' ? null : 'secundario'),
                            ),
                            Container(
                              height: 22,
                              width: 1,
                              margin: const EdgeInsets.symmetric(horizontal: 12),
                              color: const Color(0xFFE2E8F0),
                            ),
                            _buildChipFiltro(
                              label: 'Todos os Canais',
                              selecionado: _canalFiltro == null,
                              corAtiva: const Color(0xFF0F766E),
                              onSelected: () => setState(() => _canalFiltro = null),
                            ),
                            const SizedBox(width: 8),
                            _buildChipFiltro(
                              label: 'App + Site',
                              selecionado: _canalFiltro == 'ambos',
                              corAtiva: const Color(0xFF0F766E),
                              onSelected: () => setState(() => _canalFiltro = _canalFiltro == 'ambos' ? null : 'ambos'),
                            ),
                            const SizedBox(width: 8),
                            _buildChipFiltro(
                              label: 'Somente Site',
                              selecionado: _canalFiltro == 'site',
                              corAtiva: const Color(0xFF0F766E),
                              onSelected: () => setState(() => _canalFiltro = _canalFiltro == 'site' ? null : 'site'),
                            ),
                            const SizedBox(width: 8),
                            _buildChipFiltro(
                              label: 'Somente App',
                              selecionado: _canalFiltro == 'app',
                              corAtiva: const Color(0xFF0F766E),
                              onSelected: () => setState(() => _canalFiltro = _canalFiltro == 'app' ? null : 'app'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ),
            secondChild: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: isMobile
                    ? Alignment.center
                    : Alignment.centerRight,
                child: SizedBox(
                  width: isMobile ? double.infinity : null,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _mostrarFiltros = !_mostrarFiltros;
                      });
                    },
                    icon: const Icon(
                      Icons.visibility_rounded,
                      color: Color(0xFF1E3A8A),
                      size: 18,
                    ),
                    label: const Text(
                      'Mostrar Cabeçalho e Filtros',
                      style: TextStyle(
                        color: Color(0xFF1E3A8A),
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 4. TABELA / LISTAGEM DE BANNERS EMPILHADA
          Expanded(
            child: _isLoading
                ? Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                  )
                : bannersFiltrados.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Center(
                      child: Text(
                        'Nenhum banner encontrado.',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 15,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(2, 2, 2, 20),
                    itemCount: bannersFiltrados.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                  final banner = bannersFiltrados[index];
                  final int id = banner['id'] ?? 0;
                  final String tipo = banner['tipo'] ?? 'principal';
                  final String canal = (banner['canal'] ?? 'ambos').toString();
                  final int ordem = banner['ordem'] ?? 0;
                  final bool ativo = banner['ativo'] == true;
                  final String? acaoTipo = banner['acao_tipo'];
                  final String? acaoValor = banner['acao_valor'];
                  final String imgUrl = banner['imagem_url'] ?? '';

                  String acaoDescricao = 'Informativo';
                  if (acaoTipo == 'categoria') {
                    acaoDescricao = 'Categoria: ${acaoValor ?? 'Não especificada'}';
                  } else if (acaoTipo == 'clube_prime') {
                    acaoDescricao = 'Clube Box Prime';
                  }

                  // Configuração visual da etiqueta de Canal
                  String canalLabel = 'App + Site';
                  Color canalCorTexto = const Color(0xFF334155);
                  Color canalCorFundo = const Color(0xFFF1F5F9);
                  if (canal == 'site') {
                    canalLabel = 'Somente Site';
                    canalCorTexto = const Color(0xFF0F766E);
                    canalCorFundo = const Color(0xFFCCFBF1);
                  } else if (canal == 'app') {
                    canalLabel = 'Somente App';
                    canalCorTexto = const Color(0xFF9A3412);
                    canalCorFundo = const Color(0xFFFFEDD5);
                  }

                        final Color corFaixa = !ativo
                            ? const Color(0xFF94A3B8)
                            : tipo == 'secundario'
                            ? const Color(0xFF7C3AED)
                            : const Color(0xFF1E3A8A);
                        final bool temAcao =
                            acaoTipo == 'categoria' ||
                            acaoTipo == 'clube_prime';

                        return Container(
                          decoration: BoxDecoration(
                            color: ativo
                                ? Colors.white
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: ativo
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFFE2E8F0),
                              width: 1.1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF0F172A,
                                ).withValues(alpha: ativo ? 0.065 : 0.025),
                                blurRadius: ativo ? 10 : 4,
                                offset: Offset(0, ativo ? 3 : 1),
                              ),
                              if (ativo)
                                BoxShadow(
                                  color: const Color(
                                    0xFF0F172A,
                                  ).withValues(alpha: 0.025),
                                  blurRadius: 2,
                                  offset: const Offset(0, 1),
                                ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12.9),
                            child: Stack(
                              children: [
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  bottom: 0,
                                  width: 5,
                                  child: ColoredBox(color: corFaixa),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(left: 5),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          isMobile ? 12 : 16,
                                          isMobile ? 12 : 14,
                                          isMobile ? 12 : 16,
                                          10,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Opacity(
                                              opacity: ativo ? 1.0 : 0.72,
                                              child: Container(
                                                width: isMobile ? 84 : 96,
                                                height: isMobile ? 50 : 56,
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xFFF1F5F9,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: const Color(
                                                      0xFFCBD5E1,
                                                    ),
                                                  ),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                  child: imgUrl.isNotEmpty
                                                      ? Image.network(
                                                          imgUrl,
                                                          fit: BoxFit.cover,
                                                          errorBuilder:
                                                              (
                                                                context,
                                                                error,
                                                                stackTrace,
                                                              ) => const Icon(
                                                                Icons
                                                                    .broken_image_outlined,
                                                                color: Color(
                                                                  0xFF94A3B8,
                                                                ),
                                                                size: 20,
                                                              ),
                                                        )
                                                      : const Icon(
                                                          Icons
                                                              .image_not_supported_outlined,
                                                          color: Color(
                                                            0xFF94A3B8,
                                                          ),
                                                          size: 20,
                                                        ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    banner['titulo'] ??
                                                        'Sem Título',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 14.5,
                                                      color: ativo
                                                          ? const Color(
                                                              0xFF0F172A,
                                                            )
                                                          : const Color(
                                                              0xFF475569,
                                                            ),
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 5,
                                                    children: [
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 7,
                                                              vertical: 2.5,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              tipo ==
                                                                  'principal'
                                                              ? const Color(
                                                                  0xFFEFF6FF,
                                                                )
                                                              : const Color(
                                                                  0xFFF5F3FF,
                                                                ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                5,
                                                              ),
                                                          border: Border.all(
                                                            color:
                                                                tipo ==
                                                                    'principal'
                                                                ? const Color(
                                                                    0xFFBFDBFE,
                                                                  )
                                                                : const Color(
                                                                    0xFFDDD6FE,
                                                                  ),
                                                          ),
                                                        ),
                                                        child: Text(
                                                          tipo == 'principal'
                                                              ? 'Principal'
                                                              : 'Secundário',
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color:
                                                                tipo ==
                                                                    'principal'
                                                                ? const Color(
                                                                    0xFF1E3A8A,
                                                                  )
                                                                : const Color(
                                                                    0xFF7C3AED,
                                                                  ),
                                                          ),
                                                        ),
                                                      ),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 7,
                                                              vertical: 2.5,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: canalCorFundo,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                5,
                                                              ),
                                                        ),
                                                        child: Text(
                                                          canalLabel,
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color:
                                                                canalCorTexto,
                                                          ),
                                                        ),
                                                      ),
                                                      if (tipo == 'secundario')
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 6,
                                                                vertical: 2.5,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: const Color(
                                                              0xFFF1F5F9,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  5,
                                                                ),
                                                          ),
                                                          child: Text(
                                                            'Ordem: $ordem',
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Color(
                                                                    0xFF475569,
                                                                  ),
                                                                ),
                                                          ),
                                                        ),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 6,
                                                              vertical: 2.5,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: temAcao
                                                              ? const Color(
                                                                  0xFFFEF3C7,
                                                                )
                                                              : const Color(
                                                                  0xFFF8FAFC,
                                                                ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                5,
                                                              ),
                                                          border: Border.all(
                                                            color: temAcao
                                                                ? const Color(
                                                                    0xFFFCD34D,
                                                                  )
                                                                : const Color(
                                                                    0xFFE2E8F0,
                                                                  ),
                                                          ),
                                                        ),
                                                        child: Text(
                                                          'Ação: $acaoDescricao',
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight: temAcao
                                                                ? FontWeight
                                                                      .bold
                                                                : FontWeight
                                                                      .w500,
                                                            color: temAcao
                                                                ? const Color(
                                                                    0xFFB45309,
                                                                  )
                                                                : const Color(
                                                                    0xFF64748B,
                                                                  ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: isMobile ? 12 : 16,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: ativo
                                              ? const Color(0xFFF8FAFC)
                                              : const Color(0xFFF1F5F9),
                                          border: const Border(
                                            top: BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: ativo
                                                    ? const Color(0xFFECFDF5)
                                                    : const Color(0xFFFEF2F2),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                  color: ativo
                                                      ? const Color(0xFFA7F3D0)
                                                      : const Color(0xFFFCA5A5),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 6,
                                                    height: 6,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: ativo
                                                          ? const Color(
                                                              0xFF10B981,
                                                            )
                                                          : const Color(
                                                              0xFFEF4444,
                                                            ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    ativo ? 'Ativo' : 'Inativo',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: ativo
                                                          ? const Color(
                                                              0xFF047857,
                                                            )
                                                          : const Color(
                                                              0xFFB91C1C,
                                                            ),
                                                      fontSize: 10.5,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  height: 32,
                                                  width: 32,
                                                  child: IconButton(
                                                    style: IconButton.styleFrom(
                                                      backgroundColor:
                                                          const Color(
                                                            0xFFEFF6FF,
                                                          ),
                                                      side: const BorderSide(
                                                        color: Color(
                                                          0xFFBFDBFE,
                                                        ),
                                                      ),
                                                      padding: EdgeInsets.zero,
                                                    ),
                                                    icon: const Icon(
                                                      Icons.edit_outlined,
                                                      color: Color(0xFF1E3A8A),
                                                      size: 16,
                                                    ),
                                                    tooltip: 'Editar',
                                                    onPressed: () =>
                                                        _exibirFormularioBanner(
                                                          banner,
                                                        ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                SizedBox(
                                                  height: 32,
                                                  width: 32,
                                                  child: IconButton(
                                                    style: IconButton.styleFrom(
                                                      backgroundColor:
                                                          const Color(
                                                            0xFFFEF2F2,
                                                          ),
                                                      side: const BorderSide(
                                                        color: Color(
                                                          0xFFFECACA,
                                                        ),
                                                      ),
                                                      padding: EdgeInsets.zero,
                                                    ),
                                                    icon: const Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      color: Color(0xFFEF4444),
                                                      size: 16,
                                                    ),
                                                    tooltip: 'Excluir',
                                                    onPressed: () =>
                                                        _deletarBanner(
                                                          id,
                                                          banner['titulo'] ??
                                                              '',
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildChipFiltro({
    required String label,
    required bool selecionado,
    required VoidCallback onSelected,
    Color corAtiva = const Color(0xFF1E3A8A),
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selecionado,
      selectedColor: corAtiva,
      backgroundColor: const Color(0xFFF1F5F9),
      labelStyle: TextStyle(
        color: selecionado ? Colors.white : const Color(0xFF475569),
        fontWeight: selecionado ? FontWeight.bold : FontWeight.w500,
        fontSize: 12,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide.none),
      showCheckmark: false,
      onSelected: (_) => onSelected(),
    );
  }

  Widget _buildKpiGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isPequeno = constraints.maxWidth < 900;
        final cards = [
          _buildKpiCard('Total Banners', '$_totalBanners cadastrados', 'Banners na plataforma', Icons.view_carousel_rounded, const Color(0xFF1E3A8A), const Color(0xFFEFF6FF)),
          _buildKpiCard('Principais (Topo)', '$_totalPrincipais itens', 'Exibidos no topo da Home', Icons.star_rounded, const Color(0xFF7C3AED), const Color(0xFFF5F3FF)),
          _buildKpiCard('Secundários', '$_totalSecundarios itens', 'Exibidos nas seções', Icons.collections_rounded, const Color(0xFF0284C7), const Color(0xFFE0F2FE)),
          _buildKpiCard('Banners Ativos', '$_totalAtivos visíveis', 'Exibidos aos clientes', Icons.visibility_rounded, const Color(0xFF10B981), const Color(0xFFECFDF5)),
        ];

        if (isPequeno) {
          return Column(
            children: [
              Row(children: [Expanded(child: cards[0]), const SizedBox(width: 12), Expanded(child: cards[1])]),
              const SizedBox(height: 12),
              Row(children: [Expanded(child: cards[2]), const SizedBox(width: 12), Expanded(child: cards[3])]),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: cards[0]), const SizedBox(width: 12),
            Expanded(child: cards[1]), const SizedBox(width: 12),
            Expanded(child: cards[2]), const SizedBox(width: 12),
            Expanded(child: cards[3]),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(String title, String value, String subtitle, IconData icon, Color color, Color bgColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600)),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color, letterSpacing: -0.4)),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
        ],
      ),
    );
  }
}