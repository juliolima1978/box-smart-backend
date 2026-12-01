class CartObservacoesService {
  static final Map<int, String> _observacoes = {};

  static void definirCorte(int produtoId, String? corte) {
    if (corte == null || corte.trim().isEmpty) {
      _observacoes.remove(produtoId);
    } else {
      _observacoes[produtoId] = corte.trim();
    }
  }

  static String? obterCorte(int produtoId) {
    return _observacoes[produtoId];
  }

  static void removerCorte(int produtoId) {
    _observacoes.remove(produtoId);
  }

  static void limparTudo() {
    _observacoes.clear();
  }
}