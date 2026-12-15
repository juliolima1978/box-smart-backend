import 'package:flutter/material.dart';
import '../services/cart_observacoes_service.dart';

class SeletorCorteHelper {
  static const List<String> opcoesPadrao = [
    'Peça inteira',
    'Em bifes',
    'Moído',
    'Em cubos',
    'Em tiras (Strogonoff)',
    'Para panela',
  ];

  /// Verifica se o produto pertence ao açougue
  static bool ehProdutoAcougue(Map<String, dynamic> prod) {
    final categoria = (prod['categoria'] ?? prod['departamento'] ?? '')
        .toString()
        .toLowerCase();
    final nome = (prod['nome'] ?? '').toString().toLowerCase();
    if (nome.contains('picanha') || nome.contains('fraldinha') || nome.contains('ancho')) {
      return false;
    }

    if (categoria.contains('açougue') ||
        categoria.contains('acougue') ||
        categoria.contains('carnes') ||
        categoria.contains('bovino') ||
        categoria.contains('suíno') ||
        categoria.contains('suino') ||
        categoria.contains('aves')) {
      return true;
    }

    const palavrasChave = [
      'patinho',
      'alcatra',
      'contra filé',
      'contra-filé',
      'contrafile',
      'coxão mole',
      'coxão duro',
      'maminha',
      'picanha',
      'fraldinha',
      'acém',
      'músculo',
      'costela',
      'filé mignon',
      'cupim',
      'lagarto',
      'paleta',
      'peito de frango',
      'coxa',
      'sobrecoxa',
      'lombo',
      'pernil',
      'bisteca',
      'carne',
    ];

    return palavrasChave.any((p) => nome.contains(p));
  }

  /// Abre o modal para escolher o corte e salva no CartObservacoesService.
  /// Retorna o corte escolhido (ou null se o usuário cancelar).
  static Future<String?> selecionarCorte(
      BuildContext context, {
        required Map<String, dynamic> produto,
      }) async {
    final int prodId = int.tryParse(
      produto['id']?.toString() ?? produto['codigo']?.toString() ?? '',
    ) ??
        0;
    final String nomeProduto = (produto['nome'] ?? 'Carne').toString();

    String selecionada =
        CartObservacoesService.obterCorte(prodId) ?? opcoesPadrao.first;
    final TextEditingController customController = TextEditingController(
      text: opcoesPadrao.contains(selecionada) ? '' : selecionada,
    );

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.content_cut_rounded,
                          color: Colors.redAccent, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Como deseja o corte?',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx, null),
                      ),
                    ],
                  ),
                  Text(
                    nomeProduto,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: opcoesPadrao.map((opcao) {
                      final bool ativo = selecionada == opcao;
                      return ChoiceChip(
                        label: Text(opcao),
                        selected: ativo,
                        selectedColor: Colors.red.shade100,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight:
                          ativo ? FontWeight.bold : FontWeight.normal,
                          color: ativo ? Colors.red.shade900 : Colors.black87,
                        ),
                        onSelected: (_) {
                          setModalState(() {
                            selecionada = opcao;
                            customController.clear();
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: customController,
                    decoration: const InputDecoration(
                      labelText: 'Outro corte / observação (opcional)',
                      hintText: 'Ex: Bifes finos sem gordura',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    style: const TextStyle(fontSize: 13),
                    onChanged: (val) {
                      setModalState(() {
                        if (val.trim().isNotEmpty) {
                          selecionada = val.trim();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        final corteFinal = customController.text.trim().isNotEmpty
                            ? customController.text.trim()
                            : selecionada;

                        if (prodId > 0) {
                          CartObservacoesService.definirCorte(
                              prodId, corteFinal);
                        }
                        Navigator.pop(ctx, corteFinal);
                      },
                      child: const Text(
                        'Confirmar Corte e Adicionar',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}