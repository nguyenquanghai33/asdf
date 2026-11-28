class ApiConfig {
  ApiConfig._();

  static const String appName = 'AzuraPhim';
  static const String kkphimSourceId = 'kkphim';
  static const String vsmovSourceId = 'vsmov';

  static const String kkphimBaseUrl = 'https://phimapi.com';
  static const String kkphimImageCdn = 'https://phimimg.com';

  static const String vsmovBaseUrl = 'https://vsmov.com/api';
  static const String vsmovImageCdn = 'https://vsmov.com/storage/images/';
  static const String vsmovFallbackImageCdn = 'https://nguon.vsphim.com/storage/images/';

  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36';
  static const String defaultReferer = 'https://film.quanghai31.io.vn/';

  static const String fallbackPoster =
      'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=500&auto=format&fit=crop&q=80';
  static const String fallbackBackdrop =
      'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=1200&auto=format&fit=crop&q=80';

  static const List<Map<String, String>> defaultGenres = [
    {'slug': 'hanh-dong', 'name': 'Hành Động'},
    {'slug': 'tinh-cam', 'name': 'Tình Cảm'},
    {'slug': 'hai-huoc', 'name': 'Hài Hước'},
    {'slug': 'co-trang', 'name': 'Cổ Trang'},
    {'slug': 'tam-ly', 'name': 'Tâm Lý'},
    {'slug': 'hinh-su', 'name': 'Hình Sự'},
    {'slug': 'chien-tranh', 'name': 'Chiến Tranh'},
    {'slug': 'kinh-di', 'name': 'Kinh Dị'},
    {'slug': 'vien-tuong', 'name': 'Viễn Tưởng'},
    {'slug': 'phieu-luu', 'name': 'Phiêu Lưu'},
    {'slug': 'bi-an', 'name': 'Bí Ẩn'},
    {'slug': 'vo-thuat', 'name': 'Võ Thuật'},
    {'slug': 'chinh-kich', 'name': 'Chính Kịch'},
    {'slug': 'tai-lieu', 'name': 'Tài Liệu'},
  ];

  static const List<Map<String, String>> defaultCountries = [
    {'slug': 'viet-nam', 'name': 'Việt Nam'},
    {'slug': 'han-quoc', 'name': 'Hàn Quốc'},
    {'slug': 'trung-quoc', 'name': 'Trung Quốc'},
    {'slug': 'au-my', 'name': 'Âu Mỹ'},
    {'slug': 'nhat-ban', 'name': 'Nhật Bản'},
    {'slug': 'thai-lan', 'name': 'Thái Lan'},
    {'slug': 'hong-kong', 'name': 'Hồng Kông'},
    {'slug': 'dai-loan', 'name': 'Đài Loan'},
    {'slug': 'an-do', 'name': 'Ấn Độ'},
  ];

  static const List<int> defaultYears = [
    2026,
    2025,
    2024,
    2023,
    2022,
    2021,
    2020,
    2019,
    2018,
    2017,
    2016,
    2015,
  ];
}
