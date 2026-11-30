/// JSON 解析小工具：后端 Long 可能序列化成 num/int，时间一律 ISO-8601 字符串。
library;

int? asInt(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

String? asStr(Object? v) => v?.toString();

bool? asBool(Object? v) {
  if (v == null) return null;
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v.toString().toLowerCase();
  if (s == 'true') return true;
  if (s == 'false') return false;
  return null;
}

DateTime? asDate(Object? v) {
  final s = asStr(v);
  if (s == null || s.isEmpty) return null;
  return DateTime.tryParse(s);
}

List<Map<String, dynamic>> asMapList(Object? v) {
  if (v is! List) return const [];
  return v.whereType<Map<String, dynamic>>().toList();
}

/// 解析 MyBatis-Plus Page 结构：{records, total, size, current, pages}。
class PageResult<T> {
  const PageResult({
    required this.records,
    required this.total,
    required this.current,
    required this.size,
  });

  final List<T> records;
  final int total;
  final int current;
  final int size;

  static PageResult<T> fromJson<T>(
    Object? json,
    T Function(Map<String, dynamic>) map,
  ) {
    final m = json is Map<String, dynamic> ? json : <String, dynamic>{};
    return PageResult<T>(
      records: asMapList(m['records']).map(map).toList(),
      total: asInt(m['total']) ?? 0,
      current: asInt(m['current']) ?? 1,
      size: asInt(m['size']) ?? 0,
    );
  }

  bool get hasMore => records.isNotEmpty && current * size < total;
}
