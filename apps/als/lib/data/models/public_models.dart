import 'json.dart';

/// 公开文章（后端 ArticleVo，读者端读面）。
///
/// 记忆投影出来的文章也走这里：`content` 是净化后的 HTML（p/h2/h3），
/// `sourceMemoryId` 非空表示它来自某条拾光记忆。
class PublicArticle {
  const PublicArticle({
    required this.id,
    this.authorName,
    this.title,
    this.content,
    this.summary,
    this.coverImage,
    this.views = 0,
    this.sourceMemoryId,
    this.createTime,
    this.updateTime,
    this.categories = const [],
    this.tags = const [],
  });

  final int id;
  final String? authorName;
  final String? title;
  final String? content;
  final String? summary;
  final String? coverImage;
  final int views;
  final int? sourceMemoryId;
  final DateTime? createTime;
  final DateTime? updateTime;
  final List<String> categories;
  final List<String> tags;

  static PublicArticle fromJson(Map<String, dynamic> j) {
    List<String> names(Object? v) =>
        asMapList(v)
            .map((e) => asStr(e['name']) ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
    return PublicArticle(
      id: asInt(j['id']) ?? 0,
      authorName: asStr(j['authorName']),
      title: asStr(j['title']),
      content: asStr(j['content']),
      summary: asStr(j['summary']),
      coverImage: asStr(j['coverImage']),
      views: asInt(j['views']) ?? 0,
      sourceMemoryId: asInt(j['sourceMemoryId']),
      createTime: asDate(j['createTime']),
      updateTime: asDate(j['updateTime']),
      categories: names(j['categories']),
      tags: names(j['tags']),
    );
  }
}

/// 公开记忆（后端 PublicMemoryVo）——刻意不含 userId/username，作者只出昵称/头像。
class PublicMemory {
  const PublicMemory({
    required this.id,
    this.title,
    this.diary,
    this.coverPhoto,
    this.emotions,
    this.finishTime,
    this.createTime,
    this.authorNickname,
    this.authorAvatar,
  });

  final int id;
  final String? title;
  final String? diary;
  final String? coverPhoto;
  final String? emotions;
  final DateTime? finishTime;
  final DateTime? createTime;
  final String? authorNickname;
  final String? authorAvatar;

  List<String> get emotionList => (emotions ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  static PublicMemory fromJson(Map<String, dynamic> j) => PublicMemory(
    id: asInt(j['id']) ?? 0,
    title: asStr(j['title']),
    diary: asStr(j['diary']),
    coverPhoto: asStr(j['coverPhoto']),
    emotions: asStr(j['emotions']),
    finishTime: asDate(j['finishTime']),
    createTime: asDate(j['createTime']),
    authorNickname: asStr(j['authorNickname']),
    authorAvatar: asStr(j['authorAvatar']),
  );
}
