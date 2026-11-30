class Course {
  const Course({
    required this.id,
    required this.title,
    required this.slug,
    required this.status,
    this.categoryId,
    this.categoryName,
    this.description,
    this.thumbnailUrl,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String slug;
  final String status;

  final String? categoryId;
  final String? categoryName;
  final String? description;
  final String? thumbnailUrl;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPublished => status == 'published';
  bool get isDraft => status == 'draft';

  factory Course.fromJson(Map<String, dynamic> json) {
    final category = json['categories'];

    return Course(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      status: json['status']?.toString() ?? 'draft',
      categoryId: json['category_id']?.toString(),
      categoryName: category is Map ? category['name']?.toString() : null,
      description: json['description']?.toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      createdBy: json['created_by']?.toString(),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'slug': slug,
      'status': status,
      'category_id': categoryId,
      'description': description,
      'thumbnail_url': thumbnailUrl,
      'created_by': createdBy,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }
}
