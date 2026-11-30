import '../../core/network/api_client.dart';
import '../models/json.dart';
import '../models/public_models.dart';

/// 公开记忆读面：/api/public/memories/**（免登录）。
class PublicMemoryService {
  PublicMemoryService(this._client);

  final ApiClient _client;

  /// GET /api/public/memories/page。size 上限 50。
  Future<PageResult<PublicMemory>> page({
    int current = 1,
    int size = 20,
    int? year,
    int? month,
    String? emotion,
  }) async {
    final data = await _client.get(
      '/api/public/memories/page',
      query: {
        'current': '$current',
        'size': '$size',
        if (year != null) 'year': '$year',
        if (month != null) 'month': '$month',
        if (emotion != null && emotion.isNotEmpty) 'emotion': emotion,
      },
      auth: false,
    );
    return PageResult.fromJson(data, PublicMemory.fromJson);
  }

  /// GET /api/public/memories/{id}。非公开一律 404（不区分不存在/无权）。
  Future<PublicMemory> detail(int id) async {
    final data = await _client.get('/api/public/memories/$id', auth: false);
    return PublicMemory.fromJson(data as Map<String, dynamic>);
  }
}

/// 公开文章读面：/api/public/articles/**（免登录）。
class PublicArticleService {
  PublicArticleService(this._client);

  final ApiClient _client;

  /// GET /api/public/articles/page（仅 status=1）。
  Future<PageResult<PublicArticle>> page({
    int current = 1,
    int size = 20,
    int? categoryId,
    int? tagId,
    String? keyword,
  }) async {
    final data = await _client.get(
      '/api/public/articles/page',
      query: {
        'current': '$current',
        'size': '$size',
        if (categoryId != null) 'categoryId': '$categoryId',
        if (tagId != null) 'tagId': '$tagId',
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
      },
      auth: false,
    );
    return PageResult.fromJson(data, PublicArticle.fromJson);
  }

  /// GET /api/public/articles/{id}。非公开文章返回业务 403。
  Future<PublicArticle> detail(int id) async {
    final data = await _client.get('/api/public/articles/$id', auth: false);
    return PublicArticle.fromJson(data as Map<String, dynamic>);
  }
}
