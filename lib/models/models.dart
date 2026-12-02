int _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;
double? _dbl(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
String? _str(dynamic v) => v?.toString();

class Tenant {
  Tenant({required this.id, required this.name, required this.slug});
  final int id;
  final String name;
  final String slug;

  factory Tenant.fromJson(Map<String, dynamic> j) =>
      Tenant(id: _int(j['id']), name: _str(j['name']) ?? '', slug: _str(j['slug']) ?? '');

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'slug': slug};
}

class AppUser {
  AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    this.role = '',
    this.roleLabel = '',
    this.status = '',
    this.tenant,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final String roleLabel;
  final String status;
  final Tenant? tenant;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: _int(j['id']),
        name: _str(j['name']) ?? '',
        email: _str(j['email']) ?? '',
        phone: _str(j['phone']),
        role: _str(j['role']) ?? '',
        roleLabel: _str(j['role_label']) ?? _str(j['role']) ?? '',
        status: _str(j['status']) ?? '',
        tenant: j['tenant'] is Map<String, dynamic>
            ? Tenant.fromJson(j['tenant'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role,
        'role_label': roleLabel,
        'status': status,
        'tenant': tenant?.toJson(),
      };
}

class Company {
  Company({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.registrationNo,
    this.address,
    this.city,
    this.country,
    this.status = '',
    this.sitesCount = 0,
    this.createdAt,
    this.sites = const [],
  });

  final int id;
  final String name;
  final String? email, phone, registrationNo, address, city, country, createdAt;
  final String status;
  final int sitesCount;
  final List<Site> sites;

  factory Company.fromJson(Map<String, dynamic> j) => Company(
        id: _int(j['id']),
        name: _str(j['name']) ?? '',
        email: _str(j['email']),
        phone: _str(j['phone']),
        registrationNo: _str(j['registration_no']),
        address: _str(j['address']),
        city: _str(j['city']),
        country: _str(j['country']),
        status: _str(j['status']) ?? '',
        sitesCount: j['sites_count'] != null
            ? _int(j['sites_count'])
            : (j['sites'] is List ? (j['sites'] as List).length : 0),
        createdAt: _str(j['created_at']),
        sites: j['sites'] is List
            ? (j['sites'] as List)
                .whereType<Map<String, dynamic>>()
                .map(Site.fromJson)
                .toList()
            : const [],
      );
}

class Site {
  Site({
    required this.id,
    this.companyId,
    this.companyName,
    required this.name,
    this.code,
    this.address,
    this.city,
    this.contactPerson,
    this.contactPhone,
    this.status = '',
    this.createdAt,
  });

  final int id;
  final int? companyId;
  final String? companyName, code, address, city, contactPerson, contactPhone, createdAt;
  final String name;
  final String status;

  factory Site.fromJson(Map<String, dynamic> j) => Site(
        id: _int(j['id']),
        companyId: j['company_id'] == null ? null : _int(j['company_id']),
        companyName: j['company'] is Map ? _str((j['company'] as Map)['name']) : null,
        name: _str(j['name']) ?? '',
        code: _str(j['code']),
        address: _str(j['address']),
        city: _str(j['city']),
        contactPerson: _str(j['contact_person']),
        contactPhone: _str(j['contact_phone']),
        status: _str(j['status']) ?? '',
        createdAt: _str(j['created_at']),
      );
}

class Paged<T> {
  Paged({required this.items, required this.currentPage, required this.lastPage, required this.total});
  final List<T> items;
  final int currentPage, lastPage, total;

  bool get hasMore => currentPage < lastPage;

  factory Paged.fromJson(Map<String, dynamic> j, T Function(Map<String, dynamic>) parse) {
    final meta = j['meta'] is Map<String, dynamic> ? j['meta'] as Map<String, dynamic> : <String, dynamic>{};
    final data = (j['data'] as List? ?? const []).whereType<Map<String, dynamic>>().map(parse).toList();
    return Paged(
      items: data,
      currentPage: _int(meta['current_page'] ?? 1),
      lastPage: _int(meta['last_page'] ?? 1),
      total: _int(meta['total'] ?? data.length),
    );
  }
}

class LocationPoint {
  LocationPoint({
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.speed,
    this.heading,
    this.battery,
    required this.recordedAt,
  });

  final double latitude, longitude;
  final double? accuracy, speed, heading;
  final int? battery;
  final DateTime recordedAt;

  factory LocationPoint.fromJson(Map<String, dynamic> j) => LocationPoint(
        latitude: _dbl(j['latitude']) ?? 0,
        longitude: _dbl(j['longitude']) ?? 0,
        accuracy: _dbl(j['accuracy']),
        speed: _dbl(j['speed']),
        heading: _dbl(j['heading']),
        battery: j['battery'] == null ? null : _int(j['battery']),
        recordedAt: DateTime.tryParse(_str(j['recorded_at']) ?? '')?.toLocal() ?? DateTime.now(),
      );

  /// Body for POST /location and items of POST /location/batch.
  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        if (accuracy != null) 'accuracy': accuracy,
        if (speed != null && speed! >= 0) 'speed': speed,
        if (heading != null && heading! >= 0 && heading! <= 360) 'heading': heading,
        if (battery != null) 'battery': battery,
        'recorded_at': recordedAt.toUtc().toIso8601String(),
      };
}
