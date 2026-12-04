import 'package:flutter/material.dart';
import '../main.dart';
import '../services/cart_observacoes_service.dart';

class SeletorMaturacaoModal extends StatefulWidget {
  final int produtoId;
  final String nomeProduto;
  final int totalUnidades;

  const SeletorMaturacaoModal({
    super.key,
    required this.produtoId,
    required this.nomeProduto,
    required this.totalUnidades,
  });

  /// Helper para identificar produtos de hortifrúti onde o ponto de maturação importa
  static bool ehHortifrutiMaturavel(Map<String, dynamic> prod) {
    final String nome = (prod['nome'] ?? '').toString().toLowerCase();

    const palavrasChave = [
      'tomate',
      'banana',
      'abacate',
      'mamão',
      'mamao',
      'manga',
      'goiaba',
      'pera',
      'pêra',
      'caqui',
      'ameixa',
      'pêssego',
      'pessego',
      'kiwi',
      'melão',
      'melao',
    ];

    if (palavrasChave.any((p) => nome.contains(p))) return true;
    return false;
  }

  /// Abre o modal e retorna true se houve alteração na observação
  static Future<bool> abrir(
      BuildContext context, {
        required int produtoId,
        required String nomeProduto,
        required int totalUnidades,
      }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SeletorMaturacaoModal(
        produtoId: produtoId,
        nomeProduto: nomeProduto,
        totalUnidades: totalUnidades > 0 ? totalUnidades : 1,
      ),
    );
    return result == true;
  }

  @override
  State<SeletorMaturacaoModal> createState() => _SeletorMaturacaoModalState();
}

class _SeletorMaturacaoModalState extends State<SeletorMaturacaoModal> {
  int _maduros = 0;
  int _aoPonto = 0;
  int _verdes = 0;
  final TextEditingController _obsExtraController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carregarObservacaoExistente();
  }

  @override
  void dispose() {
    _obsExtraController.dispose();
    super.dispose();
  }

  void _carregarObservacaoExistente() {
    final obsAtual = CartObservacoesService.obterCorte(widget.produtoId) ?? '';
    if (obsAtual.isEmpty) return;

    final matchMaduros = RegExp(r'(\d+)\s*mais madur').firstMatch(obsAtual);
    final matchAoPonto = RegExp(r'(\d+)\s*ao ponto').firstMatch(obsAtual);
    final matchVerdes = RegExp(r'(\d+)\s*mais verd').firstMatch(obsAtual);

    if (matchMaduros != null) {
      _maduros = int.tryParse(matchMaduros.group(1)!) ?? 0;
    }
    if (matchAoPonto != null) {
      _aoPonto = int.tryParse(matchAoPonto.group(1)!) ?? 0;
    }
    if (matchVerdes != null) {
      _verdes = int.tryParse(matchVerdes.group(1)!) ?? 0;
    }

    final soma = _maduros + _aoPonto + _verdes;
    if (soma > widget.totalUnidades) {
      _maduros = 0;
      _aoPonto = 0;
      _verdes = 0;
    }
  }

  int get _totalSelecionado => _maduros + _aoPonto + _verdes;
  int get _restante => (widget.totalUnidades - _totalSelecionado).clamp(0, 999);

  void _aplicarPredefinicao(String tipo) {
    setState(() {
      final total = widget.totalUnidades;
      if (tipo == 'todos_maduros') {
        _maduros = total;
        _aoPonto = 0;
        _verdes = 0;
      } else if (tipo == 'todos_verdes') {
        _maduros = 0;
        _aoPonto = 0;
        _verdes = total;
      } else if (tipo == 'meio_a_meio') {
        _maduros = (total / 2).ceil();
        _verdes = total - _maduros;
        _aoPonto = 0;
      }
    });
  }

  void _salvar() {
    final List<String> partes = [];
    if (_maduros > 0) {
      partes.add('$_maduros ${_maduros == 1 ? 'mais maduro' : 'mais maduros'}');
    }
    if (_aoPonto > 0) {
      partes.add('$_aoPonto ao ponto');
    }
    if (_verdes > 0) {
      partes.add('$_verdes ${_verdes == 1 ? 'mais verde' : 'mais verdes'}');
    }

    if (partes.isNotEmpty && _restante > 0) {
      partes.add('$_restante padrão');
    }

    final extra = _obsExtraController.text.trim();
    String textoFinal = '';

    if (partes.isNotEmpty) {
      textoFinal = 'Maturação: ${partes.join(', ')}';
    }
    if (extra.isNotEmpty) {
      textoFinal = textoFinal.isEmpty ? extra : '$textoFinal ($extra)';
    }

    CartObservacoesService.definirCorte(widget.produtoId, textoFinal);
    Navigator.pop(context, true);
  }

  void _limparPreferencia() {
    CartObservacoesService.removerCorte(widget.produtoId);
    Navigator.pop(context, true);
  }

  Widget _buildBotaoCircular({
    required IconData icone,
    required bool habilitado,
    required Color corAtiva,
    required VoidCallback onTap,
  }) {
    final cor = habilitado ? corAtiva : Colors.grey.shade400;
    return InkWell(
      onTap: habilitado ? onTap : null,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: cor, width: 1.6),
          color: habilitado ? cor.withOpacity(0.08) : Colors.transparent,
        ),
        child: Icon(icone, size: 18, color: cor),
      ),
    );
  }

  Widget _buildLinhaContador({
    required String titulo,
    required String subtitulo,
    required Color corBadge,
    required int valor,
    required VoidCallback onDecrementar,
    required VoidCallback onIncrementar,
  }) {
    final bool podeIncrementar = _totalSelecionado < widget.totalUnidades;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: valor > 0 ? corBadge.withOpacity(0.6) : Colors.grey.shade200,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: corBadge, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitulo,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Row(
            children: [
              _buildBotaoCircular(
                icone: Icons.remove,
                habilitado: valor > 0,
                corAtiva: Colors.grey.shade700,
                onTap: onDecrementar,
              ),
              SizedBox(
                width: 32,
                child: Text(
                  '$valor',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _buildBotaoCircular(
                icone: Icons.add,
                habilitado: podeIncrementar,
                corAtiva: AppColors.primaria,
                onTap: onIncrementar,
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: bottomInset > 0 ? bottomInset + 16 : 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Ponto de maturação • ${widget.nomeProduto}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primariaMuitoClara,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_totalSelecionado / ${widget.totalUnidades} un',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaria,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Divida as ${widget.totalUnidades} unidades conforme sua preferência para o separador:',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),

              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: const Text(
                      'Todos mais maduros',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => _aplicarPredefinicao('todos_maduros'),
                  ),
                  if (widget.totalUnidades >= 2)
                    ActionChip(
                      label: const Text(
                        'Meio a meio',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _aplicarPredefinicao('meio_a_meio'),
                    ),
                  ActionChip(
                    label: const Text(
                      'Todos mais verdes',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => _aplicarPredefinicao('todos_verdes'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              _buildLinhaContador(
                titulo: 'Mais maduros',
                subtitulo: 'Prontos para consumo imediato',
                corBadge: Colors.orange.shade700,
                valor: _maduros,
                onDecrementar: () => setState(() => _maduros--),
                onIncrementar: () => setState(() => _maduros++),
              ),
              _buildLinhaContador(
                titulo: 'Ao ponto',
                subtitulo: 'Maturação intermediária',
                corBadge: Colors.amber.shade600,
                valor: _aoPonto,
                onDecrementar: () => setState(() => _aoPonto--),
                onIncrementar: () => setState(() => _aoPonto++),
              ),
              _buildLinhaContador(
                titulo: 'Mais verdes',
                subtitulo: 'Para durar mais dias na semana',
                corBadge: Colors.green.shade600,
                valor: _verdes,
                onDecrementar: () => setState(() => _verdes--),
                onIncrementar: () => setState(() => _verdes++),
              ),

              const SizedBox(height: 6),
              TextField(
                controller: _obsExtraController,
                decoration: InputDecoration(
                  labelText: 'Observação adicional (opcional)',
                  hintText: 'Ex: Sem machucados, tamanho médio...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  if (CartObservacoesService.obterCorte(widget.produtoId) !=
                      null)
                    TextButton(
                      onPressed: _limparPreferencia,
                      child: const Text(
                        'Limpar',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  const Spacer(),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaria,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _salvar,
                    child: const Text(
                      'Confirmar Preferência',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}