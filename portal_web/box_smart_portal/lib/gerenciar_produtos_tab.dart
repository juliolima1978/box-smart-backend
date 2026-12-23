import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';

class GerenciarProdutosTab extends StatefulWidget {
  final String baseUrl;
  final String token;

  const GerenciarProdutosTab({
    super.key,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<GerenciarProdutosTab> createState() => _GerenciarProdutosTabState();
}

class _GerenciarProdutosTabState extends State<GerenciarProdutosTab> {
  List<dynamic> _produtos = [];
  List<dynamic> _categorias = [];
  List<dynamic> _subcategorias = [];
  bool _isLoading = true;
  bool _mostrarKpis = true;

  final TextEditingController _buscaController = TextEditingController();
  String _termoBusca = '';

  int? _categoriaFiltroId;
  bool _filtroSemFoto = false;
  bool _filtroComClube = false;

  final Color _corPrimaria = const Color(0xFF2563EB);
  final Color _corDarkSlate = const Color(0xFF0F172A);

  final NumberFormat _formatoMoeda = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
  );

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
      final responses = await Future.wait([
        http.get(
          Uri.parse('${widget.baseUrl}/api/produtos/?sem_foto=$_filtroSemFoto'),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        ),
        http.get(
          Uri.parse('${widget.baseUrl}/admin/categorias/'),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        ),
        http.get(
          Uri.parse('${widget.baseUrl}/admin/subcategorias/'),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        ),
      ]);

      if (!mounted) return;

      if (responses[0].statusCode == 200 && responses[1].statusCode == 200) {
        setState(() {
          _produtos = jsonDecode(responses[0].body) ?? [];
          _categorias = jsonDecode(responses[1].body) ?? [];
          if (responses[2].statusCode == 200) {
            _subcategorias = jsonDecode(responses[2].body) ?? [];
          }
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
        _mostrarErro('Erro ao carregar dados do servidor.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _mostrarErro('Erro de conexão: $e');
      }
    }
  }

  Future<void> _deletarProduto(int id, String nome) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: Color(0xFFDC2626), size: 22),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Confirmar Exclusão',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Deseja realmente remover o produto "$nome"? Esta ação não poderá ser desfeita.',
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () {
              FocusScope.of(context).unfocus();
              Navigator.pop(context);
            },
            child: const Text('Cancelar',
                style: TextStyle(
                    color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              FocusScope.of(context).unfocus();
              Navigator.pop(context);
              try {
                final response = await http.delete(
                  Uri.parse('${widget.baseUrl}/admin/produtos/$id'),
                  headers: {'Authorization': 'Bearer ${widget.token}'},
                );

                if (response.statusCode == 200 || response.statusCode == 204) {
                  _mostrarSucesso('Produto excluído com sucesso!');
                  _carregarDados();
                } else {
                  _mostrarErro('Erro ao excluir produto.');
                }
              } catch (e) {
                _mostrarErro('Erro de conexão: $e');
              }
            },
            child: const Text('Excluir',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon,
      {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
      prefixIcon: Icon(icon, size: 19, color: const Color(0xFF64748B)),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: _corPrimaria, width: 1.5),
      ),
    );
  }

  void _exibirFormularioProduto({Map<String, dynamic>? produtoExistente}) {
    final nomeCtrl =
    TextEditingController(text: produtoExistente?['nome'] ?? '');
    final descCtrl =
    TextEditingController(text: produtoExistente?['descricao'] ?? '');
    final precoCtrl = TextEditingController(
      text: produtoExistente?['preco'] != null
          ? produtoExistente!['preco'].toString().replaceAll('.', ',')
          : '',
    );
    final precoClubeCtrl = TextEditingController(
      text: produtoExistente?['preco_clube'] != null
          ? produtoExistente!['preco_clube'].toString().replaceAll('.', ',')
          : '',
    );
    final estoqueCtrl = TextEditingController(
        text: produtoExistente?['estoque']?.toString() ?? '50');
    final imagemCtrl =
    TextEditingController(text: produtoExistente?['imagem_url'] ?? '');

    int? categoriaIdSelecionada = produtoExistente?['categoria_id'] ??
        (_categorias.isNotEmpty ? _categorias[0]['id'] : null);
    int? subcategoriaIdSelecionada = produtoExistente?['subcategoria_id'];

    String unidadeSelecionada = produtoExistente?['unidade'] ?? 'un';
    bool destaque = produtoExistente?['destaque'] ?? false;
    bool maisVendido = produtoExistente?['mais_vendido'] ?? false;
    bool salvandoModal = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final subcategoriasFiltradas = _subcategorias
                .where((sub) => sub['categoria_id'] == categoriaIdSelecionada)
                .toList();
            final String previewUrl = imagemCtrl.text.trim();

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              titlePadding: MediaQuery.sizeOf(context).width < 700
                  ? const EdgeInsets.fromLTRB(14, 14, 12, 10)
                  : const EdgeInsets.fromLTRB(22, 20, 16, 12),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          produtoExistente == null
                              ? Icons.add_box_outlined
                              : Icons.edit_note_rounded,
                          color: _corPrimaria,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        produtoExistente == null
                            ? 'Cadastrar Novo Produto'
                            : 'Editar Produto',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          color: _corDarkSlate,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              content: SizedBox(
                width: 620,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 16),
                      TextField(
                        controller: nomeCtrl,
                        decoration: _inputDecoration(
                            'Nome do Produto *', Icons.shopping_bag_outlined),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: _inputDecoration(
                            'Descrição', Icons.description_outlined),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: precoCtrl,
                              keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                              decoration: _inputDecoration(
                                  'Preço Normal (R\$) *',
                                  Icons.attach_money_rounded),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: precoClubeCtrl,
                              keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                              decoration: _inputDecoration(
                                  'Preço Clube (R\$)',
                                  Icons.workspace_premium_outlined),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: estoqueCtrl,
                              keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                              decoration: _inputDecoration(
                                  'Estoque *', Icons.inventory_2_outlined),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: unidadeSelecionada,
                              decoration: _inputDecoration(
                                  'Unidade de Medida', Icons.straighten_rounded),
                              items: const [
                                DropdownMenuItem(
                                    value: 'un', child: Text('Unidade (un)')),
                                DropdownMenuItem(
                                    value: 'kg',
                                    child: Text('Quilograma (kg)')),
                                DropdownMenuItem(
                                    value: 'g', child: Text('Gramas (g)')),
                                DropdownMenuItem(
                                    value: 'l', child: Text('Litros (l)')),
                              ],
                              onChanged: (val) => setStateModal(
                                      () => unidadeSelecionada = val ?? 'un'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: categoriaIdSelecionada,
                              decoration: _inputDecoration(
                                  'Categoria *', Icons.category_outlined),
                              items: _categorias
                                  .map<DropdownMenuItem<int>>((cat) {
                                return DropdownMenuItem<int>(
                                  value: cat['id'],
                                  child: Text(cat['nome']),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setStateModal(() {
                                  categoriaIdSelecionada = val;
                                  subcategoriaIdSelecionada = null;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<int?>(
                              initialValue: subcategoriaIdSelecionada,
                              decoration: _inputDecoration(
                                  'Subcategoria', Icons.segment_outlined),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text('Nenhuma / Geral',
                                      style: TextStyle(color: Colors.grey)),
                                ),
                                ...subcategoriasFiltradas
                                    .map<DropdownMenuItem<int?>>((sub) {
                                  return DropdownMenuItem<int?>(
                                    value: sub['id'],
                                    child: Text(sub['nome']),
                                  );
                                }),
                              ],
                              onChanged: (val) => setStateModal(
                                      () => subcategoriaIdSelecionada = val),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: imagemCtrl,
                              onChanged: (_) => setStateModal(() {}),
                              decoration: _inputDecoration(
                                'URL da Imagem do Produto',
                                Icons.image_outlined,
                                hint: 'https://...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border:
                              Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: previewUrl.isNotEmpty
                                  ? Image.network(
                                previewUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.broken_image_outlined,
                                  color: Color(0xFFDC2626),
                                  size: 20,
                                ),
                              )
                                  : const Icon(
                                Icons.image_search_outlined,
                                color: Color(0xFF94A3B8),
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: [
                            SwitchListTile(
                              activeThumbColor: Colors.white,
                              activeTrackColor: _corPrimaria,
                              title: const Text('Produto em Destaque',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700)),
                              subtitle: const Text(
                                'Exibir na seção de produtos em destaque na Home',
                                style: TextStyle(fontSize: 12),
                              ),
                              value: destaque,
                              onChanged: (val) =>
                                  setStateModal(() => destaque = val),
                            ),
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                            SwitchListTile(
                              activeThumbColor: Colors.white,
                              activeTrackColor: _corPrimaria,
                              title: const Text('Mais Vendido',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700)),
                              subtitle: const Text(
                                'Destacar selo de mais procurado pelos clientes',
                                style: TextStyle(fontSize: 12),
                              ),
                              value: maisVendido,
                              onChanged: (val) =>
                                  setStateModal(() => maisVendido = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actionsPadding: MediaQuery.sizeOf(context).width < 700
                  ? const EdgeInsets.fromLTRB(14, 8, 14, 14)
                  : const EdgeInsets.fromLTRB(22, 8, 22, 18),
              actions: [
                TextButton(
                  onPressed: salvandoModal
                      ? null
                      : () {
                    FocusScope.of(context).unfocus();
                    Navigator.pop(context);
                  },
                  child: const Text('Cancelar',
                      style: TextStyle(
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _corPrimaria,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: salvandoModal
                      ? null
                      : () async {
                    FocusScope.of(context).unfocus();

                    if (nomeCtrl.text.trim().isEmpty ||
                        precoCtrl.text.trim().isEmpty ||
                        categoriaIdSelecionada == null) {
                      _mostrarErro(
                          'Preencha os campos obrigatórios (Nome, Preço e Categoria).');
                      return;
                    }

                    final double? precoParsed = double.tryParse(
                        precoCtrl.text.replaceAll(',', '.'));
                    final double? precoClubeParsed =
                    precoClubeCtrl.text.trim().isNotEmpty
                        ? double.tryParse(
                        precoClubeCtrl.text.replaceAll(',', '.'))
                        : null;

                    if (precoParsed == null || precoParsed <= 0) {
                      _mostrarErro('Informe um preço válido.');
                      return;
                    }

                    setStateModal(() => salvandoModal = true);

                    final num estoqueParsed = num.tryParse(
                        estoqueCtrl.text.replaceAll(',', '.')) ??
                        50;

                    final payload = {
                      "nome": nomeCtrl.text.trim(),
                      "descricao": descCtrl.text.trim(),
                      "preco": precoParsed,
                      "preco_clube": precoClubeParsed,
                      "unidade": unidadeSelecionada,
                      "estoque": estoqueParsed,
                      "imagem_url": imagemCtrl.text.trim().isNotEmpty
                          ? imagemCtrl.text.trim()
                          : null,
                      "categoria_id": categoriaIdSelecionada,
                      "subcategoria_id": subcategoriaIdSelecionada,
                      "destaque": destaque,
                      "mais_vendido": maisVendido,
                      "ativo": true,
                    };

                    try {
                      final url = produtoExistente == null
                          ? '${widget.baseUrl}/admin/produtos/'
                          : '${widget.baseUrl}/admin/produtos/${produtoExistente['id']}';

                      final response = produtoExistente == null
                          ? await http.post(
                        Uri.parse(url),
                        headers: {
                          'Content-Type': 'application/json',
                          'Authorization':
                          'Bearer ${widget.token}',
                        },
                        body: jsonEncode(payload),
                      )
                          : await http.put(
                        Uri.parse(url),
                        headers: {
                          'Content-Type': 'application/json',
                          'Authorization':
                          'Bearer ${widget.token}',
                        },
                        body: jsonEncode(payload),
                      );

                      if (response.statusCode == 200 ||
                          response.statusCode == 201) {
                        if (!context.mounted) return;
                        Navigator.pop(context);
                        _mostrarSucesso('Produto salvo com sucesso!');
                        _carregarDados();
                      } else {
                        setStateModal(() => salvandoModal = false);
                        _mostrarErro('Erro ao salvar produto.');
                      }
                    } catch (e) {
                      setStateModal(() => salvandoModal = false);
                      _mostrarErro('Erro de conexão: $e');
                    }
                  },
                  icon: salvandoModal
                      ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2),
                  )
                      : const Icon(Icons.save_rounded, size: 18),
                  label: Text(
                    salvandoModal ? 'Salvando...' : 'Salvar Produto',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _mostrarSucesso(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  int get _totalProdutos => _produtos.length;
  int get _totalEstoqueCritico => _produtos
      .where((p) => (num.tryParse(p['estoque']?.toString() ?? '0') ?? 0) <= 5)
      .length;
  int get _totalOfertasClube => _produtos.where((p) {
    final rawClube = p['preco_clube'];
    if (rawClube == null) return false;
    final double val =
        double.tryParse(rawClube.toString().replaceAll(',', '.')) ?? 0.0;
    return val > 0;
  }).length;

  double get _valorTotalEstoque {
    double total = 0.0;
    for (var p in _produtos) {
      final double preco = double.tryParse(p['preco']?.toString() ?? '0') ?? 0.0;
      final double qtd =
          double.tryParse(p['estoque']?.toString() ?? '0') ?? 0.0;
      total += (preco * qtd);
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final produtosFiltrados = _produtos.where((p) {
      bool atendeBusca = true;
      if (_termoBusca.isNotEmpty) {
        final String nome = (p['nome'] ?? '').toString().toLowerCase();
        atendeBusca = nome.contains(_termoBusca.toLowerCase());
      }

      bool atendeCategoria = true;
      if (_categoriaFiltroId != null) {
        atendeCategoria = p['categoria_id'] == _categoriaFiltroId;
      }

      bool atendeClube = true;
      if (_filtroComClube) {
        final rawClube = p['preco_clube'];
        final double valClube = rawClube != null
            ? (double.tryParse(rawClube.toString().replaceAll(',', '.')) ?? 0.0)
            : 0.0;
        atendeClube = valClube > 0;
      }

      return atendeBusca && atendeCategoria && atendeClube;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // 1. CABEÇALHO INTERNO
          Container(
            padding: EdgeInsets.fromLTRB(
              MediaQuery.sizeOf(context).width < 700 ? 12 : 24,
              MediaQuery.sizeOf(context).width < 700 ? 10 : 16,
              MediaQuery.sizeOf(context).width < 700 ? 12 : 24,
              MediaQuery.sizeOf(context).width < 700 ? 10 : 16,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Gestão de Produtos',
                            style: TextStyle(
                              fontSize: MediaQuery.sizeOf(context).width < 700 ? 16 : 18,
                              fontWeight: FontWeight.w800,
                              color: _corDarkSlate,
                              letterSpacing: -0.3,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(20),
                              border:
                              Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Text(
                              '${produtosFiltrados.length} exibidos',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Organize preços, estoque, ofertas Clube Prime e curadoria visual do catálogo.',
                        style:
                        TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: _mostrarKpis
                          ? 'Ocultar indicadores'
                          : 'Mostrar indicadores',
                      child: InkWell(
                        onTap: () =>
                            setState(() => _mostrarKpis = !_mostrarKpis),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 38,
                          width: 38,
                          decoration: BoxDecoration(
                            color: _mostrarKpis
                                ? const Color(0xFFEFF6FF)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _mostrarKpis
                                  ? const Color(0xFFBFDBFE)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Icon(
                            _mostrarKpis
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: _corPrimaria,
                            size: 19,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Atualizar lista',
                      child: InkWell(
                        onTap: _isLoading ? null : _carregarDados,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 38,
                          width: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Icon(
                            Icons.refresh_rounded,
                            color: Color(0xFF334155),
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _corPrimaria,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      onPressed: () => _exibirFormularioProduto(),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text(
                        'Novo Produto',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // CORPO PRINCIPAL
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 10.0 : 20.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1360),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 2. CARDS KPIs
                      if (_mostrarKpis) ...[
                        _buildKpiGrid(),
                        SizedBox(height: MediaQuery.sizeOf(context).width < 700 ? 10 : 16),
                      ],

                      // 3. PAINEL DE BUSCA E FILTROS
                      Container(
                        padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 10 : 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: _corDarkSlate.withValues(alpha: 0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isCompact = constraints.maxWidth < 860;

                                final campoBusca = SizedBox(
                                  height: 42,
                                  child: TextField(
                                    controller: _buscaController,
                                    style: const TextStyle(
                                        fontSize: 13, color: Color(0xFF0F172A)),
                                    decoration: InputDecoration(
                                      hintText: 'Buscar produto por nome...',
                                      hintStyle: const TextStyle(
                                          color: Color(0xFF94A3B8),
                                          fontSize: 13),
                                      prefixIcon: const Icon(
                                          Icons.search_rounded,
                                          color: Color(0xFF64748B),
                                          size: 20),
                                      suffixIcon: _termoBusca.isNotEmpty
                                          ? IconButton(
                                        icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: Color(0xFF64748B)),
                                        onPressed: () {
                                          _buscaController.clear();
                                          setState(
                                                  () => _termoBusca = '');
                                        },
                                      )
                                          : null,
                                      filled: true,
                                      fillColor: const Color(0xFFF8FAFC),
                                      contentPadding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                            color: Color(0xFFE2E8F0)),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                            color: _corPrimaria, width: 1.5),
                                      ),
                                    ),
                                    onChanged: (valor) {
                                      setState(
                                              () => _termoBusca = valor.trim());
                                    },
                                  ),
                                );

                                final filtrosEspeciais = SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      FilterChip(
                                        avatar: Icon(
                                          Icons.workspace_premium_rounded,
                                          size: 16,
                                          color: _filtroComClube
                                              ? Colors.white
                                              : const Color(0xFFD97706),
                                        ),
                                        label: Text(_filtroComClube
                                            ? 'Com Preço Clube ($_totalOfertasClube)'
                                            : 'Apenas Preço Clube'),
                                        selected: _filtroComClube,
                                        selectedColor: const Color(0xFFD97706),
                                        backgroundColor:
                                        const Color(0xFFFFFBEB),
                                        side: BorderSide(
                                          color: _filtroComClube
                                              ? const Color(0xFFD97706)
                                              : const Color(0xFFFDE68A),
                                        ),
                                        labelStyle: TextStyle(
                                          color: _filtroComClube
                                              ? Colors.white
                                              : const Color(0xFF92400E),
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                            BorderRadius.circular(10)),
                                        showCheckmark: false,
                                        onSelected: (selected) {
                                          setState(
                                                  () => _filtroComClube = selected);
                                        },
                                      ),
                                      const SizedBox(width: 8),
                                      FilterChip(
                                        avatar: Icon(
                                          Icons.image_not_supported_outlined,
                                          size: 16,
                                          color: _filtroSemFoto
                                              ? Colors.white
                                              : _corPrimaria,
                                        ),
                                        label: const Text(
                                            'Apenas Sem Foto / Pendentes'),
                                        selected: _filtroSemFoto,
                                        selectedColor: _corPrimaria,
                                        backgroundColor:
                                        const Color(0xFFEFF6FF),
                                        side: BorderSide(
                                          color: _filtroSemFoto
                                              ? _corPrimaria
                                              : const Color(0xFFBFDBFE),
                                        ),
                                        labelStyle: TextStyle(
                                          color: _filtroSemFoto
                                              ? Colors.white
                                              : const Color(0xFF1D4ED8),
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                            BorderRadius.circular(10)),
                                        showCheckmark: false,
                                        onSelected: (selected) {
                                          setState(
                                                  () => _filtroSemFoto = selected);
                                          _carregarDados();
                                        },
                                      ),
                                    ],
                                  ),
                                );

                                if (isCompact) {
                                  return Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                    children: [
                                      campoBusca,
                                      const SizedBox(height: 10),
                                      filtrosEspeciais,
                                    ],
                                  );
                                }

                                return Row(
                                  children: [
                                    Expanded(child: campoBusca),
                                    const SizedBox(width: 14),
                                    filtrosEspeciais,
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 12),

                            // Pílulas de Categorias
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _buildPillCategoria(
                                      label: 'Todas',
                                      selecionado: _categoriaFiltroId == null,
                                      onTap: () => setState(
                                              () => _categoriaFiltroId = null),
                                    ),
                                    ..._categorias.map((cat) {
                                      return _buildPillCategoria(
                                        label: cat['nome'],
                                        selecionado:
                                        _categoriaFiltroId == cat['id'],
                                        onTap: () => setState(() =>
                                        _categoriaFiltroId = cat['id']),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 4. LISTAGEM DE PRODUTOS (TABELA DESKTOP / CARDS MOBILE)
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                color: _corDarkSlate.withValues(alpha: 0.025),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: _isLoading
                              ? Center(
                            child: CircularProgressIndicator(
                                color: _corPrimaria),
                          )
                              : produtosFiltrados.isEmpty
                              ? Center(
                            child: Column(
                              mainAxisAlignment:
                              MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius:
                                    BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                      Icons.search_off_rounded,
                                      size: 38,
                                      color: Color(0xFF94A3B8)),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Nenhum produto encontrado com os filtros aplicados.',
                                  style: TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          )
                              : LayoutBuilder(
                            builder: (context, constraints) {
                              final isDesktop =
                                  constraints.maxWidth >= 820;

                              return Column(
                                children: [
                                  if (isDesktop)
                                    Container(
                                      padding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 12),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFF8FAFC),
                                        borderRadius:
                                        BorderRadius.vertical(
                                            top: Radius.circular(
                                                16)),
                                        border: Border(
                                          bottom: BorderSide(
                                              color:
                                              Color(0xFFE2E8F0)),
                                        ),
                                      ),
                                      child: const Row(
                                        children: [
                                          Expanded(
                                            flex: 4,
                                            child: Text(
                                              'PRODUTO & SETOR',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight:
                                                FontWeight.w800,
                                                color:
                                                Color(0xFF64748B),
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              'PREÇO / CLUBE',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight:
                                                FontWeight.w800,
                                                color:
                                                Color(0xFF64748B),
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 145,
                                            child: Text(
                                              'ESTOQUE',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight:
                                                FontWeight.w800,
                                                color:
                                                Color(0xFF64748B),
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 110,
                                            child: Text(
                                              'AÇÕES',
                                              textAlign:
                                              TextAlign.right,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight:
                                                FontWeight.w800,
                                                color:
                                                Color(0xFF64748B),
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Expanded(
                                    child: ListView.separated(
                                      itemCount:
                                      produtosFiltrados.length,
                                      separatorBuilder: (context,
                                          index) =>
                                      const Divider(
                                          height: 1,
                                          color:
                                          Color(0xFFF1F5F9)),
                                      itemBuilder: (context, index) {
                                        final produto =
                                        Map<String, dynamic>.from(
                                            produtosFiltrados[
                                            index] as Map);
                                        return isDesktop
                                            ? _buildLinhaProdutoDesktop(
                                            produto)
                                            : _buildLinhaProdutoMobile(
                                            produto);
                                      },
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillCategoria({
    required String label,
    required bool selecionado,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selecionado ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selecionado
                ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color:
              selecionado ? _corDarkSlate : const Color(0xFF64748B),
              fontWeight: selecionado ? FontWeight.w700 : FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarProduto(String imgUrl, bool semFoto) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: !semFoto
                ? Image.network(
              imgUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.broken_image_outlined,
                  color: Color(0xFF94A3B8),
                  size: 20),
            )
                : const Icon(Icons.add_a_photo_outlined,
                color: Color(0xFF94A3B8), size: 20),
          ),
        ),
        if (semFoto)
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(2.5),
              decoration: const BoxDecoration(
                color: Color(0xFFDC2626),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.priority_high,
                  size: 8, color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _buildLinhaProdutoDesktop(Map<String, dynamic> produto) {
    final double preco =
        double.tryParse(produto['preco']?.toString() ?? '0') ?? 0.0;
    final double? precoClube = produto['preco_clube'] != null
        ? double.tryParse(produto['preco_clube'].toString().replaceAll(',', '.'))
        : null;
    final num estoque = num.tryParse(produto['estoque']?.toString() ?? '0') ?? 0;
    final bool estoqueCritico = estoque <= 5;
    final String imgUrl = produto['imagem_url'] ?? '';
    final bool semFoto = imgUrl.isEmpty || imgUrl.contains('6tJyuYb.png');
    final bool destaque = produto['destaque'] == true;
    final bool maisVendido = produto['mais_vendido'] == true;

    return InkWell(
      onTap: () => _exibirFormularioProduto(produtoExistente: produto),
      hoverColor: const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            // Coluna 1: Imagem + Nome + Setor + Selos
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  _buildAvatarProduto(imgUrl, semFoto),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          produto['nome'] ?? 'Produto',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: _corDarkSlate,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              produto['categoria'] ?? 'Geral',
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFF64748B)),
                            ),
                            if (destaque)
                              _buildMiniTag('Destaque', const Color(0xFF2563EB),
                                  const Color(0xFFEFF6FF)),
                            if (maisVendido)
                              _buildMiniTag('Mais Vendido',
                                  const Color(0xFF7C3AED), const Color(0xFFF5F3FF)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Coluna 2: Preço Normal e Clube
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatoMoeda.format(preco),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _corDarkSlate,
                      fontSize: 13.5,
                    ),
                  ),
                  if (precoClube != null && precoClube > 0) ...[
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Text(
                        'Clube: ${_formatoMoeda.format(precoClube)}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Coluna 3: Estoque
            SizedBox(
              width: 145,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: estoqueCritico
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: estoqueCritico
                          ? const Color(0xFFFECACA)
                          : const Color(0xFFA7F3D0),
                    ),
                  ),
                  child: Text(
                    '$estoque ${produto['unidade'] ?? 'un'}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: estoqueCritico
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF059669),
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ),
            ),

            // Coluna 4: Ações
            SizedBox(
              width: 110,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Tooltip(
                    message: 'Editar produto',
                    child: InkWell(
                      onTap: () =>
                          _exibirFormularioProduto(produtoExistente: produto),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.edit_outlined,
                            color: _corPrimaria, size: 17),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Excluir produto',
                    child: InkWell(
                      onTap: () =>
                          _deletarProduto(produto['id'], produto['nome']),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.delete_outline_rounded,
                            color: Color(0xFFDC2626), size: 17),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinhaProdutoMobile(Map<String, dynamic> produto) {
    final double preco =
        double.tryParse(produto['preco']?.toString() ?? '0') ?? 0.0;
    final double? precoClube = produto['preco_clube'] != null
        ? double.tryParse(produto['preco_clube'].toString().replaceAll(',', '.'))
        : null;
    final num estoque = num.tryParse(produto['estoque']?.toString() ?? '0') ?? 0;
    final bool estoqueCritico = estoque <= 5;
    final String imgUrl = produto['imagem_url'] ?? '';
    final bool semFoto = imgUrl.isEmpty || imgUrl.contains('6tJyuYb.png');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAvatarProduto(imgUrl, semFoto),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  produto['nome'] ?? 'Produto',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: _corDarkSlate,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    Text(
                      _formatoMoeda.format(preco),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _corDarkSlate,
                        fontSize: 13,
                      ),
                    ),
                    if (precoClube != null && precoClube > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Text(
                          'Clube: ${_formatoMoeda.format(precoClube)}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Setor: ${produto['categoria'] ?? 'Geral'}',
                  style:
                  const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: estoqueCritico
                            ? const Color(0xFFFEF2F2)
                            : const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: estoqueCritico
                              ? const Color(0xFFFECACA)
                              : const Color(0xFFA7F3D0),
                        ),
                      ),
                      child: Text(
                        'Estoque: $estoque ${produto['unidade'] ?? 'un'}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: estoqueCritico
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF059669),
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 30,
                          width: 30,
                          child: IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFEFF6FF),
                              padding: EdgeInsets.zero,
                            ),
                            icon: Icon(Icons.edit_outlined,
                                color: _corPrimaria, size: 16),
                            onPressed: () => _exibirFormularioProduto(
                                produtoExistente: produto),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 30,
                          width: 30,
                          child: IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFFEF2F2),
                              padding: EdgeInsets.zero,
                            ),
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: Color(0xFFDC2626), size: 16),
                            onPressed: () =>
                                _deletarProduto(produto['id'], produto['nome']),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniTag(String texto, Color corTexto, Color corFundo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: corFundo,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: corTexto,
        ),
      ),
    );
  }

  Widget _buildKpiGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isPequeno = constraints.maxWidth < 920;
        final cards = [
          _buildKpiCard(
            'Total Cadastrados',
            '$_totalProdutos itens',
            'Produtos ativos no catálogo',
            Icons.inventory_2_rounded,
            _corPrimaria,
            const Color(0xFFEFF6FF),
          ),
          _buildKpiCard(
            'Ofertas Clube',
            '$_totalOfertasClube ofertas',
            'Com preço especial ativado',
            Icons.workspace_premium_rounded,
            const Color(0xFFD97706),
            const Color(0xFFFEF3C7),
          ),
          _buildKpiCard(
            'Estoque Crítico',
            '$_totalEstoqueCritico itens',
            'Produtos com ≤ 5 unidades',
            Icons.warning_amber_rounded,
            const Color(0xFFDC2626),
            const Color(0xFFFEF2F2),
          ),
          _buildKpiCard(
            'Valor em Estoque',
            _formatoMoeda.format(_valorTotalEstoque),
            'Patrimônio total estimado',
            Icons.account_balance_wallet_rounded,
            const Color(0xFF059669),
            const Color(0xFFECFDF5),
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
              Row(
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 14),
            Expanded(child: cards[1]),
            const SizedBox(width: 14),
            Expanded(child: cards[2]),
            const SizedBox(width: 14),
            Expanded(child: cards[3]),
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
            color: _corDarkSlate.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: _corDarkSlate,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}