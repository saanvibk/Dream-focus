import '../models/focus_session.dart';
import 'supabase_config.dart';
import 'wallet_service.dart';

class FocusStorage {
  Future<List<FocusSession>> loadSessions() async {
    final user = currentSupabaseUser;
    if (user == null) return [];
    final rows = <Map<String, dynamic>>[];
    // Crop planting timestamps use the entire focus history, including
    // accounts that have exceeded PostgREST's first page.
    const limit = 500;
    while (true) {
      final page = await supabase
          .from('focus_sessions')
          .select()
          .eq('user_id', user.id)
          .order('end_time', ascending: false)
          .order('id')
          .range(rows.length, rows.length + limit - 1);
      rows.addAll(page);
      if (page.length < limit) break;
    }
    return rows
        .map<FocusSession>(
          (row) => FocusSession(
            id: row['id'] as String,
            date: DateTime.parse(row['start_time'] as String).toLocal(),
            startTime: DateTime.parse(row['start_time'] as String).toLocal(),
            endTime: DateTime.parse(row['end_time'] as String).toLocal(),
            focusedSeconds: row['duration_seconds'] as int,
            coinsEarned: row['coins_earned'] as int,
            completed: true,
          ),
        )
        .toList();
  }

  Future<int> loadBalance() async {
    return WalletService().loadBalance();
  }

  Future<int> saveSession(FocusSession session) async {
    final user = currentSupabaseUser;
    if (user == null) {
      throw StateError('Authentication required to save a focus session.');
    }
    final result = await supabase.rpc(
      'complete_focus_session',
      params: {
        'p_start_time': session.startTime.toUtc().toIso8601String(),
        'p_end_time': session.endTime.toUtc().toIso8601String(),
        'p_duration_seconds': session.focusedSeconds,
      },
    );
    final payload = result is Map ? result : const <String, dynamic>{};
    // The migration returns the balance. During a rolling deployment the
    // older RPC may still return the inserted session; read the wallet back
    // rather than retrying and potentially rewarding the session twice.
    final balance = payload['new_balance'] is num
        ? (payload['new_balance'] as num).toInt()
        : await loadBalance();
    return balance;
  }
}
