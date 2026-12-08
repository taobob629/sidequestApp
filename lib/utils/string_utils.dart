/**
    author:mac
    创建日期:2022/11/30
    描述:
 */
class StringUtil {

  // 邮箱判断
  static bool isEmail(String? input) {
    if (input == null || input.length > 254) return false;
    final parts = input.split('@');
    if (parts.length != 2 || parts.first.isEmpty || parts.first.length > 64) {
      return false;
    }
    bool matchesEntirely(RegExp pattern, String value) {
      final match = pattern.firstMatch(value);
      return match != null && match.start == 0 && match.end == value.length;
    }

    final localPart = RegExp(
      r"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+)*$",
    );
    if (!matchesEntirely(localPart, parts.first)) return false;
    final labels = parts.last.split('.');
    if (labels.length < 2) return false;
    final domainLabel = RegExp(
      r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
    );
    if (labels.any((label) => !matchesEntirely(domainLabel, label))) return false;
    return matchesEntirely(
      RegExp(r'^(?:[A-Za-z]{2,63}|[xX][nN]--[A-Za-z0-9-]{2,59})$'),
      labels.last,
    );
  }

  // 纯数字
  static final String DIGIT_REGEX = "[0-9]+";

  // 含有数字
  static final String CONTAIN_DIGIT_REGEX = ".*[0-9].*";

  // 纯字母
  static final String LETTER_REGEX = "[a-zA-Z]+";

  // 包含字母
  static final String SMALL_CONTAIN_LETTER_REGEX = ".*[a-z].*";

  // 包含字母
  static final String BIG_CONTAIN_LETTER_REGEX = ".*[A-Z].*";

  // 包含字母
  static final String CONTAIN_LETTER_REGEX = ".*[a-zA-Z].*";

  // 纯中文
  static final String CHINESE_REGEX = "[\u4e00-\u9fa5]";

  // 仅仅包含字母和数字
  static final String LETTER_DIGIT_REGEX = "^[a-z0-9A-Z]+\$";
  static final String CHINESE_LETTER_REGEX = "([\u4e00-\u9fa5]+|[a-zA-Z]+)";
  static final String CHINESE_LETTER_DIGIT_REGEX =
      "^[a-z0-9A-Z\u4e00-\u9fa5]+\$";

  // 纯数字
  static bool isOnly(String input) {
    if (input == null || input.isEmpty) return false;
    return new RegExp(DIGIT_REGEX).hasMatch(input);
  }

  // 含有数字
  static bool hasDigit(String input) {
    if (input == null || input.isEmpty) return false;
    return new RegExp(CONTAIN_DIGIT_REGEX).hasMatch(input);
  }

  // 是否包含中文
  static bool isChinese(String input) {
    if (input == null || input.isEmpty) return false;
    return new RegExp(CHINESE_REGEX).hasMatch(input);
  }

  static Map<String, dynamic> parseDataString(String dataString) {
    final Map<String, dynamic> data = {};

    final RegExp regExp = RegExp(r"(\w+): ([^,}]+)");
    final Iterable<Match> matches = regExp.allMatches(dataString);

    for (Match match in matches) {
      final String key = match.group(1)!;
      final String valueString = match.group(2)!;

      if (valueString.startsWith("https://")) {
        data[key] = valueString;
      } else if (valueString.toLowerCase().startsWith("lv")) {
        data[key] = valueString;
      } else {
        data[key] = int.parse(valueString);
      }
    }

    return data;
  }
}
