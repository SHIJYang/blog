/// 万年历当日信息（接口盒 `getday` 接口）。
///
/// 接口字段都是字符串且可能缺失，这里统一归一化成空串 / 空列表，
/// 展示层无需再判空；`yi` / `ji` / `jieri` 用竖线分隔。
class AlmanacDay {
  const AlmanacDay({
    required this.year,
    required this.month,
    required this.day,
    required this.lunarMonth,
    required this.lunarDay,
    required this.ganZhiYear,
    required this.ganZhiMonth,
    required this.ganZhiDay,
    required this.weekday,
    required this.yi,
    required this.ji,
    required this.festivals,
    required this.zodiac,
    required this.constellation,
    required this.dayWuXing,
    required this.xiu,
    required this.liuYao,
    required this.jieQi,
    required this.jieQiMessage,
    required this.chongSha,
  });

  final String year;
  final String month;
  final String day;
  final String lunarMonth;
  final String lunarDay;
  final String ganZhiYear;
  final String ganZhiMonth;
  final String ganZhiDay;
  final String weekday;
  final List<String> yi;
  final List<String> ji;
  final List<String> festivals;
  final String zodiac;
  final String constellation;
  final String dayWuXing;
  final String xiu;
  final String liuYao;
  final String jieQi;
  final String jieQiMessage;
  final String chongSha;

  static const _weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  static AlmanacDay fromJson(Map<String, dynamic> json) => AlmanacDay(
        year: _text(json['ynian']),
        month: _text(json['yyue']),
        day: _text(json['yri']),
        lunarMonth: _text(json['nyue']),
        lunarDay: _text(json['nri']),
        ganZhiYear: _suffix(_text(json['ganzhinian']), '年'),
        ganZhiMonth: _suffix(_text(json['ganzhiyue']), '月'),
        ganZhiDay: _suffix(_text(json['ganzhiri']), '日'),
        weekday: _weekday(json['WEEKJ'], json['xingqi']),
        yi: _list(json['yi']),
        ji: _list(json['ji']),
        festivals: _list(json['jieri']),
        zodiac: _text(json['shengxiao']),
        constellation: _text(json['xingzuo']),
        dayWuXing: _text(json['riwuxing']),
        xiu: _text(json['xingxiu']),
        liuYao: _text(json['liuyao']),
        jieQi: _text(json['jieqi']),
        jieQiMessage: _text(json['jieqimsg']),
        chongSha: _text(json['xiangchong']),
      );

  /// 接口不同账号返回格式不一致：干支可能带「年/月/日」后缀，也可能只有干支二字。
  static String _suffix(String value, String unit) {
    if (value.isEmpty || value.endsWith(unit)) return value;
    return '$value$unit';
  }

  /// 星期有两种返回：`WEEKJ`（1-7）或 `xingqi`（"星期三" / "三"）。
  static String _weekday(Object? weekj, Object? xingqi) {
    final index = int.tryParse(_text(weekj));
    if (index != null && index >= 1 && index <= 7) return _weekdays[index - 1];
    final text = _text(xingqi);
    if (text.isEmpty) return '';
    if (text.startsWith('周') || text.startsWith('星期')) return text;
    return '周$text';
  }

  static String _text(Object? value) {
    final text = value?.toString().trim() ?? '';
    // 接口偶尔把 null 序列化成字符串 "null"
    return text == 'null' ? '' : text;
  }

  static List<String> _list(Object? value) => _text(value)
      .split('|')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
}
