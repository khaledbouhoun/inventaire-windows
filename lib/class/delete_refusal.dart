/// Message shown when the server refuses to delete a catalog item.
///
/// The server answers 409 `in_use` when a product, an emplacement or a round
/// is still referenced, and changes nothing. `usage` counts the references,
/// e.g. `{"invontaie": 4, "gestqr": 1}`.
String deleteRefusalMessage(String item, int statusCode, dynamic body) {
  if (statusCode == 409 && body is Map && body['code'] == 'self_delete') {
    return 'Suppression refusée : vous ne pouvez pas supprimer votre propre compte.';
  }
  if (statusCode == 409 && body is Map && body['code'] == 'last_admin') {
    return 'Suppression refusée : c\'est le dernier administrateur.';
  }
  if (statusCode == 409 && body is Map && body['code'] == 'in_use') {
    final usage = body['usage'];
    final parts = <String>[];
    if (usage is Map) {
      const labels = {
        'invontaie': 'ligne(s) d\'inventaire',
        'gestqr': 'enregistrement(s) QR',
        'users': 'utilisateur(s)',
      };
      usage.forEach((table, count) {
        parts.add('$count ${labels[table] ?? table}');
      });
    }
    final detail = parts.isEmpty ? '' : ' par ${parts.join(', ')}';
    return 'Suppression refusée : $item est encore utilisé$detail. Rien n\'a été supprimé.';
  }
  if (statusCode == 403) return 'Suppression refusée : droits administrateur requis.';
  if (statusCode == 404) return 'Introuvable : $item a déjà été supprimé.';
  final message = body is Map ? body['message'] : null;
  return 'Impossible de supprimer $item (code $statusCode)${message is String && message.isNotEmpty ? ' : $message' : ''}.';
}
