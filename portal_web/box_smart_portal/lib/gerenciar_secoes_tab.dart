import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class GerenciarSecoesTab extends StatefulWidget {
  final String baseUrl;
  final String token;

  const GerenciarSecoesTab({
    super.key,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<GerenciarSecoesTab> createState() => _GerenciarSecoesTabState();
}

class _GerenciarSecoesTabState extends State<GerenciarSecoesTab> {
  List<dynamic> _secoes = [];
  List<dynamic> _produtosLista = [];
  final Set<int> _atualizandoStatusIds = {};
  bool _isLoading = true;
  bool _mostrarFiltros = true;

  final TextEditingController _buscaController = TextEditingController();
  String _termoBusca = '';
  String _filtroCanal = 'todos';

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  Future<void> _carregarDados() async {
    setState(() => _isLoading = true);
    try {
      final resSecoes = await http.get(
        Uri.parse('${widget.baseUrl}/admin/secoes/'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      final resProds = await http.get(
        Uri.parse('${widget.baseUrl}/api/produtos/'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (mounted) {
        setState(() {
          if (resSecoes.statusCode == 200) {
            final List<dynamic> listaCarregada = List<dynamic>.from(
              jsonDecode(resSecoes.body) ?? [],
            );
            listaCarregada.sort((a, b) {
              final int ordemA =
                  int.tryParse(a['ordem']?.toString() ?? '0') ?? 0;
              final int ordemB =
                  int.tryParse(b['ordem']?.toString() ?? '0') ?? 0;
              if (ordemA != ordemB) return ordemA.compareTo(ordemB);
              final int idA = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
              final int idB = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
              return idA.compareTo(idB);
            });
            _secoes = listaCarregada;
          } else {
            _secoes = [];
          }

          if (resProds.statusCode == 200) {
            _produtosLista = jsonDecode(resProds.body) ?? [];
          } else {
            _produtosLista = [];
          }

          _isLoading = false;
        });
      }
    } catch (e) {
      _mostrarErro('Erro ao carregar dados: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _alternarStatusSecao(
    Map<String, dynamic> secao,
    bool novoStatus,
  ) async {
    final int id = int.tryParse(secao['id']?.toString() ?? '0') ?? 0;
    if (id == 0 || _atualizandoStatusIds.contains(id)) return;

    final bool statusAnterior = secao['ativa'] ?? true;

    setState(() {
      _atualizandoStatusIds.add(id);
      secao['ativa'] = novoStatus;
    });

    final List<dynamic> prodsAtuais = secao['produtos'] ?? [];
    final List<int> produtoIds =
        (secao['produto_ids'] as List<dynamic>?)
            ?.map((e) => int.tryParse(e.toString()) ?? 0)
            .where((pid) => pid != 0)
            .toList() ??
        prodsAtuais
            .map((p) => int.tryParse(p['id']?.toString() ?? '0') ?? 0)
            .where((pid) => pid != 0)
            .toList();

    final payload = {
      "titulo": secao['titulo'] ?? 'Seção',
      "tipo": secao['tipo'] ?? 'livre',
      "canal": (secao['canal'] ?? 'ambos').toString(),
      "ordem": int.tryParse(secao['ordem']?.toString() ?? '0') ?? 0,
      "ativa": novoStatus,
      "banner_url": secao['banner_url'],
      "acao_tipo": secao['acao_tipo'],
      "acao_valor": secao['acao_valor'],
      "subtitulo": secao['subtitulo'],
      "badge_texto": secao['badge_texto'],
      "cor_fundo": secao['cor_fundo'],
      "cor_fundo_secundaria": secao['cor_fundo_secundaria'],
      "cor_destaque": secao['cor_destaque'],
      "cor_texto": secao['cor_texto'],
      "banner_topo_url": secao['banner_topo_url'],
      "data_fim": secao['data_fim'],
      if (secao['cards_imagem'] != null) "cards_imagem": secao['cards_imagem'],
      "produto_ids": produtoIds,
    };

    try {
      final response = await http.put(
        Uri.parse('${widget.baseUrl}/admin/secoes/$id'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode(payload),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        _mostrarSucesso(
          novoStatus ? 'Seção ativada na Home!' : 'Seção pausada com sucesso!',
        );
      } else {
        setState(() => secao['ativa'] = statusAnterior);
        _mostrarErro('Erro ao atualizar status: ${response.body}');
      }
    } catch (e) {
      if (mounted) setState(() => secao['ativa'] = statusAnterior);
      _mostrarErro('Erro de conexão: $e');
    } finally {
      if (mounted) {
        setState(() => _atualizandoStatusIds.remove(id));
      }
    }
  }

  Future<void> _deletarSecao(int id, String titulo) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Excluir Seção'),
          ],
        ),
        content: Text('Tem certeza que deseja apagar a seção "$titulo"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Excluir',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      final response = await http.delete(
        Uri.parse('${widget.baseUrl}/admin/secoes/$id'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        _mostrarSucesso('Seção excluída com sucesso!');
        _carregarDados();
      } else {
        _mostrarErro('Erro ao excluir seção: ${response.body}');
      }
    } catch (e) {
      _mostrarErro('Erro de conexão: $e');
    }
  }

  void _exibirFormularioSecao([Map<String, dynamic>? secao]) {
    showDialog(
      context: context,
      builder: (context) {
        return _FormularioSecaoDialog(
          secao: secao,
          produtosLista: _produtosLista,
          baseUrl: widget.baseUrl,
          token: widget.token,
          onSucesso: (mensagem) {
            _mostrarSucesso(mensagem);
            _carregarDados();
          },
          onError: _mostrarErro,
        );
      },
    );
  }

  void _mostrarErro(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: const Color(0xFFB91C1C),
      ),
    );
  }

  void _mostrarSucesso(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  Color _parseHex(String? hex, Color fallback) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    try {
      final clean = hex.trim().replaceFirst('#', '');
      if (clean.length == 6) {
        return Color(int.parse('ff$clean', radix: 16));
      } else if (clean.length == 8) {
        return Color(int.parse(clean, radix: 16));
      }
    } catch (_) {}
    return fallback;
  }

  int get _totalSecoes => _secoes.length;
  int get _totalAtivas =>
      _secoes.where((s) => (s['ativa'] ?? true) == true).length;

  @override
  Widget build(BuildContext context) {
    final secoesFiltradas = _secoes.where((s) {
      final String canalItem = (s['canal'] ?? 'ambos')
          .toString()
          .trim()
          .toLowerCase();
      if (_filtroCanal != 'todos' && canalItem != _filtroCanal) {
        return false;
      }
      if (_termoBusca.isEmpty) return true;
      String titulo = (s['titulo'] ?? '').toString().toLowerCase();
      return titulo.contains(_termoBusca.toLowerCase());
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
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: _mostrarFiltros
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Curadoria & Seções Promocionais',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                              letterSpacing: -0.4,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Crie vitrines personalizadas, separe o que vai para App ou Site e escolha os produtos ou cards.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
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
                            _mostrarFiltros
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            color: const Color(0xFF334155),
                          ),
                          tooltip: _mostrarFiltros
                              ? 'Ocultar Cabeçalho/Filtros'
                              : 'Mostrar Cabeçalho/Filtros',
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          onPressed: () => _exibirFormularioSecao(),
                          icon: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          label: const Text(
                            'Nova Seção',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildKpiGrid(),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _buscaController,
                          decoration: InputDecoration(
                            hintText: 'Buscar seção por título...',
                            hintStyle: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 13,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: Color(0xFF64748B),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 0,
                              horizontal: 16,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFF1E3A8A),
                                width: 1.5,
                              ),
                            ),
                          ),
                          onChanged: (valor) =>
                              setState(() => _termoBusca = valor.trim()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: _filtroCanal,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Filtrar Canal',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'todos',
                              child: Text(
                                'Todos os Canais',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'ambos',
                              child: Text(
                                'App + Site',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'site',
                              child: Text(
                                'Somente Site Web',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'app',
                              child: Text(
                                'Somente App Mobile',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _filtroCanal = val);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: Color(0xFF334155),
                        ),
                        onPressed: _carregarDados,
                        tooltip: 'Atualizar Lista',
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
                : secoesFiltradas.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Center(
                      child: Text(
                        'Nenhuma seção promocional encontrada.',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 15,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(2, 2, 2, 20),
                    itemCount: secoesFiltradas.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                        final s = Map<String, dynamic>.from(
                          secoesFiltradas[index],
                        );
                        final int id =
                            int.tryParse(s['id']?.toString() ?? '0') ?? 0;
                        final String titulo = s['titulo'] ?? 'Seção';
                        final String tipo = s['tipo'] ?? 'livre';
                        final String canal = (s['canal'] ?? 'ambos')
                            .toString()
                            .trim()
                            .toLowerCase();
                        final int ordem =
                            int.tryParse(s['ordem']?.toString() ?? '0') ?? 0;
                        final bool ativa = s['ativa'] ?? true;
                        final bool atualizando = _atualizandoStatusIds.contains(
                          id,
                        );

                        final bool ehTematica =
                            tipo == 'campanha_tematica' ||
                            tipo == 'black_friday';
                        final bool ehBanner =
                            tipo == 'banner_com_titulo' ||
                            tipo == 'banner_secundario';
                        final bool ehCarrosselVertical =
                            tipo == 'carrossel_vertical';
                        final bool semProdutos =
                            tipo == 'departamentos' ||
                            ehBanner ||
                            ehCarrosselVertical;

                        final List<dynamic> cardsImagem =
                            (s['cards_imagem'] is List)
                            ? s['cards_imagem']
                            : [];

                        final String? acaoTipo = s['acao_tipo']?.toString();
                        final String? acaoValor = s['acao_valor']?.toString();

                        final Color corIconeFundo = ehTematica
                            ? _parseHex(
                                s['cor_fundo']?.toString(),
                                const Color(0xFF111827),
                              )
                            : ehCarrosselVertical
                            ? const Color(0xFFECFDF5)
                            : const Color(0xFFEFF6FF);

                        final Color corIconeFrente = ehTematica
                            ? _parseHex(
                                s['cor_destaque']?.toString(),
                                const Color(0xFFFACC15),
                              )
                            : ehCarrosselVertical
                            ? const Color(0xFF047857)
                            : const Color(0xFF1E3A8A);

                        final String labelCanal = canal == 'site'
                            ? 'SOMENTE SITE WEB'
                            : canal == 'app'
                            ? 'SOMENTE APP MOBILE'
                            : 'APP + SITE';
                        final Color bgCanal = canal == 'site'
                            ? const Color(0xFFF3E8FF)
                            : canal == 'app'
                            ? const Color(0xFFCCFBF1)
                            : const Color(0xFFE0F2FE);
                        final Color txtCanal = canal == 'site'
                            ? const Color(0xFF6B21A8)
                            : canal == 'app'
                            ? const Color(0xFF115E59)
                            : const Color(0xFF075985);

                        List prodsVinculados = s['produtos'] ?? [];
                        int qtdProds = prodsVinculados.length;

                        String nomesProdutos = prodsVinculados.isNotEmpty
                            ? prodsVinculados
                                  .map((p) => p['nome']?.toString() ?? '')
                                  .where((n) => n.isNotEmpty)
                                  .join(', ')
                            : 'Nenhum produto vinculado';

                        final Color corFaixa = !ativa
                            ? const Color(0xFF94A3B8)
                            : ehTematica
                            ? (corIconeFundo.computeLuminance() > 0.85
                                  ? corIconeFrente
                                  : corIconeFundo)
                            : const Color(0xFF10B981);
                        final String labelQtdProds = qtdProds == 1
                            ? '1 produto'
                            : '$qtdProds produtos';
                        final String labelCardsVerticais =
                            cardsImagem.length == 1
                            ? '1 card vertical'
                            : '${cardsImagem.length} cards verticais';

                        return Container(
                          decoration: BoxDecoration(
                            color: ativa
                                ? Colors.white
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: ativa
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFFE2E8F0),
                              width: 1.1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF0F172A,
                                ).withValues(alpha: ativa ? 0.065 : 0.025),
                                blurRadius: ativa ? 10 : 4,
                                offset: Offset(0, ativa ? 3 : 1),
                              ),
                              if (ativa)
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
                                              opacity: ativa ? 1.0 : 0.72,
                                              child: Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  color: corIconeFundo,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: ehTematica
                                                        ? corIconeFrente
                                                        : ehCarrosselVertical
                                                        ? const Color(
                                                            0xFFA7F3D0,
                                                          )
                                                        : const Color(
                                                            0xFFBFDBFE,
                                                          ),
                                                  ),
                                                ),
                                                child: Icon(
                                                  ehTematica
                                                      ? Icons
                                                            .local_fire_department_rounded
                                                      : ehCarrosselVertical
                                                      ? Icons
                                                            .view_carousel_rounded
                                                      : ehBanner
                                                      ? Icons.image_rounded
                                                      : Icons.grid_view_rounded,
                                                  color: corIconeFrente,
                                                  size: 22,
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
                                                    titulo,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 14.5,
                                                      color: ativa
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
                                                          color: bgCanal,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                5,
                                                              ),
                                                        ),
                                                        child: Text(
                                                          labelCanal,
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: txtCanal,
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
                                                      if (ehCarrosselVertical)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 6,
                                                                vertical: 2.5,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: const Color(
                                                              0xFFECFDF5,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  5,
                                                                ),
                                                          ),
                                                          child: Text(
                                                            labelCardsVerticais,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Color(
                                                                    0xFF047857,
                                                                  ),
                                                                ),
                                                          ),
                                                        ),
                                                      if (!semProdutos)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 6,
                                                                vertical: 2.5,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: const Color(
                                                              0xFFEFF6FF,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  5,
                                                                ),
                                                          ),
                                                          child: Text(
                                                            labelQtdProds,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Color(
                                                                    0xFF1E3A8A,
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
                                                          color: ehTematica
                                                              ? corIconeFundo
                                                              : const Color(
                                                                  0xFFF8FAFC,
                                                                ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                5,
                                                              ),
                                                          border: Border.all(
                                                            color: ehTematica
                                                                ? corIconeFrente
                                                                : const Color(
                                                                    0xFFE2E8F0,
                                                                  ),
                                                          ),
                                                        ),
                                                        child: Text(
                                                          ehTematica
                                                              ? 'Temática: ${(s['badge_texto'] ?? 'Campanha').toString()}'
                                                              : 'Tipo: $tipo',
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                ehTematica
                                                                ? FontWeight
                                                                      .bold
                                                                : FontWeight
                                                                      .normal,
                                                            color: ehTematica
                                                                ? corIconeFrente
                                                                : const Color(
                                                                    0xFF64748B,
                                                                  ),
                                                          ),
                                                        ),
                                                      ),
                                                      if (ehBanner &&
                                                          acaoTipo != null &&
                                                          acaoTipo.isNotEmpty)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 6,
                                                                vertical: 2.5,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: const Color(
                                                              0xFFFEF3C7,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  5,
                                                                ),
                                                            border: Border.all(
                                                              color:
                                                                  const Color(
                                                                    0xFFFCD34D,
                                                                  ),
                                                            ),
                                                          ),
                                                          child: Text(
                                                            acaoTipo ==
                                                                    'categoria'
                                                                ? 'Clique: ${acaoValor ?? 'Categoria'}'
                                                                : 'Clique: Clube Box Prime',
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Color(
                                                                    0xFFB45309,
                                                                  ),
                                                                ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  if (!semProdutos) ...[
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      'Itens: $nomesProdutos',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color: Color(
                                                          0xFF64748B,
                                                        ),
                                                        fontStyle:
                                                            FontStyle.italic,
                                                      ),
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ],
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
                                          color: ativa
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
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  height: 26,
                                                  child: Transform.scale(
                                                    scale: 0.80,
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Switch(
                                                      value: ativa,
                                                      activeThumbColor:
                                                          const Color(
                                                            0xFF10B981,
                                                          ),
                                                      activeTrackColor:
                                                          const Color(
                                                            0xFFA7F3D0,
                                                          ),
                                                      materialTapTargetSize:
                                                          MaterialTapTargetSize
                                                              .shrinkWrap,
                                                      onChanged: atualizando
                                                          ? null
                                                          : (
                                                              val,
                                                            ) => _alternarStatusSecao(
                                                              secoesFiltradas[index],
                                                              val,
                                                            ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 2),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: ativa
                                                        ? const Color(
                                                            0xFFECFDF5,
                                                          )
                                                        : const Color(
                                                            0xFFFEF2F2,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                    border: Border.all(
                                                      color: ativa
                                                          ? const Color(
                                                              0xFFA7F3D0,
                                                            )
                                                          : const Color(
                                                              0xFFFCA5A5,
                                                            ),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    ativa ? 'Ativa' : 'Inativa',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: ativa
                                                          ? const Color(
                                                              0xFF047857,
                                                            )
                                                          : const Color(
                                                              0xFFB91C1C,
                                                            ),
                                                      fontSize: 10.5,
                                                    ),
                                                  ),
                                                ),
                                              ],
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
                                                        _exibirFormularioSecao(
                                                          s,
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
                                                        _deletarSecao(
                                                          id,
                                                          titulo,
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

  Widget _buildKpiGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isPequeno = constraints.maxWidth < 900;
        final cards = [
          _buildKpiCard(
            'Total de Seções',
            '$_totalSecoes vitrines',
            'Cadastradas',
            Icons.view_carousel_rounded,
            const Color(0xFF1E3A8A),
            const Color(0xFFEFF6FF),
          ),
          _buildKpiCard(
            'Seções Ativas',
            '$_totalAtivas visíveis',
            'Na Home',
            Icons.visibility_rounded,
            const Color(0xFF10B981),
            const Color(0xFFECFDF5),
          ),
          _buildKpiCard(
            'Catálogo',
            '${_produtosLista.length} prods',
            'Disponíveis',
            Icons.inventory_2_rounded,
            const Color(0xFFD97706),
            const Color(0xFFFEF3C7),
          ),
        ];

        if (isPequeno) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              ),
              const SizedBox(height: 12),
              cards[2],
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 12),
            Expanded(child: cards[1]),
            const SizedBox(width: 12),
            Expanded(child: cards[2]),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(
    String title,
    String value,
    String subtitle,
    IconData icon,
    Color color,
    Color bgColor,
  ) {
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
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _CardVerticalItemControllers {
  final TextEditingController imagemUrlCtrl;
  final TextEditingController tituloCtrl;
  final TextEditingController acaoValorCtrl;
  String? acaoTipo;

  _CardVerticalItemControllers({
    String imagemUrl = '',
    String titulo = '',
    this.acaoTipo,
    String acaoValor = '',
  }) : imagemUrlCtrl = TextEditingController(text: imagemUrl),
       tituloCtrl = TextEditingController(text: titulo),
       acaoValorCtrl = TextEditingController(text: acaoValor);

  void dispose() {
    imagemUrlCtrl.dispose();
    tituloCtrl.dispose();
    acaoValorCtrl.dispose();
  }
}

class _FormularioSecaoDialog extends StatefulWidget {
  final Map<String, dynamic>? secao;
  final List<dynamic> produtosLista;
  final String baseUrl;
  final String token;
  final Function(String) onSucesso;
  final Function(String) onError;

  const _FormularioSecaoDialog({
    super.key,
    this.secao,
    required this.produtosLista,
    required this.baseUrl,
    required this.token,
    required this.onSucesso,
    required this.onError,
  });

  @override
  State<_FormularioSecaoDialog> createState() => _FormularioSecaoDialogState();
}

class _FormularioSecaoDialogState extends State<_FormularioSecaoDialog> {
  late TextEditingController tituloCtrl;
  late TextEditingController ordemCtrl;
  late TextEditingController bannerUrlCtrl;
  late TextEditingController acaoValorCtrl;

  // Controllers da Campanha Temática e Subtítulo
  late TextEditingController subtituloCtrl;
  late TextEditingController badgeTextoCtrl;
  late TextEditingController corFundoCtrl;
  late TextEditingController corFundoSecCtrl;
  late TextEditingController corDestaqueCtrl;
  late TextEditingController corTextoCtrl;
  late TextEditingController bannerTopoUrlCtrl;
  DateTime? dataFimSelecionada;

  // Lista dinâmica dos cards verticais
  late List<_CardVerticalItemControllers> cardsVerticais;

  late String tipoSelecionado;
  late String canalSelecionado;
  String? acaoTipoSelecionado;
  late bool ativa;
  late Set<int> produtosSelecionados;
  String buscaProdutoModal = '';
  bool salvando = false;

  final List<dynamic> tiposDisponiveis = [
    {
      'value': 'campanha_tematica',
      'label': '🔥 Campanha Temática (Black Friday, Natal...)',
    },
    {
      'value': 'carrossel_vertical',
      'label': '🖼️ Carrossel de Cards Verticais (Imagens)',
    },
    {'value': 'livre', 'label': 'Seção Livre / Curadoria'},
    {'value': 'ofertas_clube', 'label': 'Ofertas do Clube Prime'},
    {'value': 'destaques', 'label': 'Mais Vendidos / Destaques'},
    {'value': 'departamentos', 'label': 'Posicionador de Departamentos'},
    {'value': 'banner_com_titulo', 'label': 'Banner com Título Superior'},
  ];

  @override
  void initState() {
    super.initState();
    final secao = widget.secao;

    tituloCtrl = TextEditingController(text: secao?['titulo'] ?? '');
    ordemCtrl = TextEditingController(text: secao?['ordem']?.toString() ?? '0');
    bannerUrlCtrl = TextEditingController(
      text: secao?['banner_url'] ?? secao?['imagem_url'] ?? '',
    );

    final String canalBanco = (secao?['canal'] ?? 'ambos')
        .toString()
        .trim()
        .toLowerCase();
    canalSelecionado = ['ambos', 'site', 'app'].contains(canalBanco)
        ? canalBanco
        : 'ambos';

    final String? acaoBruta = secao?['acao_tipo']?.toString().trim();
    acaoTipoSelecionado =
        (acaoBruta == 'categoria' || acaoBruta == 'clube_prime')
        ? acaoBruta
        : null;
    acaoValorCtrl = TextEditingController(
      text: secao?['acao_valor']?.toString() ?? '',
    );

    subtituloCtrl = TextEditingController(text: secao?['subtitulo'] ?? '');
    badgeTextoCtrl = TextEditingController(
      text: secao?['badge_texto'] ?? 'BLACK FRIDAY',
    );
    corFundoCtrl = TextEditingController(
      text: secao?['cor_fundo'] ?? '#0F172A',
    );
    corFundoSecCtrl = TextEditingController(
      text: secao?['cor_fundo_secundaria'] ?? '#1E293B',
    );
    corDestaqueCtrl = TextEditingController(
      text: secao?['cor_destaque'] ?? '#FACC15',
    );
    corTextoCtrl = TextEditingController(
      text: secao?['cor_texto'] ?? '#FFFFFF',
    );
    bannerTopoUrlCtrl = TextEditingController(
      text: secao?['banner_topo_url'] ?? '',
    );

    if (secao?['data_fim'] != null &&
        secao!['data_fim'].toString().isNotEmpty) {
      dataFimSelecionada = DateTime.tryParse(secao['data_fim'].toString());
    }

    // Inicializa lista de cards verticais existentes (se houver)
    final dynamic rawCards = secao?['cards_imagem'];
    List<dynamic> listaCardsBanco = [];
    if (rawCards is List) {
      listaCardsBanco = rawCards;
    } else if (rawCards is String && rawCards.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCards);
        if (decoded is List) listaCardsBanco = decoded;
      } catch (_) {}
    }

    cardsVerticais = listaCardsBanco.map((item) {
      final map = item is Map
          ? Map<String, dynamic>.from(item)
          : <String, dynamic>{};
      final String? acaoBrutaCard = map['acao_tipo']?.toString().trim();
      final String? acaoValida =
          ['categoria', 'produto', 'clube_prime'].contains(acaoBrutaCard)
          ? acaoBrutaCard
          : null;
      return _CardVerticalItemControllers(
        imagemUrl: map['imagem_url']?.toString() ?? '',
        titulo: map['titulo']?.toString() ?? '',
        acaoTipo: acaoValida,
        acaoValor: map['acao_valor']?.toString() ?? '',
      );
    }).toList();

    String tipoBanco = secao?['tipo'] ?? 'livre';
    if (tipoBanco == 'black_friday') {
      tipoBanco = 'campanha_tematica';
    } else if (tipoBanco == 'banner_secundario') {
      tipoBanco = 'banner_com_titulo';
    } else if (tipoBanco == 'grade_produtos' ||
        tipoBanco == 'padrao' ||
        tipoBanco == 'carrossel') {
      tipoBanco = 'livre';
    } else if (tipoBanco == 'ofertas') {
      tipoBanco = 'ofertas_clube';
    }

    tipoSelecionado = tiposDisponiveis.any((t) => t['value'] == tipoBanco)
        ? tipoBanco
        : 'livre';

    if (tipoSelecionado == 'carrossel_vertical' && cardsVerticais.isEmpty) {
      cardsVerticais.add(_CardVerticalItemControllers());
    }

    ativa = secao?['ativa'] ?? true;

    List<dynamic> prodsAtuais = secao?['produtos'] ?? [];
    List<dynamic> idsIniciais =
        secao?['produto_ids'] ?? prodsAtuais.map((p) => p['id']).toList();

    produtosSelecionados = Set<int>.from(
      idsIniciais
          .map((e) => int.tryParse(e.toString()) ?? 0)
          .where((id) => id != 0),
    );
  }

  @override
  void dispose() {
    tituloCtrl.dispose();
    ordemCtrl.dispose();
    bannerUrlCtrl.dispose();
    acaoValorCtrl.dispose();
    subtituloCtrl.dispose();
    badgeTextoCtrl.dispose();
    corFundoCtrl.dispose();
    corFundoSecCtrl.dispose();
    corDestaqueCtrl.dispose();
    corTextoCtrl.dispose();
    bannerTopoUrlCtrl.dispose();
    for (final card in cardsVerticais) {
      card.dispose();
    }
    super.dispose();
  }

  void _adicionarCardVertical() {
    setState(() {
      cardsVerticais.add(_CardVerticalItemControllers());
    });
  }

  void _removerCardVertical(int index) {
    setState(() {
      final removido = cardsVerticais.removeAt(index);
      removido.dispose();
    });
  }

  void _moverCardVertical(int index, int direcao) {
    final novoIndex = index + direcao;
    if (novoIndex < 0 || novoIndex >= cardsVerticais.length) return;
    setState(() {
      final item = cardsVerticais.removeAt(index);
      cardsVerticais.insert(novoIndex, item);
    });
  }

  Color _parseHex(String hex, Color fallback) {
    try {
      final clean = hex.trim().replaceFirst('#', '');
      if (clean.length == 6) {
        return Color(int.parse('ff$clean', radix: 16));
      } else if (clean.length == 8) {
        return Color(int.parse(clean, radix: 16));
      }
    } catch (_) {}
    return fallback;
  }

  void _aplicarPresetTematico({
    required String tituloPadrao,
    required String subtituloPadrao,
    required String badge,
    required String fundo,
    required String fundoSec,
    required String destaque,
    required String texto,
  }) {
    setState(() {
      if (tituloCtrl.text.trim().isEmpty ||
          tituloCtrl.text == 'BLACK FRIDAY BOX SMART' ||
          tituloCtrl.text == 'BLACK FRIDAY TESCAROLLO' ||
          tituloCtrl.text == 'ESPECIAL DE NATAL' ||
          tituloCtrl.text == 'FIM DE SEMANA DO CHURRASCO' ||
          tituloCtrl.text == 'QUARTA VERDE HORTIFRÚTI') {
        tituloCtrl.text = tituloPadrao;
      }
      subtituloCtrl.text = subtituloPadrao;
      badgeTextoCtrl.text = badge;
      corFundoCtrl.text = fundo;
      corFundoSecCtrl.text = fundoSec;
      corDestaqueCtrl.text = destaque;
      corTextoCtrl.text = texto;
    });
  }

  Future<void> _selecionarDataFim() async {
    final agora = DateTime.now();
    final dataEscolhida = await showDatePicker(
      context: context,
      initialDate: dataFimSelecionada ?? agora.add(const Duration(days: 3)),
      firstDate: agora.subtract(const Duration(days: 1)),
      lastDate: agora.add(const Duration(days: 365)),
    );
    if (dataEscolhida == null || !mounted) return;

    final horaEscolhida = await showTimePicker(
      context: context,
      initialTime: dataFimSelecionada != null
          ? TimeOfDay.fromDateTime(dataFimSelecionada!)
          : const TimeOfDay(hour: 23, minute: 59),
    );

    if (!mounted) return;
    setState(() {
      dataFimSelecionada = DateTime(
        dataEscolhida.year,
        dataEscolhida.month,
        dataEscolhida.day,
        horaEscolhida?.hour ?? 23,
        horaEscolhida?.minute ?? 59,
      );
    });
  }

  String _formatarDataHoraCurta(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y às $h:$min';
  }

  Future<void> _salvar() async {
    if (tituloCtrl.text.trim().isEmpty) {
      widget.onError('O título da seção é obrigatório.');
      return;
    }

    if (tipoSelecionado == 'banner_com_titulo' &&
        acaoTipoSelecionado == 'categoria' &&
        acaoValorCtrl.text.trim().isEmpty) {
      widget.onError(
        'Informe o nome da categoria de destino para o clique do banner.',
      );
      return;
    }

    final bool ehCarrosselVertical = tipoSelecionado == 'carrossel_vertical';
    List<dynamic>? cardsPayload;

    if (ehCarrosselVertical) {
      if (cardsVerticais.isEmpty) {
        widget.onError(
          'Adicione pelo menos 1 card vertical com imagem na seção.',
        );
        return;
      }

      cardsPayload = [];
      for (int i = 0; i < cardsVerticais.length; i++) {
        final c = cardsVerticais[i];
        final url = c.imagemUrlCtrl.text.trim();
        if (url.isEmpty) {
          widget.onError('Informe a URL da imagem do Card #${i + 1}.');
          return;
        }
        if ((c.acaoTipo == 'categoria' || c.acaoTipo == 'produto') &&
            c.acaoValorCtrl.text.trim().isEmpty) {
          widget.onError('Preencha o destino do clique no Card #${i + 1}.');
          return;
        }
        cardsPayload.add({
          "imagem_url": url,
          "titulo": c.tituloCtrl.text.trim(),
          "acao_tipo": c.acaoTipo,
          "acao_valor": (c.acaoTipo == 'categoria' || c.acaoTipo == 'produto')
              ? c.acaoValorCtrl.text.trim()
              : null,
        });
      }
    }

    setState(() => salvando = true);

    final isEdicao = widget.secao != null;
    final bool ehTematica = tipoSelecionado == 'campanha_tematica';
    final bool ehBanner = tipoSelecionado == 'banner_com_titulo';

    final payload = {
      "titulo": tituloCtrl.text.trim(),
      "tipo": tipoSelecionado,
      "canal": canalSelecionado,
      "ordem": int.tryParse(ordemCtrl.text) ?? 0,
      "ativa": ativa,
      "banner_url": ehBanner ? bannerUrlCtrl.text.trim() : null,
      "acao_tipo": ehBanner ? acaoTipoSelecionado : null,
      "acao_valor": (ehBanner && acaoTipoSelecionado == 'categoria')
          ? acaoValorCtrl.text.trim()
          : null,
      "subtitulo":
          (ehTematica || ehCarrosselVertical) &&
              subtituloCtrl.text.trim().isNotEmpty
          ? subtituloCtrl.text.trim()
          : null,
      "badge_texto": ehTematica && badgeTextoCtrl.text.trim().isNotEmpty
          ? badgeTextoCtrl.text.trim()
          : null,
      "cor_fundo": ehTematica && corFundoCtrl.text.trim().isNotEmpty
          ? corFundoCtrl.text.trim()
          : null,
      "cor_fundo_secundaria":
          ehTematica && corFundoSecCtrl.text.trim().isNotEmpty
          ? corFundoSecCtrl.text.trim()
          : null,
      "cor_destaque": ehTematica && corDestaqueCtrl.text.trim().isNotEmpty
          ? corDestaqueCtrl.text.trim()
          : null,
      "cor_texto": ehTematica && corTextoCtrl.text.trim().isNotEmpty
          ? corTextoCtrl.text.trim()
          : null,
      "banner_topo_url": ehTematica && bannerTopoUrlCtrl.text.trim().isNotEmpty
          ? bannerTopoUrlCtrl.text.trim()
          : null,
      "data_fim": ehTematica && dataFimSelecionada != null
          ? dataFimSelecionada!.toIso8601String()
          : null,
      "cards_imagem": ehCarrosselVertical ? cardsPayload : null,
      "produto_ids":
          (tipoSelecionado == 'departamentos' ||
              ehBanner ||
              ehCarrosselVertical)
          ? []
          : produtosSelecionados.toList(),
    };

    try {
      final uri = isEdicao
          ? Uri.parse('${widget.baseUrl}/admin/secoes/${widget.secao!['id']}')
          : Uri.parse('${widget.baseUrl}/admin/secoes/');

      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.token}',
      };

      final response = isEdicao
          ? await http.put(uri, headers: headers, body: jsonEncode(payload))
          : await http.post(uri, headers: headers, body: jsonEncode(payload));

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        Navigator.pop(context);
        widget.onSucesso(
          isEdicao ? 'Seção atualizada!' : 'Seção criada com sucesso!',
        );
      } else {
        widget.onError('Erro ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      widget.onError('Erro de conexão: $e');
    } finally {
      if (mounted) setState(() => salvando = false);
    }
  }

  Widget _buildCampoCor(String label, TextEditingController ctrl) {
    final Color corPreview = _parseHex(ctrl.text, Colors.grey);
    return TextField(
      controller: ctrl,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        hintText: '#0F172A',
        border: const OutlineInputBorder(),
        isDense: true,
        prefixIcon: Padding(
          padding: const EdgeInsets.all(10.0),
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: corPreview,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black26),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConstrutorCardsVerticais() {
    final Map<String, String> mapaProdutosUnicos = {};
    for (final p in widget.produtosLista) {
      final idStr = p['id']?.toString() ?? '';
      final nomeStr = p['nome']?.toString() ?? '';
      if (idStr.isNotEmpty &&
          nomeStr.isNotEmpty &&
          !mapaProdutosUnicos.containsKey(idStr)) {
        mapaProdutosUnicos[idStr] = '$nomeStr (ID: $idStr)';
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        TextField(
          controller: subtituloCtrl,
          decoration: const InputDecoration(
            labelText: 'Subtítulo da Seção (Opcional)',
            hintText: 'Ex: Confira nossas campanhas e seleções especiais',
            border: OutlineInputBorder(),
            isDense: true,
            prefixIcon: Icon(Icons.short_text_rounded),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cards Verticais do Carrossel',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    'Altura igual ao banner principal (proporção sugerida 2:3 — ex: 600x920px).',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              onPressed: _adicionarCardVertical,
              icon: const Icon(
                Icons.add_photo_alternate_rounded,
                color: Colors.white,
                size: 18,
              ),
              label: const Text(
                'Adicionar Card',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (cardsVerticais.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.view_carousel_outlined,
                  color: Color(0xFF94A3B8),
                  size: 32,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Nenhum card vertical adicionado ainda.',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _adicionarCardVertical,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Adicionar primeiro card'),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cardsVerticais.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final card = cardsVerticais[index];
              final urlAtual = card.imagemUrlCtrl.text.trim();
              final valorDestinoAtual = card.acaoValorCtrl.text.trim();

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E3A8A),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Card #${index + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Mover para cima',
                          icon: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                          ),
                          onPressed: index > 0
                              ? () => _moverCardVertical(index, -1)
                              : null,
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          tooltip: 'Mover para baixo',
                          icon: const Icon(
                            Icons.arrow_downward_rounded,
                            size: 18,
                          ),
                          onPressed: index < cardsVerticais.length - 1
                              ? () => _moverCardVertical(index, 1)
                              : null,
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          tooltip: 'Remover card',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFEF4444),
                            size: 19,
                          ),
                          onPressed: () => _removerCardVertical(index),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Pré-visualização vertical (2:3)
                        Container(
                          width: 68,
                          height: 104,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: urlAtual.isNotEmpty
                              ? Image.network(
                                  urlAtual,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: Color(0xFF94A3B8),
                                      size: 22,
                                    ),
                                  ),
                                )
                              : const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.crop_portrait_rounded,
                                      color: Color(0xFF94A3B8),
                                      size: 22,
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      '2:3',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            children: [
                              TextField(
                                controller: card.imagemUrlCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'URL da Imagem Vertical *',
                                  hintText: 'https://.../card-vertical.jpg',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                  prefixIcon: Icon(
                                    Icons.link_rounded,
                                    size: 18,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: card.tituloCtrl,
                                decoration: const InputDecoration(
                                  labelText:
                                      'Título / Legenda sobreposta (Opcional)',
                                  hintText: 'Ex: Vinhos & Espumantes',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                  prefixIcon: Icon(
                                    Icons.text_fields_rounded,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String?>(
                            value: card.acaoTipo,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Ação ao Clicar',
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(),
                              isDense: true,
                              prefixIcon: Icon(
                                Icons.touch_app_rounded,
                                size: 18,
                              ),
                            ),
                            items: const [
                              DropdownMenuItem<String?>(
                                value: null,
                                child: Text(
                                  'Sem Ação (Informativo)',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              DropdownMenuItem<String?>(
                                value: 'categoria',
                                child: Text(
                                  'Abrir Categoria',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              DropdownMenuItem<String?>(
                                value: 'produto',
                                child: Text(
                                  'Abrir Produto',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              DropdownMenuItem<String?>(
                                value: 'clube_prime',
                                child: Text(
                                  'Abrir Clube Box Prime',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              setState(() {
                                card.acaoTipo = val;
                                if (val != 'categoria' && val != 'produto') {
                                  card.acaoValorCtrl.clear();
                                }
                              });
                            },
                          ),
                        ),
                        if (card.acaoTipo == 'categoria') ...[
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: card.acaoValorCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Nome da Categoria *',
                                hintText: 'Ex: Bebidas, Hortifrúti',
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                        if (card.acaoTipo == 'produto') ...[
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: mapaProdutosUnicos.isNotEmpty
                                ? DropdownButtonFormField<String?>(
                                    value:
                                        mapaProdutosUnicos.containsKey(
                                          valorDestinoAtual,
                                        )
                                        ? valorDestinoAtual
                                        : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Selecione o Produto *',
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    items: mapaProdutosUnicos.entries
                                        .map(
                                          (entry) => DropdownMenuItem<String?>(
                                            value: entry.key,
                                            child: Text(
                                              entry.value,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      setState(() {
                                        card.acaoValorCtrl.text = val ?? '';
                                      });
                                    },
                                  )
                                : TextField(
                                    controller: card.acaoValorCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'ID ou Nome do Produto *',
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdicao = widget.secao != null;
    final bool ehTematica = tipoSelecionado == 'campanha_tematica';
    final bool ehCarrosselVertical = tipoSelecionado == 'carrossel_vertical';

    final prodsFiltradosModal = widget.produtosLista.where((p) {
      if (buscaProdutoModal.isEmpty) return true;
      final String nome = (p['nome'] ?? '').toString().toLowerCase();
      return nome.contains(buscaProdutoModal.toLowerCase());
    }).toList();

    final Color previewFundo = _parseHex(
      corFundoCtrl.text,
      const Color(0xFF0F172A),
    );
    final Color previewFundoSec = _parseHex(
      corFundoSecCtrl.text,
      const Color(0xFF1E293B),
    );
    final Color previewDestaque = _parseHex(
      corDestaqueCtrl.text,
      const Color(0xFFFACC15),
    );
    final Color previewTexto = _parseHex(corTextoCtrl.text, Colors.white);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        isEdicao ? 'Editar Seção Promocional' : 'Nova Seção Promocional',
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Color(0xFF0F172A),
        ),
      ),
      content: Container(
        constraints: BoxConstraints(
          maxWidth: 720,
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        width: MediaQuery.of(context).size.width * 0.92,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: tituloCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Título da Seção *',
                  hintText: 'Ex: BLACK FRIDAY BOX SMART, Especiais da Semana',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.title_rounded),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      value: tipoSelecionado,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de Exibição *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.grid_view_rounded),
                      ),
                      items: tiposDisponiveis.map((item) {
                        return DropdownMenuItem<String>(
                          value: item['value'],
                          child: Text(
                            item['label']!,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            tipoSelecionado = val;
                            if (val == 'carrossel_vertical' &&
                                cardsVerticais.isEmpty) {
                              cardsVerticais.add(
                                _CardVerticalItemControllers(),
                              );
                            }
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: ordemCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Ordem (0, 1...)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.format_list_numbered_rounded),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: canalSelecionado,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Canal de Exibição (App / Site) *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.devices_rounded),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'ambos',
                    child: Text('App Mobile e Site Web (Ambos)'),
                  ),
                  DropdownMenuItem(
                    value: 'site',
                    child: Text('Somente Site Web (Desktop / Navegador)'),
                  ),
                  DropdownMenuItem(
                    value: 'app',
                    child: Text('Somente App Mobile (Celular)'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => canalSelecionado = val);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                activeColor: const Color(0xFF1E3A8A),
                title: const Text(
                  'Seção Ativa na Tela Inicial',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                value: ativa,
                onChanged: (val) => setState(() => ativa = val),
                contentPadding: EdgeInsets.zero,
              ),

              // ============================================================
              // CONSTRUTOR VISUAL DE CARDS VERTICAIS
              // ============================================================
              if (ehCarrosselVertical) _buildConstrutorCardsVerticais(),

              // ============================================================
              // CONFIGURAÇÕES VISUAIS DA CAMPANHA TEMÁTICA
              // ============================================================
              if (ehTematica) ...[
                const Divider(height: 24),
                const Text(
                  'Temas Prontos (1 Clique)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const CircleAvatar(
                        backgroundColor: Color(0xFF0F172A),
                        child: Icon(
                          Icons.bolt,
                          size: 12,
                          color: Color(0xFFFACC15),
                        ),
                      ),
                      label: const Text(
                        'Black Friday',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _aplicarPresetTematico(
                        tituloPadrao: 'BLACK FRIDAY BOX SMART',
                        subtituloPadrao: 'Ofertas relâmpago por tempo limitado',
                        badge: 'BLACK FRIDAY',
                        fundo: '#0F172A',
                        fundoSec: '#1E293B',
                        destaque: '#FACC15',
                        texto: '#FFFFFF',
                      ),
                    ),
                    ActionChip(
                      avatar: const CircleAvatar(
                        backgroundColor: Color(0xFF7F1D1D),
                        child: Icon(
                          Icons.star,
                          size: 12,
                          color: Color(0xFFFDE047),
                        ),
                      ),
                      label: const Text(
                        'Natal',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _aplicarPresetTematico(
                        tituloPadrao: 'ESPECIAL DE NATAL',
                        subtituloPadrao:
                            'Tudo para a sua ceia com preços especiais',
                        badge: 'NATAL',
                        fundo: '#7F1D1D',
                        fundoSec: '#991B1B',
                        destaque: '#FDE047',
                        texto: '#FFFFFF',
                      ),
                    ),
                    ActionChip(
                      avatar: const CircleAvatar(
                        backgroundColor: Color(0xFF7C2D12),
                        child: Icon(
                          Icons.local_fire_department,
                          size: 12,
                          color: Color(0xFFFB923C),
                        ),
                      ),
                      label: const Text(
                        'Semana do Churrasco',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _aplicarPresetTematico(
                        tituloPadrao: 'FIM DE SEMANA DO CHURRASCO',
                        subtituloPadrao:
                            'Cortes selecionados e bebidas geladas',
                        badge: 'CHURRASCO',
                        fundo: '#431407',
                        fundoSec: '#7C2D12',
                        destaque: '#F97316',
                        texto: '#FFFFFF',
                      ),
                    ),
                    ActionChip(
                      avatar: const CircleAvatar(
                        backgroundColor: Color(0xFF14532D),
                        child: Icon(
                          Icons.eco,
                          size: 12,
                          color: Color(0xFF86EFAC),
                        ),
                      ),
                      label: const Text(
                        'Feira / Hortifrúti',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _aplicarPresetTematico(
                        tituloPadrao: 'QUARTA VERDE HORTIFRÚTI',
                        subtituloPadrao:
                            'Frutas e legumes fresquinhos direto do produtor',
                        badge: 'FEIRA FRESCA',
                        fundo: '#14532D',
                        fundoSec: '#166534',
                        destaque: '#BEF264',
                        texto: '#FFFFFF',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Pré-visualização ao vivo do cabeçalho da campanha
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [previewFundo, previewFundoSec],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: previewDestaque,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              (badgeTextoCtrl.text.trim().isEmpty
                                      ? 'OFERTA ESPECIAL'
                                      : badgeTextoCtrl.text.trim())
                                  .toUpperCase(),
                              style: TextStyle(
                                color: previewFundo,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (dataFimSelecionada != null)
                            Text(
                              'Até ${_formatarDataHoraCurta(dataFimSelecionada!)}',
                              style: TextStyle(
                                color: previewDestaque,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tituloCtrl.text.trim().isEmpty
                            ? 'TÍTULO DA CAMPANHA'
                            : tituloCtrl.text.trim(),
                        style: TextStyle(
                          color: previewTexto,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (subtituloCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtituloCtrl.text.trim(),
                          style: TextStyle(
                            color: previewTexto.withOpacity(0.8),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: badgeTextoCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Texto do Selo (Badge)',
                          hintText: 'Ex: BLACK FRIDAY',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: subtituloCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Subtítulo da Campanha',
                          hintText: 'Ex: Só até domingo!',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _buildCampoCor('Cor Fundo 1', corFundoCtrl),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildCampoCor('Cor Fundo 2', corFundoSecCtrl),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildCampoCor('Cor Destaque', corDestaqueCtrl),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: _buildCampoCor('Cor Texto', corTextoCtrl)),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: _selecionarDataFim,
                        icon: const Icon(Icons.timer_outlined, size: 18),
                        label: Text(
                          dataFimSelecionada == null
                              ? 'Definir Prazo (Cronômetro)'
                              : 'Encerra: ${_formatarDataHoraCurta(dataFimSelecionada!)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    if (dataFimSelecionada != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Remover cronômetro',
                        icon: const Icon(Icons.clear, color: Colors.redAccent),
                        onPressed: () =>
                            setState(() => dataFimSelecionada = null),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: bannerTopoUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'URL da Arte/Banner Superior (Opcional)',
                    hintText: 'https://.../arte-black-friday.png',
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon: Icon(Icons.image_outlined),
                  ),
                ),
              ],

              if (tipoSelecionado == 'banner_com_titulo') ...[
                const SizedBox(height: 16),
                TextField(
                  controller: bannerUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'URL da Imagem do Banner *',
                    hintText: 'https://exemplo.com/imagens/banner.png',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.image_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '💡 Dica: Insira o link direto de uma imagem hospedada para exibição abaixo do título.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String?>(
                  value: acaoTipoSelecionado,
                  decoration: const InputDecoration(
                    labelText: 'Comportamento ao Clicar no Banner',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.touch_app_rounded),
                  ),
                  items: const [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sem Ação (Apenas Informativo)'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'categoria',
                      child: Text('Abrir Categoria Específica'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'clube_prime',
                      child: Text('Abrir Clube Box Prime'),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      acaoTipoSelecionado = val;
                      if (val != 'categoria') {
                        acaoValorCtrl.clear();
                      }
                    });
                  },
                ),
                if (acaoTipoSelecionado == 'categoria') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: acaoValorCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nome Exato da Categoria *',
                      hintText: 'Ex: Bebidas, Hortifrúti, Açougue',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                  ),
                ],
              ],

              if (tipoSelecionado != 'departamentos' &&
                  tipoSelecionado != 'banner_com_titulo' &&
                  !ehCarrosselVertical) ...[
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Produtos da Seção (Seleção Manual)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        '${produtosSelecionados.length} selecionados',
                        style: const TextStyle(
                          color: Color(0xFF1E3A8A),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Filtrar produto por nome...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 0,
                      horizontal: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  onChanged: (val) => setState(() => buscaProdutoModal = val),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: prodsFiltradosModal.isEmpty
                      ? const Center(
                          child: Text(
                            'Nenhum produto encontrado.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: prodsFiltradosModal.length,
                          itemBuilder: (context, index) {
                            final p = prodsFiltradosModal[index];
                            final int pId =
                                int.tryParse(p['id'].toString()) ?? 0;
                            final bool marcado = produtosSelecionados.contains(
                              pId,
                            );
                            final double preco =
                                double.tryParse(
                                  p['preco']?.toString() ?? '0',
                                ) ??
                                0.0;

                            return CheckboxListTile(
                              activeColor: const Color(0xFF1E3A8A),
                              dense: true,
                              value: marcado,
                              title: Text(
                                p['nome'] ?? 'Produto',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'ID: $pId | R\$ ${preco.toStringAsFixed(2)}',
                              ),
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    produtosSelecionados.add(pId);
                                  } else {
                                    produtosSelecionados.remove(pId);
                                  }
                                });
                              },
                            );
                          },
                        ),
                ),
              ] else if (tipoSelecionado == 'departamentos') ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: Color(0xFF1E3A8A)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'A seção "Posicionador de Departamentos" define a altura do carrossel de categorias. Não exige seleção de produtos.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: salvando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1E3A8A),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: salvando ? null : _salvar,
          child: salvando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text(
                  'Salvar Seção',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ],
    );
  }
}
