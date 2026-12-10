import 'package:album_viewer/models/media_asset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('worldCities entries are valid and have no zh->en collisions', () {
    final zhToEn = <String, String>{};
    for (final city in worldCities) {
      expect(city.zh.trim(), isNotEmpty);
      expect(city.en.trim(), isNotEmpty);
      expect(city.lat, inInclusiveRange(-90.0, 90.0));
      expect(city.lng, inInclusiveRange(-180.0, 180.0));
      final existing = zhToEn[city.zh];
      if (existing != null) {
        expect(
          city.en,
          existing,
          reason: 'Conflicting English names for ${city.zh}: $existing vs ${city.en}',
        );
      } else {
        zhToEn[city.zh] = city.en;
      }
    }
    expect(worldCities.length, greaterThanOrEqualTo(500));
  });

  test('Greater Toronto Area cities resolve accurately', () {
    // City of Toronto boroughs should all resolve to 多伦多
    expect(nearestCity(43.6532, -79.3832), '多伦多'); // Downtown
    expect(nearestCity(43.7615, -79.4111), '多伦多'); // North York
    expect(nearestCity(43.7731, -79.2578), '多伦多'); // Scarborough
    expect(nearestCity(43.6435, -79.5656), '多伦多'); // Etobicoke

    // Surrounding GTA municipalities
    final cases = <(double, double, String, String)>[
      (43.8561, -79.3370, '万锦', 'Markham'),
      (43.8828, -79.4403, '列治文山', 'Richmond Hill'),
      (43.8361, -79.4983, '旺市', 'Vaughan'),
      (43.5890, -79.6441, '密西沙加', 'Mississauga'),
      (43.7315, -79.7624, '宾顿', 'Brampton'),
      (43.4675, -79.6877, '奥克维尔', 'Oakville'),
      (43.3255, -79.7990, '伯灵顿', 'Burlington'),
      (43.5183, -79.8774, '米尔顿', 'Milton'),
      (43.8384, -79.0868, '皮克林', 'Pickering'),
      (43.8509, -79.0204, '阿贾克斯', 'Ajax'),
      (43.8975, -78.9429, '惠特比', 'Whitby'),
      (43.8971, -78.8658, '奥沙瓦', 'Oshawa'),
      (44.0065, -79.4504, '奥罗拉', 'Aurora'),
      (44.0592, -79.4613, '纽马克特', 'Newmarket'),
      (43.9709, -79.2448, '斯托夫维尔', 'Stouffville'),
      (43.2557, -79.8711, '汉密尔顿', 'Hamilton'),
      (43.0896, -79.0849, '尼亚加拉瀑布', 'Niagara Falls'),
      (43.4643, -80.5204, '滑铁卢', 'Waterloo'),
    ];
    for (final (lat, lng, zh, en) in cases) {
      final found = nearestCity(lat, lng);
      expect(found, zh);
      expect(localizeCityName(found!, 'en'), en);
    }
  });

  test('major Chinese cities resolve and localize accurately', () {
    final cases = <(double, double, String, String)>[
      (39.9042, 116.4074, '北京', 'Beijing'),
      (31.2304, 121.4737, '上海', 'Shanghai'),
      (23.1291, 113.2644, '广州', 'Guangzhou'),
      (22.5431, 114.0579, '深圳', 'Shenzhen'),
      (30.2741, 120.1551, '杭州', 'Hangzhou'),
      (31.2990, 120.5853, '苏州', 'Suzhou'),
      (32.0603, 118.7969, '南京', 'Nanjing'),
      (30.5728, 104.0668, '成都', 'Chengdu'),
      (29.5630, 106.5516, '重庆', 'Chongqing'),
      (30.5928, 114.3055, '武汉', 'Wuhan'),
      (34.3416, 108.9398, '西安', "Xi'an"),
      (28.2282, 112.9388, '长沙', 'Changsha'),
      (36.0671, 120.3826, '青岛', 'Qingdao'),
      (24.4798, 118.0894, '厦门', 'Xiamen'),
      (45.8038, 126.5350, '哈尔滨', 'Harbin'),
      (24.8801, 102.8329, '昆明', 'Kunming'),
      (18.2528, 109.5119, '三亚', 'Sanya'),
      (29.6500, 91.1000, '拉萨', 'Lhasa'),
      (43.8256, 87.6168, '乌鲁木齐', 'Urumqi'),
      (22.3193, 114.1694, '香港', 'Hong Kong'),
      (22.1987, 113.5439, '澳门', 'Macau'),
      (25.0330, 121.5654, '台北', 'Taipei'),
    ];
    for (final (lat, lng, zh, en) in cases) {
      final found = nearestCity(lat, lng);
      expect(found, zh);
      expect(localizeCityName(found!, 'en'), en);
    }
  });

  test('countries across all continents resolve and remote ocean returns null', () {
    final cases = <(double, double, String, String)>[
      (35.6762, 139.6503, '东京', 'Tokyo'),
      (37.5665, 126.9780, '首尔', 'Seoul'),
      (1.3521, 103.8198, '新加坡', 'Singapore'),
      (13.7563, 100.5018, '曼谷', 'Bangkok'),
      (28.6139, 77.2090, '新德里', 'New Delhi'),
      (25.2048, 55.2708, '迪拜', 'Dubai'),
      (64.1466, -21.9426, '雷克雅未克', 'Reykjavik'),
      (41.9028, 12.4964, '罗马', 'Rome'),
      (35.8989, 14.5146, '瓦莱塔', 'Valletta'),
      (-33.8688, 151.2093, '悉尼', 'Sydney'),
      (-18.1416, 178.4419, '苏瓦', 'Suva'),
      (-1.2921, 36.8219, '内罗毕', 'Nairobi'),
      (-1.9441, 30.0619, '基加利', 'Kigali'),
      (-22.9068, -43.1729, '里约热内卢', 'Rio de Janeiro'),
      (5.8520, -55.2038, '帕拉马里博', 'Paramaribo'),
      (27.4728, 89.6393, '廷布', 'Thimphu'),
      (42.8746, 74.5698, '比什凯克', 'Bishkek'),
    ];
    for (final (lat, lng, zh, en) in cases) {
      final found = nearestCity(lat, lng);
      expect(found, zh);
      expect(localizeCityName(found!, 'en'), en);
    }

    // Middle of the Pacific Ocean
    expect(nearestCity(0.0, -140.0), isNull);

    // Bidirectional localization
    expect(localizeCityName('Toronto', 'zh'), '多伦多');
    expect(localizeCityName('多伦多', 'en'), 'Toronto');
  });
}
