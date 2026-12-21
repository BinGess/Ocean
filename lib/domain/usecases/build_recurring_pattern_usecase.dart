import 'package:mindflow/domain/entities/record.dart';

List<String> normalizeTags(List<String>? tags) {
  if (tags == null || tags.isEmpty) return const [];
  final splitPattern = RegExp(r'[，,、；;|/\\\n]+');
  final normalized = <String>[];
  final seen = <String>{};
  for (final item in tags) {
    for (final raw in item.split(splitPattern)) {
      final tag = raw.trim();
      if (tag.isEmpty || !seen.add(tag)) continue;
      normalized.add(tag);
    }
  }
  return normalized;
}

List<String> moodTags(Record record) {
  final direct = normalizeTags(record.moods);
  return direct.isNotEmpty
      ? direct
      : normalizeTags(record.nvc?.feelings.map((f) => f.feeling).toList());
}

List<String> needTags(Record record) {
  final direct = normalizeTags(record.needs);
  return direct.isNotEmpty
      ? direct
      : normalizeTags(record.nvc?.needs.map((n) => n.need).toList());
}

enum TagKind { mood, need }

typedef PatternTag = ({String label, TagKind kind});
Set<PatternTag> recordTags(Record record) => {
      for (final label in moodTags(record)) (label: label, kind: TagKind.mood),
      for (final label in needTags(record)) (label: label, kind: TagKind.need)
    };

class BuildRecurringPatternUseCase {
  const BuildRecurringPatternUseCase();
  Map<PatternTag, List<Record>> call(
      Iterable<Record> history, Set<PatternTag> targets,
      {Record? current}) {
    final matching = <PatternTag, List<Record>>{};
    final unique = {
      for (final record in history) record.id: record,
      if (current != null) current.id: current
    };
    for (final entry in unique.values) {
      for (final tag in recordTags(entry).intersection(targets)) {
        (matching[tag] ??= []).add(entry);
      }
    }
    matching.removeWhere((_, list) => list.length < 2);
    for (final list in matching.values) {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return matching;
  }
}
