import 'dart:convert';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api_client.dart';
import '../data/models.dart';
import '../providers/app_providers.dart';
import 'common.dart';

class DiagnosticRouteArgs {
  const DiagnosticRouteArgs(this.motorcycle, this.component, this.session);
  final Motorcycle motorcycle;
  final DiagnosticComponent component;
  final DiagnosticSession session;
}

class DiagnosticInterviewScreen extends ConsumerStatefulWidget {
  const DiagnosticInterviewScreen({super.key, required this.args});
  final DiagnosticRouteArgs args;

  @override
  ConsumerState<DiagnosticInterviewScreen> createState() =>
      _DiagnosticInterviewScreenState();
}

class _DiagnosticInterviewScreenState
    extends ConsumerState<DiagnosticInterviewScreen> {
  late DiagnosticSession _session;
  DiagnosticQuestion? _question;
  final _freeText = TextEditingController();
  String? _selectedAnswer;
  String? _error;
  bool _busy = false;
  bool _finished = false;
  int _step = 1;

  @override
  void initState() {
    super.initState();
    _session = widget.args.session;
    _question = _initialQuestion(_session);
    _step = _stepFor(_question);
  }

  @override
  void dispose() {
    _freeText.dispose();
    super.dispose();
  }

  /// The API is the only source of question identity: every submitted ID must
  /// belong to the persisted session. A question without an API ID is never
  /// shown as answerable, because the backend would reject it.
  DiagnosticQuestion? _initialQuestion(DiagnosticSession session) {
    final current = session.currentQuestion;
    if (current != null && current.id.isNotEmpty) return current;
    final unanswered = session.questions
        .where((question) => !question.answered && question.id.isNotEmpty)
        .toList()
      ..sort((a, b) => (a.sequence ?? 0).compareTo(b.sequence ?? 0));
    return unanswered.isEmpty ? null : unanswered.first;
  }

  int _stepFor(DiagnosticQuestion? question) {
    final sequence = question?.sequence;
    if (question?.isFollowUp != true && sequence != null && sequence > 0) {
      return sequence;
    }
    return _step;
  }

  String get _answer {
    final question = _question;
    if (question == null) return '';
    return question.answerType == 'free_text' || question.options.isEmpty
        ? _freeText.text.trim()
        : (_selectedAnswer ?? '');
  }

  Future<void> _reloadSession() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final refreshed = await ref
          .read(motorRepositoryProvider)
          .diagnosticSession(_session.id);
      if (!mounted) return;
      _session = refreshed;
      final next = _initialQuestion(refreshed);
      if (_isCompleted(refreshed)) {
        setState(() => _finished = true);
        context.pushReplacement('/diagnostics/${Uri.encodeComponent(_session.id)}/result');
        return;
      }
      if (next != null) {
        _question = next;
        _step = _stepFor(next);
        _selectedAnswer = null;
        _freeText.clear();
      } else {
        _error = _pendingMessage(refreshed);
      }
      setState(() {});
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = ApiClient.toApiException(error).message,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Explains a session that is stored but has neither a next question nor a
  /// result, without claiming that an analysis exists.
  String _pendingMessage(DiagnosticSession session) {
    final unanswered = session.questions.where((question) => !question.answered);
    if (unanswered.isEmpty) {
      return 'Semua pertanyaan sudah dijawab dan tersimpan, tetapi hasil analisis belum tersedia. Sesi tidak dibuang; coba muat ulang lagi nanti.';
    }
    return 'Jawaban tersimpan, tetapi API belum mengirim pertanyaan berikutnya. Coba muat ulang sesi.';
  }

  Future<void> _submit() async {
    if (_question == null || _question!.id.isEmpty) {
      setState(() => _error = 'Pertanyaan belum tersedia dari API. Jawaban dan sesi tetap aman; coba muat ulang sesi.');
      return;
    }
    if (_answer.isEmpty) {
      setState(() => _error = 'Pilih atau isi jawaban sebelum melanjutkan.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(motorRepositoryProvider)
          .answerDiagnostic(
            _session.id,
            questionId: _question!.id,
            answerValue: _question!.options.isNotEmpty ? _answer : null,
            answerText: _question!.options.isEmpty ? _answer : null,
          );
      _session = response.id.isEmpty
          ? DiagnosticSession(
              id: _session.id,
              status: response.status,
              currentQuestion: response.currentQuestion,
              followUpCount: response.followUpCount,
              result: response.result,
            )
          : response;
      if (!mounted) return;
      if (_isCompleted(response)) {
        setState(() => _finished = true);
        context.pushReplacement('/diagnostics/${Uri.encodeComponent(_session.id)}/result');
        return;
      }

      // The API returns the authoritative next question (`nextQuestion`), or a
      // result when the session is finished. Never advance using local
      // questionnaire IDs: those IDs do not exist in the persisted session and
      // the backend would reject them.
      final next = response.currentQuestion;
      if (next != null && next.id.isNotEmpty) {
        _question = next;
        _step = _stepFor(next);
      } else {
        // No next question in the answer response (for example the AI provider
        // is not configured yet). Re-read persisted state instead of inventing
        // a follow-up or an analysis.
        final refreshed = await ref
            .read(motorRepositoryProvider)
            .diagnosticSession(_session.id);
        if (!mounted) return;
        _session = refreshed;
        if (_isCompleted(refreshed)) {
          setState(() => _finished = true);
          context.pushReplacement('/diagnostics/${Uri.encodeComponent(_session.id)}/result');
          return;
        }
        final resumed = _initialQuestion(refreshed);
        if (resumed == null) {
          setState(() {
            _error =
                'Jawaban tersimpan, tetapi API belum mengirim pertanyaan berikutnya atau hasil. Coba lagi untuk memuat sesi.';
            _busy = false;
          });
          return;
        }
        _question = resumed;
        _step = _stepFor(resumed);
      }
      _selectedAnswer = null;
      _freeText.clear();
      setState(() {});
    } catch (error) {
      final apiError = ApiClient.toApiException(error);
      // The backend persists the answer before calling the AI provider, so a
      // 503 (provider not configured / unavailable) means the answer is safe
      // while only the next step is missing. Other failures may not be saved.
      final answerSaved = apiError.statusCode == 503;
      setState(
        () => _error = answerSaved
            ? '${apiError.message}\nJawaban sudah tersimpan pada sesi ini. Muat ulang sesi untuk melanjutkan.'
            : '${apiError.message}\nJawaban belum tentu tersimpan. Coba kirim ulang jawaban pada sesi yang sama.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isCompleted(DiagnosticSession session) =>
      session.status == 'completed' ||
      session.status == 'needs_review' ||
      session.result != null;

  @override
  Widget build(BuildContext context) {
    if (_finished)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final question = _question;
    if (question == null) {
      // No API-authored question yet: never render a locally invented one,
      // because its ID cannot be submitted to the session.
      return PageScaffold(
        title: widget.args.component.name,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error ??
                      'Pertanyaan dari API belum tersedia untuk sesi ini. Sesi dan jawaban tetap tersimpan.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _reloadSession,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Muat ulang sesi'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final basic = _session.questions.where((q) => !q.isFollowUp).length;
    final total = basic > 0 ? basic : widget.args.component.questions.length;
    final isBaseline = !question.isFollowUp;
    final displayedStep = isBaseline
        ? _step
        : total + _session.followUpCount + 1;
    return PageScaffold(
      title: widget.args.component.name,
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.args.motorcycle.title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isBaseline
                        ? 'Pertanyaan dasar $displayedStep dari $total'
                        : 'Pertanyaan lanjutan dari API',
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: isBaseline
                        ? (displayedStep / total).clamp(0.0, 1.0)
                        : 1,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            question.text,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          if (question.options.isNotEmpty)
            ...question.options.map(
              (option) => Card(
                child: RadioListTile<String>(
                  value: option,
                  groupValue: _selectedAnswer,
                  title: Text(option),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() {
                          _selectedAnswer = value;
                          _error = null;
                        }),
                ),
              ),
            )
          else
            TextField(
              controller: _freeText,
              minLines: 2,
              maxLines: 5,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'Jawaban',
                hintText: 'Tulis jawabanmu',
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_error!),
              ),
            ),
            TextButton.icon(
              onPressed: _busy
                  ? null
                  : () {
                      // Retry what actually failed: re-send the answer when a
                      // question is still on screen, otherwise re-read state.
                      if (_question != null && _answer.isNotEmpty) {
                        _submit();
                      } else {
                        _reloadSession();
                      }
                    },
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Kirim jawaban & lanjut'),
          ),
          const SizedBox(height: 16),
          Text(
            'Pemeriksaan awal ini berdasarkan laporanmu dan bukan pengganti pemeriksaan mekanik.',
            style: TextStyle(color: context.palette.muted),
          ),
        ],
      ),
    );
  }
}

class DiagnosticResultScreen extends ConsumerStatefulWidget {
  const DiagnosticResultScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<DiagnosticResultScreen> createState() =>
      _DiagnosticResultScreenState();
}

class _DiagnosticResultScreenState
    extends ConsumerState<DiagnosticResultScreen> {
  late Future<Map<String, dynamic>> _future;
  /// null while unknown; true once the result counts for the component condition.
  bool? _saved;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final repo = ref.read(motorRepositoryProvider);
    final result = await repo.diagnosticResult(widget.id);
    final session = await repo.diagnosticSession(widget.id).then<DiagnosticSession?>((s) => s, onError: (_) => null);
    _saved = session?.status == null ? null : session!.status == 'saved';
    return result;
  }

  Future<void> _reload() async {
    setState(() {
      _future = _load();
    });
    await _future;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(motorRepositoryProvider).saveDiagnostic(widget.id);
      if (!mounted) return;
      setState(() => _saved = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hasil tersimpan. Kondisi komponen sudah diperbarui.')),
      );
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Laporan pemeriksaan',
    homeFallback: true,
    body: FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return loadingView(message: 'Memuat hasil dari API...');
        if (snapshot.hasError) return errorView(snapshot.error!, _reload);
        final resultRaw = snapshot.data!['result'];
        final result = resultRaw is Map
            ? resultRaw.map((key, value) => MapEntry(key.toString(), value))
            : snapshot.data!;
        // The API stores these as JSON-encoded columns
        // (`possibleSymptomsJson`, `limitationsJson`, `evidenceJson`).
        final symptomsRaw =
            result['possibleSymptoms'] ??
            result['possible_symptoms'] ??
            _decodeJsonList(result['possibleSymptomsJson'] ?? result['possible_symptoms_json']);
        final limitationsRaw =
            result['limitations'] ??
            _decodeJsonList(result['limitationsJson'] ?? result['limitations_json']);
        final symptoms = symptomsRaw is List ? symptomsRaw : const [];
        final limitations = limitationsRaw is List ? limitationsRaw : const [];
        final priority = result['priority']?.toString();
        final sufficient =
            result['dataSufficient'] ?? result['data_sufficient'];
        final safety = result['safetyWarning'] ?? result['safety_warning'];
        final recommendation = result['recommendation']?.toString();
        final conditionPercent = result['conditionPercent'];
        final verdict = result['verdict']?.toString();
        if (result.isEmpty)
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'API belum mengembalikan laporan. Sesi dan jawaban tetap tersimpan; coba muat ulang nanti.',
              ),
            ),
          );
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Pemeriksaan awal berdasarkan jawaban, bukan diagnosis pasti atau pemeriksaan fisik.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (safety == true)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: const ListTile(
                  leading: Icon(Icons.warning_amber),
                  title: Text('Peringatan keselamatan'),
                  subtitle: Text(
                    'Ikuti arahan keselamatan yang diberikan API. Jika kondisi tidak aman, berhenti di tempat aman dan hubungi mekanik.',
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (verdict != null)
              _ConditionVerdictCard(
                percent: conditionPercent is num ? conditionPercent.round() : null,
                verdict: verdict,
                verdictLabel: result['verdictLabel']?.toString(),
                symptomPercent: result['symptomPercent'],
                servicePercent: result['servicePercent'],
                summary: result['summary']?.toString(),
                aiExplanation: result['aiExplanation'] == true,
              ),
            if (result['ridingContextJson'] is Map)
              _resultCard(
                'Pola berkendara 30 hari',
                ridingContextLines(Map<String, dynamic>.from(result['ridingContextJson'] as Map)).join('\n'),
              ),
            const SizedBox(height: 6),
            _resultCard('Prioritas', _priorityLabels[priority] ?? priority ?? 'Tidak ditentukan oleh API'),
            _resultCard(
              'Kecukupan data',
              sufficient is bool
                  ? (sufficient
                        ? 'Data dinilai cukup oleh API'
                        : 'Data belum cukup menurut API')
                  : 'Belum dinilai oleh API',
            ),
            if (symptoms.isNotEmpty) ...[
              const SectionTitle('Kemungkinan gejala'),
              ...symptoms.map((item) {
                if (item is Map) {
                  final map = item.map(
                    (key, value) => MapEntry(key.toString(), value),
                  );
                  final evidence = map['evidence'];
                  return Card(
                    child: ListTile(
                      title: Text('${map['name'] ?? 'Gejala'}'),
                      subtitle: Text(
                        evidence is List
                            ? evidence.map((e) => '• $e').join('\n')
                            : '',
                      ),
                    ),
                  );
                }
                return Card(child: ListTile(title: Text(item.toString())));
              }),
            ],
            if (recommendation != null && recommendation.isNotEmpty)
              _resultCard('Rekomendasi', recommendation),
            if (limitations.isNotEmpty)
              _resultCard(
                'Keterbatasan',
                limitations.map((value) => '• $value').join('\n'),
              ),
            if (symptoms.isEmpty && recommendation == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Hasil dari API belum memiliki gejala atau rekomendasi untuk ditampilkan.',
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (_saved == false) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined),
                label: const Text('Simpan hasil'),
              ),
              Padding(
                padding: EdgeInsets.only(top: 6, bottom: 8),
                child: Text(
                  'Hasil yang belum disimpan tidak mengubah kondisi komponen.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.palette.muted),
                ),
              ),
            ] else if (_saved == true)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 18),
                  SizedBox(width: 6),
                  Text('Tersimpan · dipakai untuk kondisi komponen'),
                ]),
              ),
            OutlinedButton.icon(
              onPressed: () => context.push('/diagnostics/history'),
              icon: const Icon(Icons.history),
              label: const Text('Buka riwayat diagnosis'),
            ),
          ],
        );
      },
    ),
  );
}

/// Plain lines for the riding pattern stored with a diagnosis (numbers only, no places).
List<String> ridingContextLines(Map<String, dynamic> c) {
  num n(String key) => c[key] is num ? c[key] as num : 0;
  String km(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1).replaceAll('.', ',');
  final reasons = c['partWearReasons'] is List ? (c['partWearReasons'] as List).map((e) => '$e').toList() : const <String>[];
  return [
    '${n('trips').round()} perjalanan, rata-rata ${km(n('kmPerDay'))} km/hari',
    'Lancar ${n('lancarPercent').round()}% · padat ${n('padatPercent').round()}% · macet ${n('macetPercent').round()}%',
    'Berhenti sebentar ${km(n('shortStopsPer10Km'))}× per 10 km',
    if (c['uphillKm'] is num || c['downhillKm'] is num) 'Tanjakan ${km(n('uphillKm'))} km · turunan ${km(n('downhillKm'))} km',
    if (n('partExtraKm') > 0)
      'Jadwal komponen ini dihitung +${n('partExtraKm').round()} km lebih aus${reasons.isEmpty ? '' : ' karena ${reasons.join(', ')}'}',
    'Dipakai sebagai latar belakang, bukan bukti kerusakan.',
  ];
}

const _priorityLabels = {
  'normal': 'Normal',
  'moderate': 'Sedang',
  'high': 'Tinggi',
  'urgent': 'Mendesak',
};

const _verdictColors = {
  'good': Color(0xFF16A34A),
  'replace_soon': Color(0xFFF59E0B),
  'replace_now': Color(0xFFDC2626),
};

/// Deterministic part condition from the backend (answers + last service); the LLM never sets it.
class _ConditionVerdictCard extends StatelessWidget {
  const _ConditionVerdictCard({
    required this.percent,
    required this.verdict,
    this.verdictLabel,
    this.symptomPercent,
    this.servicePercent,
    this.summary,
    this.aiExplanation = false,
  });

  final int? percent;
  final String verdict;
  final String? verdictLabel;
  final Object? symptomPercent;
  final Object? servicePercent;
  final String? summary;
  final bool aiExplanation;

  @override
  Widget build(BuildContext context) {
    final color = _verdictColors[verdict] ?? Colors.blueGrey;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Kondisi part', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(percent == null ? '—' : '$percent%', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: color)),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(verdictLabel ?? verdict, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (percent ?? 0) / 100,
                minHeight: 8,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
            const SizedBox(height: 12),
            Text('Dari jawaban: ${symptomPercent is num ? '${(symptomPercent as num).round()}%' : 'belum cukup'}'),
            Text('Dari catatan servis: ${servicePercent is num ? '${(servicePercent as num).round()}%' : 'belum ada catatan bersumber'}'),
            Text('Persentase akhir memakai nilai yang lebih rendah. ≥70% masih bagus, 30–69% layak diganti, <30% harus diganti.',
                style: TextStyle(fontSize: 11, color: context.palette.muted)),
            if (summary != null && summary!.isNotEmpty) ...[
              const Divider(height: 22),
              Text(summary!),
            ],
            const SizedBox(height: 8),
            Text(
              aiExplanation ? 'Penjelasan disusun oleh AI; persentase dan putusan dihitung oleh sistem.' : 'Tanpa analisis AI; dihitung dari jawaban dan catatan servis.',
              style: TextStyle(fontSize: 11, color: context.palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _resultCard(String title, String body) => Card(
  child: Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(body),
      ],
    ),
  ),
);

List<dynamic> _decodeJsonList(Object? raw) {
  if (raw is List) return raw;
  if (raw is! String || raw.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded : const [];
  } catch (_) {
    return const [];
  }
}

class DiagnosticHistoryScreen extends ConsumerStatefulWidget {
  const DiagnosticHistoryScreen({super.key});
  @override
  ConsumerState<DiagnosticHistoryScreen> createState() =>
      _DiagnosticHistoryScreenState();
}

class _DiagnosticHistoryScreenState
    extends ConsumerState<DiagnosticHistoryScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  @override
  void initState() {
    super.initState();
    _future = ref.read(motorRepositoryProvider).diagnosticHistory();
  }

  Future<void> _reload() async {
    setState(() {
      _future = ref.read(motorRepositoryProvider).diagnosticHistory();
    });
    await _future;
  }

  Future<void> _delete(String id, bool saved) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus pemeriksaan?'),
        content: Text(saved
            ? 'Jawaban dan hasilnya dihapus. Kondisi komponen tidak lagi memakai hasil ini.'
            : 'Jawaban dan hasilnya dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(motorRepositoryProvider).deleteDiagnostic(id);
      if (mounted) await _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Riwayat diagnosis',
    homeFallback: true,
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, _reload);
        final records = snapshot.data ?? [];
        if (records.isEmpty)
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Belum ada sesi diagnosis dari API.'),
            ),
          );
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Pemeriksaan yang tidak disimpan otomatis dihapus setelah 6 bulan. '
                  'Yang disimpan tetap ada sampai kamu menghapusnya.',
                  style: TextStyle(fontSize: 12, color: context.palette.muted),
                ),
              ),
              ...records.map((record) {
              final id =
                  (record['id'] ??
                          record['sessionId'] ??
                          record['session_id'] ??
                          '')
                      .toString();
              final componentRaw =
                  record['componentName'] ??
                  record['component_name'] ??
                  record['component'];
              final component = componentRaw is Map
                  ? componentRaw['name']
                  : componentRaw;
              final status = record['status'] ?? 'status tidak tersedia';
              final date =
                  record['startedAt'] ??
                  record['started_at'] ??
                  record['createdAt'] ??
                  record['created_at'];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.health_and_safety_outlined),
                  title: Text(
                    (component?.toString().isNotEmpty == true)
                        ? component.toString()
                        : 'Pemeriksaan',
                  ),
                  subtitle: Text(
                    [
                      status.toString(),
                      if (date != null) date.toString(),
                    ].join(' • '),
                  ),
                  trailing: id.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pemeriksaan',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(id, status == 'saved'),
                        ),
                  onTap: id.isEmpty
                      ? null
                      : () => context.push('/diagnostics/$id/result'),
                ),
              );
            }),
            ],
          ),
        );
      },
    ),
  );
}
